package tech.intematrix.dispatch.service.dto;

import lombok.Data;

@Data
public class ComplaintQuery {
    private long pageNo = 1;
    private long pageSize = 10;
    private String status;
    private String type;
    private Long technicianId;
    /** 投诉号 / 工单号 / 客户 / 电话 / 师傅 */
    private String keyword;
    private String startDate;
    private String endDate;
}
