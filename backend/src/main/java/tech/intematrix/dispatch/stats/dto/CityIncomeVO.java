package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.math.BigDecimal;

/** 城市维度的收入分布。 */
@Data
public class CityIncomeVO {

    private String city;

    private int orderCount;

    private BigDecimal amount;
}
