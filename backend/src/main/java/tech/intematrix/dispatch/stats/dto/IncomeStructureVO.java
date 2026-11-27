package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

/** 收入结构：费用构成 + 城市分布，取自已完成工单的冗余金额字段。 */
@Data
public class IncomeStructureVO {

    private BigDecimal doorFee;

    private BigDecimal materialFee;

    private BigDecimal totalAmount;

    /** 已完成单量 */
    private int orderCount;

    /** 单均金额 */
    private BigDecimal avgAmount;

    private List<CityIncomeVO> cities;
}
