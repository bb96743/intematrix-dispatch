package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.time.LocalDate;

/** 趋势图上的一个点：某天新建了多少、完成了多少。 */
@Data
public class TrendPointVO {

    private LocalDate date;

    private int created;

    private int finished;
}
