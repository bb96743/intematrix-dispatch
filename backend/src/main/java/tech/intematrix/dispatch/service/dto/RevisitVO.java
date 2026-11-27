package tech.intematrix.dispatch.service.dto;

import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

@Data
public class RevisitVO {
    private Long id;
    private Long orderId;
    private String orderNo;
    private Long technicianId;
    private String techNo;
    private String technicianName;
    private String customerName;
    private String customerPhone;
    private String city;
    private String district;
    private String address;
    private String productType;
    private String serviceType;
    private String orderStatus;
    private LocalDateTime finishedAt;
    private LocalDate planDate;
    private String status;
    private Integer score;
    private String content;
    private Long handlerId;
    private String handlerName;
    private LocalDateTime handledAt;
    private LocalDateTime createdAt;
    /** OVERDUE / TODAY / FUTURE / DONE */
    private String dueState;
    private String dueLabel;
    private Long complaintId;
}
