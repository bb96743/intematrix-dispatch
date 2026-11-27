package tech.intematrix.dispatch.settlement.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.baomidou.mybatisplus.annotation.Version;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 月度结算单：一个月一名师傅一张，靠 uk(settle_month, technician_id) 兜底。
 */
@Data
@TableName("settlement")
public class Settlement {

    /** DRAFT 可重算，CONFIRMED 金额锁死 */
    public static final String DRAFT = "DRAFT";
    public static final String CONFIRMED = "CONFIRMED";

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    /** yyyy-MM */
    private String settleMonth;
    private Long technicianId;
    private Integer orderCount;
    /** 工单总额（计费基数之和） */
    private BigDecimal totalAmount;
    /** 应发提成 */
    private BigDecimal commissionAmount;
    private Integer disputeCount;
    private String status;

    @Version
    private Integer version;

    private Long generatedBy;
    private LocalDateTime generatedAt;
    private LocalDateTime updatedAt;
}
