package tech.intematrix.dispatch.service.dto;

import lombok.Data;

@Data
public class RevisitSummaryVO {
    private int pending;
    private int overdue;
    private int today;
    private int doneToday;
}
