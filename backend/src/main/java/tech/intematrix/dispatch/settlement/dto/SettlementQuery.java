package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

@Data
public class SettlementQuery {

    private long pageNo = 1;
    private long pageSize = 10;
    /** yyyy-MM，为空查全部 */
    private String month;
    private Long technicianId;
    /** DRAFT / CONFIRMED */
    private String status;
}
