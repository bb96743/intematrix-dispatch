package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.util.List;

/** 近 N 天工单量趋势，缺失日期已在服务端补零。 */
@Data
public class TrendVO {

    private List<TrendPointVO> points;

    /** 区间内新建合计 */
    private int createdTotal;

    /** 区间内完成合计 */
    private int finishedTotal;

    /** 区间天数，前端用作副标题 */
    private int days;
}
