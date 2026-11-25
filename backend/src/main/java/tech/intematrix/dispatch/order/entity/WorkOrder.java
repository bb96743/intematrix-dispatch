package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("work_order")
public class WorkOrder {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private String orderNo;
    private String customerName;
    private String customerPhone;
    private String city;
    private String district;
    private String address;
    private BigDecimal lng;
    private BigDecimal lat;
    private String productType;
    private String serviceType;
    private LocalDateTime requireTime;
    private String remark;

    /** 见 OrderStatus */
    private String status;
    private Long technicianId;
    private Integer dispatchCount;

    private BigDecimal doorFee;
    private BigDecimal materialFee;
    private BigDecimal totalFee;

    private Integer checkinAbnormal;
    private Integer evidenceOk;

    private LocalDateTime dispatchedAt;
    private LocalDateTime acceptedAt;
    private LocalDateTime departedAt;
    private LocalDateTime arrivedAt;
    private LocalDateTime finishedAt;
    private LocalDateTime revisitedAt;

    private String cancelReason;
    private Long createdBy;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    @JsonIgnore
    private Integer deleted;
}
