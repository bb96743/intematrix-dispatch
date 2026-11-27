package tech.intematrix.dispatch.service.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class ComplaintVO {
    private Long id;
    private String complaintNo;
    private Long revisitId;
    private Long orderId;
    private String orderNo;
    private String orderStatus;
    private Long technicianId;
    private String techNo;
    private String technicianName;
    private String customerName;
    private String customerPhone;
    private String address;
    private String type;
    private String content;
    private String status;
    private String handleResult;
    private Long handlerId;
    private String handlerName;
    private LocalDateTime handledAt;
    private String source;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
