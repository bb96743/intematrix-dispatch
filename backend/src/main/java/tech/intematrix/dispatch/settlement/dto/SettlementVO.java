package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 结算单视图。试算结果也复用它，此时 id 为空、existsStatus 为库里已有单的状态。
 */
@Data
public class SettlementVO {

    private Long id;
    private String settleMonth;
    private Long technicianId;
    private String techNo;
    private String technicianName;

    private Integer orderCount;
    private BigDecimal totalAmount;
    private BigDecimal commissionAmount;
    private Integer disputeCount;
    private String status;

    private LocalDateTime generatedAt;
    private LocalDateTime updatedAt;

    /** 试算专用：库里已有同月单时的状态，null 表示还没生成 */
    private String existsStatus;
    /** 试算专用：是否已有同月单（任意状态） */
    private Boolean exists;
}
