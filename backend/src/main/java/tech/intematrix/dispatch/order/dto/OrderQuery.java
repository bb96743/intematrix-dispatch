package tech.intematrix.dispatch.order.dto;

import lombok.Data;

@Data
public class OrderQuery {

    private long pageNo = 1;
    private long pageSize = 10;
    private String city;
    private String district;
    /** 支持多状态，逗号分隔 */
    private String status;
    private String productType;
    private String serviceType;
    /** 工单号 / 客户名 / 电话 / 地址 模糊匹配 */
    private String keyword;
    private Long technicianId;
    /** yyyy-MM-dd */
    private String startDate;
    private String endDate;
}
