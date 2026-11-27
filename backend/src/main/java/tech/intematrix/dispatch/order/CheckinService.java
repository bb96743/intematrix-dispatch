package tech.intematrix.dispatch.order;

import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.GeoUtils;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.order.dto.CheckinAuditRequest;
import tech.intematrix.dispatch.order.dto.CheckinQuery;
import tech.intematrix.dispatch.order.dto.CheckinRequest;
import tech.intematrix.dispatch.order.dto.CheckinVO;
import tech.intematrix.dispatch.order.entity.OrderCheckin;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.OrderCheckinMapper;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.system.ConfigService;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * 到场打卡。
 * <p>
 * 三条判定线，任一命中即判异常并转入人工审核：
 * <ol>
 *   <li>偏差超阈值（默认 500 米）——防止"人没到先点到达"</li>
 *   <li>定位精度过低（默认 100 米）——基站定位、室内漂移不足以证明到场</li>
 *   <li>设备声明模拟定位——直接判异常，除非后台显式放开</li>
 * </ol>
 * 异常不影响打卡数据入库，但会拦住"开始服务"，必须客服审核放行。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CheckinService {

    private final OrderCheckinMapper checkinMapper;
    private final WorkOrderMapper orderMapper;
    private final TechnicianMapper technicianMapper;
    private final OrderService orderService;
    private final ConfigService configService;

    // ---------------------------------------------------------------- 师傅端

    /**
     * 到场打卡。前置条件：工单已"出发"（ON_THE_WAY），否则说明师傅根本没出发。
     */
    @Transactional
    public CheckinVO checkin(Long orderId, Long techId, CheckinRequest req, LoginUser user) {
        if (!GeoUtils.isValidLngLat(req.getLng(), req.getLat())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "定位坐标不合法，请开启定位后重试");
        }
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!techId.equals(order.getTechnicianId())) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "该工单不属于当前师傅");
        }
        if (!OrderStatus.ON_THE_WAY.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，请先点击「出发」再打卡");
        }

        OrderCheckin existing = checkinMapper.findByOrderAndTech(orderId, techId);
        if (existing != null) {
            assertCanReCheckin(existing);
        }

        // ---- 服务端计算偏差，不采信客户端
        double distance = GeoUtils.distanceMeters(req.getLng(), req.getLat(), order.getLng(), order.getLat());
        List<String> reasons = new ArrayList<>();

        double maxDeviation = configService.getDouble("checkin.max_deviation_m", 500);
        if (Double.isNaN(distance)) {
            reasons.add("工单地址坐标缺失，无法核验到场位置");
        } else if (distance > maxDeviation) {
            reasons.add(String.format("定位与工单地址偏差 %s，超过 %.0f 米阈值",
                    GeoUtils.describe(distance), maxDeviation));
        }

        double maxAccuracy = configService.getDouble("checkin.max_accuracy_m", 100);
        BigDecimal accuracy = req.getAccuracyM();
        if (accuracy != null && accuracy.doubleValue() > maxAccuracy) {
            reasons.add(String.format("定位精度 ±%.0f 米，低于 ±%.0f 米的核验要求",
                    accuracy.doubleValue(), maxAccuracy));
        }

        boolean mock = Boolean.TRUE.equals(req.getMockLocation());
        boolean allowMock = configService.getBoolean("checkin.allow_mock", false);
        if (mock && !allowMock) {
            reasons.add("设备处于模拟定位环境，打卡不予采信");
        }

        boolean abnormal = !reasons.isEmpty();
        LocalDateTime now = LocalDateTime.now();

        OrderCheckin record = existing != null ? existing : new OrderCheckin();
        record.setOrderId(orderId);
        record.setTechnicianId(techId);
        record.setCheckinAt(now);
        record.setLng(req.getLng());
        record.setLat(req.getLat());
        record.setAccuracyM(accuracy);
        record.setAddressText(req.getAddressText());
        record.setDeviationM(toMeters(distance));
        record.setStatus(abnormal ? "ABNORMAL" : "NORMAL");
        record.setAbnormalReason(abnormal ? String.join("；", reasons) : null);
        record.setPhotoUrl(req.getPhotoUrl());
        record.setDeviceId(req.getDeviceId());
        record.setMockLocation(mock ? 1 : 0);
        // 正常打卡无需审核，异常打卡进入待审核
        record.setAuditStatus(abnormal ? "PENDING" : "NONE");
        record.setAuditBy(null);
        record.setAuditAt(null);
        record.setAuditRemark(null);

        if (existing == null) {
            record.setCreatedAt(now);
            checkinMapper.insert(record);
        } else {
            checkinMapper.updateById(record);
        }

        // 工单异常标记：用于列表标红与后续验收统计
        orderMapper.update(null, new LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, orderId)
                .set(WorkOrder::getCheckinAbnormal, abnormal ? 1 : 0));

        // 顺手更新师傅最后位置，供派工推荐算距离
        technicianMapper.update(null, new LambdaUpdateWrapper<Technician>()
                .eq(Technician::getId, techId)
                .set(Technician::getLastLng, req.getLng())
                .set(Technician::getLastLat, req.getLat())
                .set(Technician::getLastReportAt, now));

        String remark = abnormal
                ? "到场打卡异常，转人工审核：" + String.join("；", reasons)
                : "到场打卡正常，偏差 " + GeoUtils.describe(distance);
        if (existing != null) {
            remark = "重新打卡：" + remark;
        }
        orderService.logEvent(order, user.getUserId(), user.getRealName(), "APP", remark);

        log.info("打卡 order={} tech={} deviation={}m abnormal={}", orderId, techId,
                record.getDeviationM(), abnormal);

        CheckinVO vo = toVO(record, order, null);
        vo.setTip(abnormal
                ? "打卡已记录，但定位异常，需客服审核通过后才能开始服务"
                : "打卡成功，可以开始服务");
        return vo;
    }

    /** 师傅端查看本单打卡状态，用于详情页按钮态 */
    public CheckinVO myCheckin(Long orderId, Long techId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!techId.equals(order.getTechnicianId())) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "该工单不属于当前师傅");
        }
        OrderCheckin record = checkinMapper.findByOrderAndTech(orderId, techId);
        if (record == null) {
            return null;
        }
        return toVO(record, order, null);
    }

    // ---------------------------------------------------------------- 后台

    public PageResult<CheckinVO> page(CheckinQuery q) {
        IPage<CheckinVO> page = checkinMapper.pageVO(new Page<>(q.getPageNo(), q.getPageSize()), q);
        page.getRecords().forEach(vo -> {
            vo.setStatusLabel("ABNORMAL".equals(vo.getStatus()) ? "异常" : "正常");
            vo.setAuditStatusLabel(auditLabel(vo.getAuditStatus()));
            vo.setBlocking(blocking(vo.getStatus(), vo.getAuditStatus()));
        });
        return PageResult.of(page.getRecords(), page.getTotal(), q.getPageNo(), q.getPageSize());
    }

    /**
     * 异常打卡审核。通过则放行开工，驳回则保持拦截并说明补正要求。
     */
    @Transactional
    public void audit(Long checkinId, CheckinAuditRequest req, LoginUser admin) {
        OrderCheckin record = checkinMapper.selectById(checkinId);
        if (record == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "打卡记录不存在");
        }
        if (!"PENDING".equals(record.getAuditStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "该打卡当前为「" + auditLabel(record.getAuditStatus()) + "」，无需重复审核");
        }
        if (!req.getPass() && !OrderService.hasText(req.getRemark())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "驳回时必须填写原因，便于师傅补正");
        }

        boolean pass = Boolean.TRUE.equals(req.getPass());
        record.setAuditStatus(pass ? "PASS" : "REJECT");
        record.setAuditBy(admin.getUserId());
        record.setAuditAt(LocalDateTime.now());
        record.setAuditRemark(req.getRemark());
        checkinMapper.updateById(record);

        WorkOrder order = orderService.getOrThrow(record.getOrderId());
        orderMapper.update(null, new LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, order.getId())
                .set(WorkOrder::getCheckinAbnormal, pass ? 0 : 1));

        orderService.logEvent(order, admin.getUserId(), admin.getRealName(), "ADMIN",
                pass
                        ? "异常打卡审核通过：" + nullToEmpty(req.getRemark())
                        : "异常打卡驳回：" + req.getRemark());
    }

    // ---------------------------------------------------------------- 开工校验

    /**
     * 供"开始服务"调用：没有打卡、或打卡异常未放行，一律拒绝。
     */
    public void assertCheckinValid(Long orderId, Long techId) {
        OrderCheckin record = checkinMapper.findByOrderAndTech(orderId, techId);
        if (record == null) {
            throw new BizException(ErrorCode.CHECKIN_NOT_PASSED, "请先完成到场打卡，再开始服务");
        }
        if (blocking(record.getStatus(), record.getAuditStatus())) {
            String reason = record.getAbnormalReason() == null ? "定位异常" : record.getAbnormalReason();
            if ("REJECT".equals(record.getAuditStatus())) {
                throw new BizException(ErrorCode.CHECKIN_NOT_PASSED,
                        "打卡已被客服驳回（" + nullToEmpty(record.getAuditRemark()) + "），请重新打卡");
            }
            throw new BizException(ErrorCode.CHECKIN_NOT_PASSED,
                    "打卡异常待客服审核（" + reason + "），审核通过后才能开始服务");
        }
    }

    // ---------------------------------------------------------------- 内部

    private void assertCanReCheckin(OrderCheckin existing) {
        String audit = existing.getAuditStatus();
        if ("PASS".equals(audit)) {
            throw new BizException(ErrorCode.CHECKIN_DUPLICATE, "该工单打卡已审核通过，无需重复打卡");
        }
        if ("PENDING".equals(audit)) {
            throw new BizException(ErrorCode.CHECKIN_DUPLICATE, "打卡已提交，正在等待客服审核，请勿重复提交");
        }
        if ("NONE".equals(audit)) {
            throw new BizException(ErrorCode.CHECKIN_DUPLICATE, "该工单已正常打卡，无需重复打卡");
        }
        // REJECT：允许覆盖原记录重新打卡，审核痕迹保留在工单时间轴上
    }

    private boolean blocking(String status, String auditStatus) {
        if (!"ABNORMAL".equals(status)) {
            return false;
        }
        return !"PASS".equals(auditStatus);
    }

    private String auditLabel(String auditStatus) {
        return switch (auditStatus == null ? "NONE" : auditStatus) {
            case "PENDING" -> "待审核";
            case "PASS" -> "已通过";
            case "REJECT" -> "已驳回";
            default -> "无需审核";
        };
    }

    private BigDecimal toMeters(double distance) {
        if (Double.isNaN(distance) || Double.isInfinite(distance)) {
            return BigDecimal.ZERO;
        }
        return BigDecimal.valueOf(distance).setScale(2, RoundingMode.HALF_UP);
    }

    private CheckinVO toVO(OrderCheckin c, WorkOrder order, Technician tech) {
        CheckinVO vo = new CheckinVO();
        vo.setId(c.getId());
        vo.setOrderId(c.getOrderId());
        vo.setTechnicianId(c.getTechnicianId());
        vo.setCheckinAt(c.getCheckinAt());
        vo.setLng(c.getLng());
        vo.setLat(c.getLat());
        vo.setAccuracyM(c.getAccuracyM());
        vo.setAddressText(c.getAddressText());
        vo.setDeviationM(c.getDeviationM());
        vo.setStatus(c.getStatus());
        vo.setStatusLabel("ABNORMAL".equals(c.getStatus()) ? "异常" : "正常");
        vo.setAbnormalReason(c.getAbnormalReason());
        vo.setPhotoUrl(c.getPhotoUrl());
        vo.setDeviceId(c.getDeviceId());
        vo.setMockLocation(c.getMockLocation());
        vo.setAuditStatus(c.getAuditStatus());
        vo.setAuditStatusLabel(auditLabel(c.getAuditStatus()));
        vo.setAuditAt(c.getAuditAt());
        vo.setAuditRemark(c.getAuditRemark());
        vo.setCreatedAt(c.getCreatedAt());
        vo.setBlocking(blocking(c.getStatus(), c.getAuditStatus()));
        if (order != null) {
            vo.setOrderNo(order.getOrderNo());
            vo.setCustomerName(order.getCustomerName());
            vo.setCustomerPhone(order.getCustomerPhone());
            vo.setAddress(order.getAddress());
            vo.setCity(order.getCity());
            vo.setDistrict(order.getDistrict());
            vo.setOrderStatus(order.getStatus());
        }
        if (tech != null) {
            vo.setTechnicianName(tech.getName());
            vo.setTechNo(tech.getTechNo());
        }
        return vo;
    }

    private String nullToEmpty(String s) {
        return s == null ? "" : s;
    }
}
