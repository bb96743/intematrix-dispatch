package tech.intematrix.dispatch.order.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 打卡结果。绑定 orderNo 等联表字段，兼顾师傅端回显与后台审核列表。
 */
@Data
public class CheckinVO {

    private Long id;
    private Long orderId;
    private Long technicianId;

    private LocalDateTime checkinAt;
    private BigDecimal lng;
    private BigDecimal lat;
    private BigDecimal accuracyM;
    private String addressText;
    /** 服务端计算的偏差米数 */
    private BigDecimal deviationM;

    /** NORMAL / ABNORMAL */
    private String status;
    private String statusLabel;
    private String abnormalReason;
    private String photoUrl;
    private String deviceId;
    private Integer mockLocation;

    /** NONE / PENDING / PASS / REJECT */
    private String auditStatus;
    private String auditStatusLabel;
    private LocalDateTime auditAt;
    private String auditRemark;
    private String auditByName;

    private LocalDateTime createdAt;

    // ---- 联表字段 ----
    private String orderNo;
    private String customerName;
    private String customerPhone;
    private String address;
    private String city;
    private String district;
    private String orderStatus;
    private String technicianName;
    private String techNo;

    /** 是否仍然拦住"开始服务"：异常且未通过审核 */
    private boolean blocking;
    /** 给师傅端直接展示的一句话结论 */
    private String tip;
}
