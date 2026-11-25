package tech.intematrix.dispatch.part.dto;

import lombok.Data;

@Data
public class PartDocQuery {

    private long pageNo = 1;
    private long pageSize = 10;
    /** PICK / WRITE_OFF / RETURN，逗号分隔支持多选 */
    private String docType;
    /** PENDING / APPROVED / REJECTED */
    private String status;
    private Long technicianId;
    private Long orderId;
    /** 单号 / 师傅 / 工单号 模糊 */
    private String keyword;
    /** yyyy-MM-dd */
    private String startDate;
    private String endDate;
}
