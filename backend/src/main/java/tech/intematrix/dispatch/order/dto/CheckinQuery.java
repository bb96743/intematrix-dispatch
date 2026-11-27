package tech.intematrix.dispatch.order.dto;

import lombok.Data;

/**
 * 后台打卡记录查询条件
 */
@Data
public class CheckinQuery {

    private String status;
    private String auditStatus;
    private Long technicianId;
    private String city;
    private String keyword;
    private String startDate;
    private String endDate;

    private long pageNo = 1;
    private long pageSize = 10;
}
