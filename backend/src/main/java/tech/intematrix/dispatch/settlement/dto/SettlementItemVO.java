package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class SettlementItemVO {

    private Long id;
    private Long settlementId;
    /** 申诉列表用：所属结算月份 */
    private String settlementMonth;
    /** 所属结算单状态：CONFIRMED 后金额锁定，App 侧不再给申诉入口 */
    private String settlementStatus;

    private Long orderId;
    private String orderNo;
    private Long technicianId;
    private String techNo;
    private String technicianName;

    /** 工单项目：product_type + service_type */
    private String projectType;
    private LocalDateTime finishedAt;

    private Long ruleId;
    private String ruleName;

    private BigDecimal baseAmount;
    private BigDecimal rate;
    private BigDecimal commissionAmount;

    private Integer disputeFlag;
    private String disputeReason;
    private String disputeStatus;

    private BigDecimal originalAmount;
    private BigDecimal adjustedAmount;
    private String adjustRemark;
    private LocalDateTime adjustAt;

    private LocalDateTime createdAt;
}
