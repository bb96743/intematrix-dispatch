package tech.intematrix.dispatch.order;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.order.dto.ChargeRequest;
import tech.intematrix.dispatch.order.dto.CheckinVO;
import tech.intematrix.dispatch.order.dto.EvidenceVO;
import tech.intematrix.dispatch.order.dto.PhotoUploadRequest;
import tech.intematrix.dispatch.order.dto.SignatureRequest;
import tech.intematrix.dispatch.order.entity.OrderCharge;
import tech.intematrix.dispatch.order.entity.OrderPhoto;
import tech.intematrix.dispatch.order.entity.OrderSignature;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.order.mapper.OrderChargeMapper;
import tech.intematrix.dispatch.order.mapper.OrderPhotoMapper;
import tech.intematrix.dispatch.order.mapper.OrderSignatureMapper;
import tech.intematrix.dispatch.order.mapper.WorkOrderMapper;
import tech.intematrix.dispatch.pay.PaymentGateway;
import tech.intematrix.dispatch.system.ConfigService;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * 过程留证：照片（带水印）、客户签名、收费登记。
 * <p>
 * 留证只在「服务中」允许提交——完工后再补照片等于事后造证，直接拒绝。
 * 完工守卫会在这里统一校验三件套是否齐全。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class EvidenceService {

    private static final Set<String> PHOTO_TYPES = Set.of("BEFORE", "AFTER", "SITE");
    /** 水印里必须能看出日期或时间，避免只打一个工单号糊弄 */
    private static final Pattern TIME_IN_WATERMARK =
            Pattern.compile("\\d{4}[-/]\\d{1,2}[-/]\\d{1,2}|\\d{1,2}:\\d{2}");

    private final OrderPhotoMapper photoMapper;
    private final OrderSignatureMapper signatureMapper;
    private final OrderChargeMapper chargeMapper;
    private final WorkOrderMapper orderMapper;
    private final TechnicianMapper technicianMapper;
    private final OrderService orderService;
    private final CheckinService checkinService;
    private final ConfigService configService;
    private final PaymentGateway paymentGateway;

    // ---------------------------------------------------------------- 照片

    @Transactional
    public OrderPhoto addPhoto(Long orderId, Long techId, PhotoUploadRequest req, String operatorName) {
        WorkOrder order = requireOwnInService(orderId, techId);

        String type = req.getPhotoType().toUpperCase();
        if (!PHOTO_TYPES.contains(type)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "照片类型只能为 BEFORE / AFTER / SITE");
        }
        String watermark = req.getWatermarkText() == null ? "" : req.getWatermarkText().trim();
        if (!watermark.contains(order.getOrderNo())) {
            throw new BizException(ErrorCode.PHOTO_WATERMARK_MISSING,
                    "照片水印必须包含工单号 " + order.getOrderNo() + "，请在 App 内拍摄以自动生成水印");
        }
        if (!TIME_IN_WATERMARK.matcher(watermark).find()) {
            throw new BizException(ErrorCode.PHOTO_WATERMARK_MISSING,
                    "照片水印缺少拍摄时间，水印应形如「" + order.getOrderNo() + " 2026-11-25 10:30 114.32,30.54」");
        }

        OrderPhoto photo = new OrderPhoto();
        photo.setOrderId(orderId);
        photo.setTechnicianId(techId);
        photo.setPhotoType(type);
        photo.setUrl(req.getUrl());
        photo.setWatermarkText(watermark);
        photo.setShotAt(req.getShotAt() == null ? LocalDateTime.now() : req.getShotAt());
        photo.setShotLng(req.getShotLng());
        photo.setShotLat(req.getShotLat());
        photo.setCreatedAt(LocalDateTime.now());
        photoMapper.insert(photo);

        orderService.logEvent(order, techId, operatorName, "APP",
                "上传" + typeLabel(type) + "照片（水印：" + watermark + "）");
        return photo;
    }

    public List<OrderPhoto> listPhotos(Long orderId) {
        return photoMapper.selectList(new LambdaQueryWrapper<OrderPhoto>()
                .eq(OrderPhoto::getOrderId, orderId)
                .orderByAsc(OrderPhoto::getCreatedAt));
    }

    @Transactional
    public void deletePhoto(Long photoId, Long techId, String operatorName) {
        OrderPhoto photo = photoMapper.selectById(photoId);
        if (photo == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "照片不存在");
        }
        if (!photo.getTechnicianId().equals(techId)) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "只能删除自己上传的照片");
        }
        WorkOrder order = requireOwnInService(photo.getOrderId(), techId);
        photoMapper.deleteById(photoId);
        orderService.logEvent(order, techId, operatorName, "APP", "删除" + typeLabel(photo.getPhotoType()) + "照片");
    }

    // ---------------------------------------------------------------- 签名

    @Transactional
    public OrderSignature saveSignature(Long orderId, Long techId, SignatureRequest req,
                                        String ip, String userAgent, String operatorName) {
        WorkOrder order = requireOwnInService(orderId, techId);

        OrderSignature exists = signatureMapper.findByOrder(orderId);
        OrderSignature sign = exists == null ? new OrderSignature() : exists;
        sign.setOrderId(orderId);
        sign.setCustomerName(req.getCustomerName().trim());
        sign.setImageUrl(req.getImageUrl());
        sign.setSignIp(ip);
        sign.setDeviceId(req.getDeviceId());
        sign.setUserAgent(userAgent);
        sign.setSignedAt(LocalDateTime.now());
        if (exists == null) {
            sign.setCreatedAt(LocalDateTime.now());
            signatureMapper.insert(sign);
        } else {
            signatureMapper.updateById(sign);
        }

        orderService.logEvent(order, techId, operatorName, "APP",
                (exists == null ? "客户签署确认：" : "客户重新签署：") + sign.getCustomerName());
        return sign;
    }

    public OrderSignature getSignature(Long orderId) {
        return signatureMapper.findByOrder(orderId);
    }

    // ---------------------------------------------------------------- 收费

    /**
     * 登记收费。扫码走收款网关，现金由师傅确认已收，两种情况都落 PAID 才算完成收款。
     */
    @Transactional
    public OrderCharge registerCharge(Long orderId, Long techId, ChargeRequest req, String operatorName) {
        WorkOrder order = requireOwnInService(orderId, techId);

        BigDecimal doorFee = req.getDoorFee();
        BigDecimal materialFee = req.getMaterialFee();
        if (doorFee.signum() < 0 || materialFee.signum() < 0) {
            throw new BizException(ErrorCode.PARAM_INVALID, "费用不能为负数");
        }
        String method = req.getPayMethod().toUpperCase();
        if (!List.of("SCAN", "CASH").contains(method)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "收款方式只能为 SCAN 扫码 / CASH 现金");
        }
        if ("CASH".equals(method) && !OrderService.hasText(req.getCashReceiver())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "现金收款请填写收款人");
        }

        BigDecimal total = doorFee.add(materialFee);
        LocalDateTime now = LocalDateTime.now();

        OrderCharge exists = chargeMapper.findByOrder(orderId);
        if (exists != null && "PAID".equals(exists.getPayStatus())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该工单已收款，如需修改请联系客服处理");
        }

        OrderCharge charge = exists == null ? new OrderCharge() : exists;
        charge.setOrderId(orderId);
        charge.setTechnicianId(techId);
        charge.setDoorFee(doorFee);
        charge.setMaterialFee(materialFee);
        charge.setTotalFee(total);
        charge.setPayMethod(method);
        charge.setCashReceiver("CASH".equals(method) ? req.getCashReceiver().trim() : null);
        charge.setRemark(req.getRemark());

        if ("SCAN".equals(method)) {
            PaymentGateway.PayResult result = paymentGateway.createPayment(order, total);
            charge.setPayChannel(result.payChannel());
            charge.setPayNo(result.payNo());
            charge.setPayStatus(result.paid() ? "PAID" : "UNPAID");
            charge.setPaidAt(result.paid() ? now : null);
            if (!result.paid()) {
                log.warn("收款未完成 order={} msg={}", order.getOrderNo(), result.message());
            }
        } else {
            charge.setPayChannel("CASH");
            charge.setPayStatus("PAID");
            charge.setPaidAt(now);
            charge.setPayNo(null);
        }

        charge.setUpdatedAt(now);
        if (exists == null) {
            charge.setCreatedAt(now);
            chargeMapper.insert(charge);
        } else {
            chargeMapper.updateById(charge);
        }

        // 同步工单金额，列表与结算都看 work_order
        orderMapper.update(null, new LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, orderId)
                .set(WorkOrder::getDoorFee, doorFee)
                .set(WorkOrder::getMaterialFee, materialFee)
                .set(WorkOrder::getTotalFee, total));

        orderService.logEvent(order, techId, operatorName, "APP",
                String.format("收费登记：上门费 %.2f + 材料费 %.2f = %.2f 元，%s%s",
                        doorFee, materialFee, total,
                        "SCAN".equals(method) ? "扫码收款" : "现金收款（" + charge.getCashReceiver() + "）",
                        "PAID".equals(charge.getPayStatus()) ? "，已收款" : "，待支付"));
        return charge;
    }

    public OrderCharge getCharge(Long orderId) {
        return chargeMapper.findByOrder(orderId);
    }

    // ---------------------------------------------------------------- 证据总览与完工守卫

    public EvidenceVO evidence(Long orderId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        EvidenceVO vo = new EvidenceVO();
        vo.setOrderId(orderId);
        vo.setOrderNo(order.getOrderNo());

        for (OrderPhoto photo : listPhotos(orderId)) {
            switch (photo.getPhotoType()) {
                case "BEFORE" -> vo.getBeforePhotos().add(photo);
                case "AFTER" -> vo.getAfterPhotos().add(photo);
                default -> vo.getSitePhotos().add(photo);
            }
        }
        vo.setSignature(getSignature(orderId));
        vo.setCharge(getCharge(orderId));

        CheckinVO checkin = null;
        if (order.getTechnicianId() != null) {
            checkin = checkinService.myCheckin(orderId, order.getTechnicianId());
        }
        vo.setCheckin(checkin);

        List<String> missing = collectMissing(orderId);
        vo.setMissing(missing);
        vo.setCompletable(missing.isEmpty());
        return vo;
    }

    /**
     * 完工守卫：打卡有效 + 必需照片齐全 + 客户签名 + 已收款，四者缺一不可。
     */
    public void assertCompletable(WorkOrder order, Long techId) {
        checkinService.assertCheckinValid(order.getId(), techId);
        List<String> missing = collectMissing(order.getId());
        if (!missing.isEmpty()) {
            throw new BizException(ErrorCode.COMPLETE_EVIDENCE_MISSING,
                    "还差：" + String.join("；", missing));
        }
    }

    private List<String> collectMissing(Long orderId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        List<String> missing = new ArrayList<>();

        List<OrderPhoto> photos = listPhotos(orderId);
        Set<String> requiredTypes = new java.util.LinkedHashSet<>(
                Arrays.asList(configService.getString("photo.required_types", "BEFORE,AFTER").split(",")));
        for (String required : requiredTypes) {
            String type = required.trim().toUpperCase();
            if (type.isEmpty()) {
                continue;
            }
            long count = photos.stream()
                    .filter(p -> type.equals(p.getPhotoType()))
                    .filter(p -> p.getWatermarkText() != null && p.getWatermarkText().contains(order.getOrderNo()))
                    .count();
            if (count == 0) {
                missing.add("缺少" + typeLabel(type) + "照片（需带工单号与时间水印）");
            }
        }

        if (signatureMapper.findByOrder(orderId) == null) {
            missing.add("缺少客户手写签名");
        }

        OrderCharge charge = chargeMapper.findByOrder(orderId);
        if (charge == null) {
            missing.add("未登记收费");
        } else if (!"PAID".equals(charge.getPayStatus())) {
            missing.add("收费尚未完成支付");
        }
        return missing;
    }

    /** 标记证据齐全，供列表筛选与验收统计 */
    public void markEvidenceOk(Long orderId, boolean ok) {
        orderMapper.update(null, new LambdaUpdateWrapper<WorkOrder>()
                .eq(WorkOrder::getId, orderId)
                .set(WorkOrder::getEvidenceOk, ok ? 1 : 0));
    }

    // ---------------------------------------------------------------- 内部

    private WorkOrder requireOwnInService(Long orderId, Long techId) {
        WorkOrder order = orderService.getOrThrow(orderId);
        if (!techId.equals(order.getTechnicianId())) {
            throw new BizException(ErrorCode.ORDER_NOT_BELONG_TO_TECH, "该工单不属于当前师傅");
        }
        if (!OrderStatus.IN_SERVICE.name().equals(order.getStatus())) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前为「" + OrderStatus.of(order.getStatus()).getLabel() + "」，只有服务中才能提交照片、签名与收费");
        }
        return order;
    }

    private String typeLabel(String type) {
        return switch (type) {
            case "BEFORE" -> "安装前";
            case "AFTER" -> "安装后";
            case "SITE" -> "现场";
            default -> type;
        };
    }
}
