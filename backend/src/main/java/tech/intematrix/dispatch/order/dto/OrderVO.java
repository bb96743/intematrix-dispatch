package tech.intematrix.dispatch.order.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Set;

/**
 * 工单视图（列表与详情共用）
 */
@Data
public class OrderVO {

    private Long id;
    private String orderNo;
    private String customerName;
    private String customerPhone;
    private String city;
    private String district;
    private String address;
    private BigDecimal lng;
    private BigDecimal lat;
    private String productType;
    private String serviceType;
    private LocalDateTime requireTime;
    private String remark;

    private String status;
    private String statusLabel;
    /** 当前状态允许的下一步，前端据此置灰按钮 */
    private Set<String> allowedNext;

    private Long technicianId;
    private String technicianName;
    private String technicianPhone;
    private Integer dispatchCount;

    private BigDecimal doorFee;
    private BigDecimal materialFee;
    private BigDecimal totalFee;

    private Integer checkinAbnormal;
    private Integer evidenceOk;

    private LocalDateTime createdAt;
    private LocalDateTime dispatchedAt;
    private LocalDateTime acceptedAt;
    private LocalDateTime departedAt;
    private LocalDateTime arrivedAt;
    private LocalDateTime finishedAt;
    private LocalDateTime revisitedAt;

    /** 证据摘要，详情页返回 */
    private Evidence evidence;

    @Data
    public static class Evidence {
        private List<String> beforePhotos;
        private List<String> afterPhotos;
        private boolean signature;
        private boolean charge;
        private Integer checkinStatus;
    }
}
