package tech.intematrix.dispatch.service.dto;

import lombok.Data;

@Data
public class RevisitQuery {
    private long pageNo = 1;
    private long pageSize = 10;
    private String status;
    private Long technicianId;
    /** 工单号 / 客户 / 电话 / 师傅 */
    private String keyword;
    /** OVERDUE 逾期 / TODAY 今日到期 */
    private String due;
    private String startDate;
    private String endDate;
}
