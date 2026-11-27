package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.math.BigDecimal;

/** 师傅排行的一行。准时率无样本时为 null，前端显示「--」。 */
@Data
public class TechRankVO {

    /** 名次，从 1 开始；用 int 保证前端排序不被字符串化影响 */
    private int rank;

    private Long technicianId;

    private String techNo;

    private String name;

    private String city;

    /** 区间内完成单量 */
    private int finishedCount;

    /** 准时率百分比 0~100，两位小数 */
    private BigDecimal onTimeRate;

    /** 准时单量 */
    private int onTimeCount;

    /** 有期望时间且已到达的样本量，用于说明准时率是否可信 */
    private int onTimeBase;

    /** 客户评分均值（档案值） */
    private BigDecimal score;

    /** 工单营收合计（上门费 + 材料费） */
    private BigDecimal income;
}
