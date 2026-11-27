package tech.intematrix.dispatch.order;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.order.dto.OrderVO;
import tech.intematrix.dispatch.order.entity.OrderStatusLog;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.service.RevisitService;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 师傅端工单操作。所有接口强制校验工单归属，杜绝越权看别人的单。
 */
@Service
@RequiredArgsConstructor
public class AppOrderService {

    private final OrderService orderService;
    private final CheckinService checkinService;
    private final EvidenceService evidenceService;
    private final RevisitService revisitService;
    private final WorkOrderMapper orderMapper;
    private final TechnicianMapper technicianMapper;

    public List<OrderVO> pending(Long techId) {
        return list(techId, OrderStatus.DISPATCHED.name());
    }

    public List<OrderVO> mine(Long techId, String status) {
        return list(techId, status);
    }

    private List<OrderVO> list(Long techId, String status) {
        LambdaQueryWrapper<WorkOrder> w = new LambdaQueryWrapper<WorkOrder>()
                .eq(WorkOrder::getTechnicianId, techId);
        if (OrderService.hasText(status)) {
            w.in(WorkOrder::getStatus, List.of(status.split(",")));
        } else {
            w.notIn(WorkOrder::getStatus, List.of(OrderStatus.WAIT_DISPATCH.name(), OrderStatus.CANCELLED.name()));
        }
        w.orderByDesc(WorkOrder::getCreatedAt);
        return orderMapper.selectList(w).stream().map(o -> orderService.toVO(o, null)).toList();
    }

    public OrderVO detail(Long orderId, Long techId) {
        WorkOrder order = requireOwn(orderId, techId);
        return orderService.detail(order.getId());
    }

    /** 我的工单流转记录。先校验归属，避免拿别人的 orderId 探时间轴。 */
    public List<OrderStatusLog> timeline(Long orderId, Long techId) {
        requireOwn(orderId, techId);
        return orderService.timeline(orderId);
    }

    @Transactional
    public void accept(Long orderId, LoginUser user) {
        Long techId = requireTechId(user);
        WorkOrder order = requireOwn(orderId, techId);
        if (!OrderStatus.DISPATCHED.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "该工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，无法接单");
        }
        orderService.transit(order, OrderStatus.ACCEPTED, user.getUserId(), user.getRealName(), "APP", "师傅接单");
    }

    @Transactional
    public void reject(Long orderId, LoginUser user, String reason) {
        Long techId = requireTechId(user);
        WorkOrder order = requireOwn(orderId, techId);
        if (!OrderService.hasText(reason)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请填写拒单原因");
        }
        orderService.transit(order, OrderStatus.WAIT_DISPATCH, user.getUserId(), user.getRealName(), "APP",
                "师傅拒单：" + reason);

        WorkOrder patch = new WorkOrder();
        // 拒单后工单回到待派，需要显式把师傅置空（updateById 默认忽略 null 字段）
        orderMapper.update(null, new com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, orderId)
                .set(WorkOrder::getTechnicianId, null)
                .set(WorkOrder::getDispatchedAt, null));
        technicianMapper.changeLoad(techId, -1);
    }

    @Transactional
    public void depart(Long orderId, LoginUser user) {
        Long techId = requireTechId(user);
        WorkOrder order = requireOwn(orderId, techId);
        if (!OrderStatus.ACCEPTED.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "该工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，无法出发");
        }
        orderService.transit(order, OrderStatus.ON_THE_WAY, user.getUserId(), user.getRealName(), "APP", "师傅出发");
    }

    /**
     * 开始服务。必须已到场打卡，且异常打卡需客服审核通过——这是"到场真实性"的硬闸门。
     */
    @Transactional
    public void start(Long orderId, LoginUser user) {
        Long techId = requireTechId(user);
        WorkOrder order = requireOwn(orderId, techId);
        if (!OrderStatus.ON_THE_WAY.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，无法开始服务");
        }
        checkinService.assertCheckinValid(orderId, techId);
        orderService.transit(order, OrderStatus.IN_SERVICE, user.getUserId(), user.getRealName(), "APP",
                "师傅到达现场并开始服务");
    }

    /**
     * 提交完工。前置必须齐全：有效打卡 + 安装前后照片 + 客户签名 + 已收款。
     * 缺任何一项都直接返回缺失清单，不允许"先完工后补材料"。
     */
    @Transactional
    public void complete(Long orderId, LoginUser user) {
        Long techId = requireTechId(user);
        WorkOrder order = requireOwn(orderId, techId);
        if (!OrderStatus.IN_SERVICE.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，只有服务中才能提交完工");
        }
        evidenceService.assertCompletable(order, techId);

        orderService.transit(order, OrderStatus.COMPLETED, user.getUserId(), user.getRealName(), "APP",
                "师傅提交完工，证据齐全");
        // transit 不会回填实体的 finishedAt，必须重查后按实际完工日生成 T+1 任务。
        revisitService.createIfAbsent(orderService.getOrThrow(orderId));
        evidenceService.markEvidenceOk(orderId, true);
        technicianMapper.changeLoad(techId, -1);
    }

    public Map<String, Object> homeSummary(Long techId) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("pendingCount", count(techId, OrderStatus.DISPATCHED.name()));
        data.put("acceptedCount", count(techId, OrderStatus.ACCEPTED.name()));
        data.put("onTheWayCount", count(techId, OrderStatus.ON_THE_WAY.name()));
        data.put("inServiceCount", count(techId, OrderStatus.IN_SERVICE.name()));
        data.put("completedCount", count(techId, OrderStatus.COMPLETED.name()));
        return data;
    }

    private long count(Long techId, String status) {
        return orderMapper.selectCount(new LambdaQueryWrapper<WorkOrder>()
                .eq(WorkOrder::getTechnicianId, techId)
                .eq(WorkOrder::getStatus, status));
    }

    private WorkOrder requireOwn(Long orderId, Long techId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!techId.equals(order.getTechnicianId())) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "该工单不属于当前师傅");
        }
        return order;
    }

    private Long requireTechId(LoginUser user) {
        if (user.getTechnicianId() == null) {
            throw new BizException(ErrorCode.NO_PERMISSION, "账号未绑定师傅档案");
        }
        return user.getTechnicianId();
    }
}
