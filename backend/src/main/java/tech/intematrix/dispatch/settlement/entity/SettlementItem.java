package tech.intematrix.dispatch.settlement.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 结算明细：一单一条，记录命中的规则、计费基数与最终金额。
 * 申诉调整后 original/adjusted 都要留，事后能说清"这 5 块钱是怎么多的"。
 */
@Data
@TableName("settlement_item")
public class SettlementItem {

    public static final String DISPUTE_NONE = "NONE";
    public static final String DISPUTE_PENDING = "PENDING";
    public static final String DISPUTE_ADJUSTED = "ADJUSTED";
    public static final String DISPUTE_REJECTED = "REJECTED";

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long settlementId;
    private Long orderId;
    private String orderNo;
    private Long technicianId;

    /** 命中的提成规则，可能为空（无任何规则时按 0 计） */
    private Long ruleId;
    /** 计费基数 */
    private BigDecimal baseAmount;
    private BigDecimal rate;
    private BigDecimal commissionAmount;

    private Integer disputeFlag;
    private String disputeReason;
    private String disputeStatus;

    /** 调整前的金额，首次调整时写入 */
    private BigDecimal originalAmount;
    private BigDecimal adjustedAmount;
    private Long adjustBy;
    private LocalDateTime adjustAt;
    private String adjustRemark;

    private LocalDateTime createdAt;
}
