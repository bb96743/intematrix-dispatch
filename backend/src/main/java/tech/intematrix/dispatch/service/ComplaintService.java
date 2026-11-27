package tech.intematrix.dispatch.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.service.dto.ComplaintCreateRequest;
import tech.intematrix.dispatch.service.dto.ComplaintDetailVO;
import tech.intematrix.dispatch.service.dto.ComplaintHandleRequest;
import tech.intematrix.dispatch.service.dto.ComplaintQuery;
import tech.intematrix.dispatch.service.dto.ComplaintVO;
import tech.intematrix.dispatch.service.dto.ToComplaintRequest;
import tech.intematrix.dispatch.service.entity.Complaint;
import tech.intematrix.dispatch.service.entity.ComplaintLog;
import tech.intematrix.dispatch.service.entity.Revisit;
import tech.intematrix.dispatch.service.mapper.ComplaintLogMapper;
import tech.intematrix.dispatch.service.mapper.ComplaintMapper;

import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class ComplaintService {

    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("yyyyMMdd");

    private final ComplaintMapper complaintMapper;
    private final ComplaintLogMapper logMapper;
    private final WorkOrderMapper orderMapper;
    private final StringRedisTemplate redis;

    public PageResult<ComplaintVO> page(ComplaintQuery q) {
        long pageNo = Math.max(1, q.getPageNo());
        long pageSize = Math.min(100, Math.max(1, q.getPageSize()));
        IPage<ComplaintVO> page = complaintMapper.pageVO(Page.of(pageNo, pageSize), q);
        return PageResult.of(page.getRecords(), page.getTotal(), pageNo, pageSize);
    }

    public Map<String, Integer> summary() {
        Map<String, Integer> result = new LinkedHashMap<>();
        result.put("pending", (int) countStatus(Complaint.PENDING));
        result.put("processing", (int) countStatus(Complaint.PROCESSING));
        result.put("resolved", (int) countStatus(Complaint.RESOLVED));
        result.put("closed", (int) countStatus(Complaint.CLOSED));
        return result;
    }

    public ComplaintDetailVO detail(Long id) {
        ComplaintVO complaint = complaintMapper.getVO(id);
        if (complaint == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "投诉不存在");
        }
        List<ComplaintLog> records = logMapper.selectList(new LambdaQueryWrapper<ComplaintLog>()
                .eq(ComplaintLog::getComplaintId, id)
                .orderByAsc(ComplaintLog::getCreatedAt).orderByAsc(ComplaintLog::getId));
        ComplaintDetailVO detail = new ComplaintDetailVO();
        detail.setComplaint(complaint);
        detail.setRecords(records);
        return detail;
    }

    @Transactional
    public ComplaintVO createManual(ComplaintCreateRequest req, LoginUser user) {
        WorkOrder order = orderMapper.selectOne(new LambdaQueryWrapper<WorkOrder>()
                .eq(WorkOrder::getOrderNo, req.getOrderNo().trim()).last("LIMIT 1"));
        if (order == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "关联工单不存在，请核对工单号");
        }
        Complaint complaint = newComplaint(order, null, req.getType(), req.getContent());
        insertWithNumberRetry(complaint);
        appendLog(complaint.getId(), null, Complaint.PENDING, "人工登记投诉：" + complaint.getContent(), user);
        return complaintMapper.getVO(complaint.getId());
    }

    @Transactional
    public ComplaintVO createFromRevisit(Revisit revisit, WorkOrder order, ToComplaintRequest req, LoginUser user) {
        Complaint existing = byRevisit(revisit.getId());
        if (existing != null) {
            return complaintMapper.getVO(existing.getId());
        }
        Complaint complaint = newComplaint(order, revisit.getId(), req.getType(), req.getContent());
        complaint.setSource(Complaint.SOURCE_REVISIT);
        try {
            insertWithNumberRetry(complaint);
        } catch (DuplicateKeyException e) {
            Complaint concurrent = byRevisit(revisit.getId());
            if (concurrent != null) {
                return complaintMapper.getVO(concurrent.getId());
            }
            throw e;
        }
        appendLog(complaint.getId(), null, Complaint.PENDING,
                "回访转入投诉（评分 " + revisit.getScore() + " 星）：" + complaint.getContent(), user);
        return complaintMapper.getVO(complaint.getId());
    }

    @Transactional
    public ComplaintDetailVO handle(Long id, ComplaintHandleRequest req, LoginUser user) {
        Complaint complaint = complaintMapper.selectById(id);
        if (complaint == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "投诉不存在");
        }
        String from = complaint.getStatus();
        String target = req.getTargetStatus().trim().toUpperCase();
        String note = req.getNote() == null ? "" : req.getNote().trim();
        assertTransition(from, target);
        if (Complaint.RESOLVED.equals(target) && note.isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请填写处理结果后再标记已解决");
        }
        if (note.isEmpty()) {
            note = Complaint.PROCESSING.equals(target) ? "客服已受理，开始核实处理" : "处理完成，关闭投诉";
        }

        LocalDateTime now = LocalDateTime.now();
        LambdaUpdateWrapper<Complaint> update = new LambdaUpdateWrapper<Complaint>()
                .eq(Complaint::getId, id).eq(Complaint::getStatus, from)
                .set(Complaint::getStatus, target)
                .set(Complaint::getHandlerId, user.getUserId())
                .set(Complaint::getUpdatedAt, now);
        if (Complaint.RESOLVED.equals(target)) {
            update.set(Complaint::getHandleResult, note).set(Complaint::getHandledAt, now);
        }
        if (complaintMapper.update(null, update) != 1) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该投诉已被其他客服处理，请刷新后查看");
        }
        appendLog(id, from, target, note, user);
        return detail(id);
    }

    private Complaint newComplaint(WorkOrder order, Long revisitId, String type, String content) {
        Complaint complaint = new Complaint();
        complaint.setRevisitId(revisitId);
        complaint.setOrderId(order.getId());
        complaint.setTechnicianId(order.getTechnicianId());
        complaint.setCustomerName(order.getCustomerName());
        complaint.setCustomerPhone(order.getCustomerPhone());
        complaint.setType(type.trim());
        complaint.setContent(content.trim());
        complaint.setStatus(Complaint.PENDING);
        complaint.setSource(Complaint.SOURCE_MANUAL);
        return complaint;
    }

    /** Redis 取号 + 数据库最大值兜底，唯一键冲突时重试。 */
    private void insertWithNumberRetry(Complaint complaint) {
        for (int i = 0; i < 3; i++) {
            complaint.setComplaintNo(nextComplaintNo());
            try {
                complaintMapper.insert(complaint);
                return;
            } catch (DuplicateKeyException e) {
                if (complaint.getRevisitId() != null) {
                    throw e;
                }
                if (i == 2) {
                    throw new BizException(ErrorCode.SERVER_ERROR, "投诉编号生成失败，请重试");
                }
            }
        }
    }

    private String nextComplaintNo() {
        String day = LocalDate.now().format(DAY);
        String key = "complaint:seq:" + day;
        Long seq = redis.opsForValue().increment(key);
        redis.expire(key, Duration.ofDays(2));
        int dbMax = complaintMapper.maxSeqOfDay(day);
        long current = seq == null ? 0 : seq;
        if (current <= dbMax) {
            current = dbMax + 1L;
            redis.opsForValue().set(key, String.valueOf(current), Duration.ofDays(2));
        }
        return "TS" + day + String.format("%03d", current);
    }

    private void assertTransition(String from, String target) {
        boolean valid = switch (from) {
            case Complaint.PENDING -> Complaint.PROCESSING.equals(target);
            case Complaint.PROCESSING -> Complaint.RESOLVED.equals(target);
            case Complaint.RESOLVED -> Complaint.CLOSED.equals(target);
            default -> false;
        };
        if (!valid) {
            String message = Complaint.CLOSED.equals(from) ? "该投诉已关闭，不能再次处理"
                    : "投诉必须按「待处理 → 处理中 → 已解决 → 已关闭」逐级流转";
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL, message);
        }
    }

    private Complaint byRevisit(Long revisitId) {
        return complaintMapper.selectOne(new LambdaQueryWrapper<Complaint>()
                .eq(Complaint::getRevisitId, revisitId).last("LIMIT 1"));
    }

    private long countStatus(String status) {
        return complaintMapper.selectCount(new LambdaQueryWrapper<Complaint>().eq(Complaint::getStatus, status));
    }

    private void appendLog(Long complaintId, String from, String to, String content, LoginUser user) {
        ComplaintLog item = new ComplaintLog();
        item.setComplaintId(complaintId);
        item.setFromStatus(from);
        item.setToStatus(to);
        item.setContent(content);
        item.setOperatorId(user.getUserId());
        item.setOperatorName(user.getRealName());
        item.setCreatedAt(LocalDateTime.now());
        logMapper.insert(item);
    }
}
