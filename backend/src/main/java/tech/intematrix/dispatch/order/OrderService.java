package tech.intematrix.dispatch.order;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.dto.OrderCreateRequest;
import tech.intematrix.dispatch.order.dto.OrderQuery;
import tech.intematrix.dispatch.order.dto.OrderVO;
import tech.intematrix.dispatch.order.entity.OrderStatusLog;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.OrderAssignmentMapper;
import tech.intematrix.dispatch.order.mapper.OrderStatusLogMapper;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class OrderService {

    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("yyyyMMdd");

    private final WorkOrderMapper orderMapper;
    private final OrderStatusLogMapper statusLogMapper;
    private final OrderAssignmentMapper assignmentMapper;
    private final TechnicianMapper technicianMapper;
    private final StringRedisTemplate redis;

    // ---------------------------------------------------------------- 查询

    public PageResult<OrderVO> page(OrderQuery q) {
        LambdaQueryWrapper<WorkOrder> w = new LambdaQueryWrapper<>();
        if (hasText(q.getCity())) {
            w.eq(WorkOrder::getCity, q.getCity());
        }
        if (hasText(q.getDistrict())) {
            w.eq(WorkOrder::getDistrict, q.getDistrict());
        }
        if (hasText(q.getStatus())) {
            w.in(WorkOrder::getStatus, Arrays.asList(q.getStatus().split(",")));
        }
        if (hasText(q.getProductType())) {
            w.eq(WorkOrder::getProductType, q.getProductType());
        }
        if (hasText(q.getServiceType())) {
            w.eq(WorkOrder::getServiceType, q.getServiceType());
        }
        if (q.getTechnicianId() != null) {
            w.eq(WorkOrder::getTechnicianId, q.getTechnicianId());
        }
        if (hasText(q.getKeyword())) {
            String kw = q.getKeyword().trim();
            w.and(x -> x.like(WorkOrder::getOrderNo, kw)
                    .or().like(WorkOrder::getCustomerName, kw)
                    .or().like(WorkOrder::getCustomerPhone, kw)
                    .or().like(WorkOrder::getAddress, kw));
        }
        if (hasText(q.getStartDate())) {
            w.ge(WorkOrder::getCreatedAt, LocalDate.parse(q.getStartDate()).atStartOfDay());
        }
        if (hasText(q.getEndDate())) {
            w.lt(WorkOrder::getCreatedAt, LocalDate.parse(q.getEndDate()).plusDays(1).atStartOfDay());
        }
        w.orderByDesc(WorkOrder::getCreatedAt);

        Page<WorkOrder> page = orderMapper.selectPage(new Page<>(q.getPageNo(), q.getPageSize()), w);
        Map<Long, Technician> techMap = loadTechnicians(page.getRecords().stream()
                .map(WorkOrder::getTechnicianId).filter(Objects::nonNull).distinct().toList());
        List<OrderVO> vos = page.getRecords().stream()
                // 待派工单的 technicianId 为 null，且此时 techMap 可能是 Map.of()（不可变集合不接受 null key）
                .map(o -> toVO(o, o.getTechnicianId() == null ? null : techMap.get(o.getTechnicianId())))
                .toList();
        return PageResult.of(vos, page.getTotal(), q.getPageNo(), q.getPageSize());
    }

    public OrderVO detail(Long id) {
        WorkOrder order = getOrThrow(id);
        Technician tech = order.getTechnicianId() == null ? null : technicianMapper.selectById(order.getTechnicianId());
        return toVO(order, tech);
    }

    public WorkOrder getOrThrow(Long id) {
        WorkOrder order = orderMapper.selectById(id);
        if (order == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "工单不存在");
        }
        return order;
    }

    public List<OrderStatusLog> timeline(Long orderId) {
        return statusLogMapper.listByOrder(orderId);
    }

    // ---------------------------------------------------------------- 写操作

    @Transactional
    public OrderVO create(OrderCreateRequest req, Long operatorId, String operatorName) {
        WorkOrder order = new WorkOrder();
        order.setOrderNo(nextOrderNo());
        order.setCustomerName(req.getCustomerName());
        order.setCustomerPhone(req.getCustomerPhone());
        order.setCity(req.getCity());
        order.setDistrict(req.getDistrict());
        order.setAddress(req.getAddress());
        order.setLng(req.getLng());
        order.setLat(req.getLat());
        order.setProductType(req.getProductType());
        order.setServiceType(req.getServiceType());
        order.setRequireTime(req.getRequireTime());
        order.setRemark(req.getRemark());
        order.setStatus(OrderStatus.WAIT_DISPATCH.name());
        order.setDispatchCount(0);
        order.setDoorFee(req.getDoorFee() == null ? new BigDecimal("50.00") : req.getDoorFee());
        order.setMaterialFee(BigDecimal.ZERO);
        order.setTotalFee(order.getDoorFee());
        order.setCheckinAbnormal(0);
        order.setEvidenceOk(0);
        order.setCreatedBy(operatorId);
        orderMapper.insert(order);

        writeLog(order.getId(), null, OrderStatus.WAIT_DISPATCH, operatorId, operatorName, "ADMIN", "创建工单");
        return detail(order.getId());
    }

    @Transactional
    public void cancel(Long orderId, String reason, Long operatorId, String operatorName, String client) {
        WorkOrder order = getOrThrow(orderId);
        if (!hasText(reason)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请填写取消原因");
        }
        transit(order, OrderStatus.CANCELLED, operatorId, operatorName, client, "取消原因：" + reason);

        WorkOrder update = new WorkOrder();
        update.setId(orderId);
        update.setCancelReason(reason);
        orderMapper.updateById(update);

        if (order.getTechnicianId() != null) {
            technicianMapper.changeLoad(order.getTechnicianId(), -1);
        }
    }

    /**
     * 统一的状态流转入口：先过状态机白名单，再落库 + 写时间轴。
     */
    @Transactional
    public void transit(WorkOrder order, OrderStatus target, Long operatorId, String operatorName,
                        String client, String remark) {
        OrderStateMachine.assertCanTransit(order.getStatus(), target);

        WorkOrder update = new WorkOrder();
        update.setId(order.getId());
        update.setStatus(target.name());
        LocalDateTime now = LocalDateTime.now();
        switch (target) {
            case DISPATCHED -> update.setDispatchedAt(now);
            case ACCEPTED -> update.setAcceptedAt(now);
            case ON_THE_WAY -> update.setDepartedAt(now);
            case IN_SERVICE -> update.setArrivedAt(now);
            case COMPLETED -> update.setFinishedAt(now);
            case REVISITED -> update.setRevisitedAt(now);
            default -> {
            }
        }
        orderMapper.updateById(update);

        writeLog(order.getId(), OrderStatus.of(order.getStatus()), target, operatorId, operatorName, client, remark);
        order.setStatus(target.name());
    }

    public void writeLog(Long orderId, Object from, OrderStatus to, Long operatorId, String operatorName,
                         String client, String remark) {
        OrderStatusLog logItem = new OrderStatusLog();
        logItem.setOrderId(orderId);
        logItem.setFromStatus(from == null ? null : String.valueOf(from instanceof OrderStatus s ? s.name() : from));
        logItem.setToStatus(to.name());
        logItem.setOperatorId(operatorId);
        logItem.setOperatorName(operatorName);
        logItem.setClient(client == null ? "ADMIN" : client);
        logItem.setRemark(remark);
        logItem.setCreatedAt(LocalDateTime.now());
        statusLogMapper.insert(logItem);
    }

    /**
     * 记录一次"状态未变但业务发生了动作"的事件（如已派状态下换人）。
     * 不走状态机，但要在时间轴上留痕。
     */
    public void logEvent(WorkOrder order, Long operatorId, String operatorName, String client, String remark) {
        writeLog(order.getId(), order.getStatus(), OrderStatus.of(order.getStatus()),
                operatorId, operatorName, client, remark);
    }

    /** 局部更新（只更新非空字段），调用前需自行保证字段白名单 */
    public void updatePatch(WorkOrder patch) {
        if (patch.getId() == null) {
            throw new BizException(ErrorCode.PARAM_INVALID, "缺少工单 id");
        }
        orderMapper.updateById(patch);
    }

    // ---------------------------------------------------------------- 工具

    public Map<Long, Technician> loadTechnicians(List<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Map.of();
        }
        return technicianMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(Technician::getId, Function.identity()));
    }

    public OrderVO toVO(WorkOrder o, Technician tech) {
        OrderVO vo = new OrderVO();
        vo.setId(o.getId());
        vo.setOrderNo(o.getOrderNo());
        vo.setCustomerName(o.getCustomerName());
        vo.setCustomerPhone(o.getCustomerPhone());
        vo.setCity(o.getCity());
        vo.setDistrict(o.getDistrict());
        vo.setAddress(o.getAddress());
        vo.setLng(o.getLng());
        vo.setLat(o.getLat());
        vo.setProductType(o.getProductType());
        vo.setServiceType(o.getServiceType());
        vo.setRequireTime(o.getRequireTime());
        vo.setRemark(o.getRemark());
        vo.setStatus(o.getStatus());
        vo.setStatusLabel(OrderStatus.of(o.getStatus()).getLabel());
        vo.setAllowedNext(OrderStateMachine.allowedNext(o.getStatus()));
        vo.setTechnicianId(o.getTechnicianId());
        vo.setDispatchCount(o.getDispatchCount());
        vo.setDoorFee(o.getDoorFee());
        vo.setMaterialFee(o.getMaterialFee());
        vo.setTotalFee(o.getTotalFee());
        vo.setCheckinAbnormal(o.getCheckinAbnormal());
        vo.setEvidenceOk(o.getEvidenceOk());
        vo.setCreatedAt(o.getCreatedAt());
        vo.setDispatchedAt(o.getDispatchedAt());
        vo.setAcceptedAt(o.getAcceptedAt());
        vo.setDepartedAt(o.getDepartedAt());
        vo.setArrivedAt(o.getArrivedAt());
        vo.setFinishedAt(o.getFinishedAt());
        vo.setRevisitedAt(o.getRevisitedAt());
        if (tech != null) {
            vo.setTechnicianName(tech.getName());
            vo.setTechnicianPhone(tech.getPhone());
        }
        return vo;
    }

    /**
     * WO + yyyyMMdd + 3 位流水。
     * <p>
     * Redis 自增负责并发下的快速取号，但 Redis 可能被清空、过期或换实例，
     * 因此每次都拿数据库当天最大序号做一次兜底：自增值落后于库内数据时，以库为准。
     * 工单号是给客户的凭证，宁可多一次索引查询也不能重复。
     */
    private String nextOrderNo() {
        String day = LocalDate.now().format(DAY);
        String key = "order:seq:" + day;
        Long seq = redis.opsForValue().increment(key);
        redis.expire(key, Duration.ofDays(2));

        int dbMax = orderMapper.maxSeqOfDay(day);
        long current = seq == null ? 0 : seq;
        if (current <= dbMax) {
            current = dbMax + 1L;
            redis.opsForValue().set(key, String.valueOf(current), Duration.ofDays(2));
        }
        return "WO" + day + String.format("%03d", current);
    }

    public static boolean hasText(String s) {
        return s != null && !s.isBlank();
    }

    /** 派工历史（供详情页时间轴） */
    public List<Object> assignmentHistory(Long orderId) {
        return new ArrayList<>(assignmentMapper.listByOrder(orderId));
    }
}
