package tech.intematrix.dispatch.part.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 配件首页统计卡。
 */
@Data
public class PartStatsVO {

    /** 各类型单据总数（全部时间） */
    private long pickCount;
    private long writeOffCount;
    private long returnCount;
    /** 待审核单据数 */
    private long pendingCount;
    /** 本月三单金额合计 */
    private BigDecimal monthAmount;
    /** 低于安全库存的配件数 */
    private int lowStockCount;
    /** 库存总金额 */
    private BigDecimal stockValue;
}
