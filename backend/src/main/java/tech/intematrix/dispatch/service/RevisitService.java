package tech.intematrix.dispatch.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.OrderService;
import tech.intematrix.dispatch.order.OrderStatus;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.service.dto.ComplaintVO;
import tech.intematrix.dispatch.service.dto.RevisitQuery;
import tech.intematrix.dispatch.service.dto.RevisitSubmitRequest;
import tech.intematrix.dispatch.service.dto.RevisitSummaryVO;
import tech.intematrix.dispatch.service.dto.RevisitVO;
import tech.intematrix.dispatch.service.dto.ToComplaintRequest;
import tech.intematrix.dispatch.service.entity.Revisit;
import tech.intematrix.dispatch.service.mapper.RevisitMapper;
import tech.intematrix.dispatch.system.ConfigService;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/** 完工回访：完工同步创建，定时补建；只有提交有效回访才推进工单为 REVISITED。 */
@Slf4j
@Service
@RequiredArgsConstructor
public class RevisitService {

    private final RevisitMapper revisitMapper;
    private final WorkOrderMapper orderMapper;
    private final OrderService orderService;
    private final ConfigService configService;
    private final ComplaintService complaintService;

    /** 幂等创建。uk_order 是并发下的最后防线。 */
    @Transactional
    public Revisit createIfAbsent(WorkOrder order) {
        Revisit existing = byOrder(order.getId());
        if (existing != null) {
            return existing;
        }
        if (!OrderStatus.COMPLETED.name().equals(order.getStatus())
                && !OrderStatus.REVISITED.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "只有已完工工单才能生成回访任务");
        }
        if (order.getFinishedAt() == null || order.getTechnicianId() == null) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "工单缺少完工时间或负责师傅，无法生成回访任务");
        }
        int delayDays = Math.max(0, configService.getInt("revisit.delay_days", 1));
        Revisit revisit = new Revisit();
        revisit.setOrderId(order.getId());
        revisit.setTechnicianId(order.getTechnicianId());
        revisit.setPlanDate(order.getFinishedAt().toLocalDate().plusDays(delayDays));
        revisit.setStatus(Revisit.PENDING);
        try {
            revisitMapper.insert(revisit);
            return revisit;
        } catch (DuplicateKeyException ignored) {
            return byOrder(order.getId());
        }
    }

    /** 服务停机、历史数据或同步创建失败后的补偿；计划日仍按实际完工日计算。 */
    public int backfillMissing() {
        List<WorkOrder> orders = orderMapper.listCompletedWithoutRevisit();
        int created = 0;
        for (WorkOrder order : orders) {
            try {
                Revisit before = byOrder(order.getId());
                if (before == null) {
                    createIfAbsent(order);
                    created++;
                }
            } catch (Exception e) {
                log.error("补建回访任务失败 orderId={} orderNo={}", order.getId(), order.getOrderNo(), e);
            }
        }
        if (created > 0) {
            log.info("已补建 {} 条完工回访任务", created);
        }
        return created;
    }

    @Scheduled(fixedDelayString = "${revisit.backfill-interval-ms:600000}",
            initialDelayString = "${revisit.backfill-initial-delay-ms:15000}", zone = "Asia/Shanghai")
    public void scheduledBackfill() {
        backfillMissing();
    }

    public PageResult<RevisitVO> page(RevisitQuery q) {
        long pageNo = Math.max(1, q.getPageNo());
        long pageSize = Math.min(100, Math.max(1, q.getPageSize()));
        IPage<RevisitVO> page = revisitMapper.pageVO(Page.of(pageNo, pageSize), q);
        LocalDate today = LocalDate.now();
        page.getRecords().forEach(r -> fillDue(r, today));
        return PageResult.of(page.getRecords(), page.getTotal(), pageNo, pageSize);
    }

    public RevisitSummaryVO summary() {
        LocalDate today = LocalDate.now();
        RevisitSummaryVO vo = new RevisitSummaryVO();
        vo.setPending((int) count(new LambdaQueryWrapper<Revisit>().eq(Revisit::getStatus, Revisit.PENDING)));
        vo.setOverdue((int) count(new LambdaQueryWrapper<Revisit>().eq(Revisit::getStatus, Revisit.PENDING)
                .lt(Revisit::getPlanDate, today)));
        vo.setToday((int) count(new LambdaQueryWrapper<Revisit>().eq(Revisit::getStatus, Revisit.PENDING)
                .eq(Revisit::getPlanDate, today)));
        vo.setDoneToday((int) count(new LambdaQueryWrapper<Revisit>().eq(Revisit::getStatus, Revisit.DONE)
                .ge(Revisit::getHandledAt, today.atStartOfDay())
                .lt(Revisit::getHandledAt, today.plusDays(1).atStartOfDay())));
        return vo;
    }

    @Transactional
    public void submit(Long id, RevisitSubmitRequest req, LoginUser user) {
        Revisit revisit = getOrThrow(id);
        if (!Revisit.PENDING.equals(revisit.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该回访已完成，请勿重复提交");
        }
        WorkOrder order = orderService.getOrThrow(revisit.getOrderId());
        if (!OrderStatus.COMPLETED.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前不是已完工状态，无法提交回访，请刷新核对");
        }
        LocalDateTime now = LocalDateTime.now();
        int changed = revisitMapper.submitPending(id, req.getScore(), req.getContent().trim(),
                user.getUserId(), now);
        if (changed != 1) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该回访已被其他客服处理，请刷新后查看");
        }
        orderService.transit(order, OrderStatus.REVISITED, user.getUserId(), user.getRealName(), "ADMIN",
                "T+1 回访完成，客户评分 " + req.getScore());
    }

    /** 已完成回访才能转投诉；同一回访重复点击返回已有投诉，不重复建单。 */
    @Transactional
    public ComplaintVO toComplaint(Long id, ToComplaintRequest req, LoginUser user) {
        Revisit revisit = getOrThrow(id);
        if (!Revisit.DONE.equals(revisit.getStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "请先提交回访结果，再将问题转为投诉");
        }
        WorkOrder order = orderService.getOrThrow(revisit.getOrderId());
        ComplaintVO complaint = complaintService.createFromRevisit(revisit, order, req, user);
        orderService.logEvent(order, user.getUserId(), user.getRealName(), "ADMIN",
                "回访转投诉：" + complaint.getComplaintNo());
        return complaint;
    }

    public Revisit getOrThrow(Long id) {
        Revisit revisit = revisitMapper.selectById(id);
        if (revisit == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "回访任务不存在");
        }
        return revisit;
    }

    private Revisit byOrder(Long orderId) {
        return revisitMapper.selectOne(new LambdaQueryWrapper<Revisit>()
                .eq(Revisit::getOrderId, orderId).last("LIMIT 1"));
    }

    private long count(LambdaQueryWrapper<Revisit> wrapper) {
        return revisitMapper.selectCount(wrapper);
    }

    private void fillDue(RevisitVO vo, LocalDate today) {
        if (Revisit.DONE.equals(vo.getStatus())) {
            vo.setDueState("DONE");
            vo.setDueLabel("已回访");
        } else if (vo.getPlanDate().isBefore(today)) {
            vo.setDueState("OVERDUE");
            vo.setDueLabel("已逾期");
        } else if (vo.getPlanDate().isEqual(today)) {
            vo.setDueState("TODAY");
            vo.setDueLabel("今日到期");
        } else {
            vo.setDueState("FUTURE");
            vo.setDueLabel("待到期");
        }
    }
}
