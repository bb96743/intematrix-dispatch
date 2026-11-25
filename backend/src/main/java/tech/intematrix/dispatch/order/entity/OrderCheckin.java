package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 到场打卡。一个师傅对一张工单只保留一条有效记录（唯一键 order_id + technician_id）。
 */
@Data
@TableName("order_checkin")
public class OrderCheckin {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long orderId;
    private Long technicianId;
    private LocalDateTime checkinAt;

    private BigDecimal lng;
    private BigDecimal lat;
    /** 客户端上报的定位精度（米） */
    private BigDecimal accuracyM;
    private String addressText;
    /** 服务端计算的偏差（米） */
    private BigDecimal deviationM;

    /** NORMAL / ABNORMAL */
    private String status;
    private String abnormalReason;
    private String photoUrl;
    private String deviceId;
    /** 1 表示客户端声明处于模拟定位环境 */
    private Integer mockLocation;

    /** NONE 无需审核 / PENDING 待审核 / PASS 通过 / REJECT 驳回 */
    private String auditStatus;
    private Long auditBy;
    private LocalDateTime auditAt;
    private String auditRemark;

    private LocalDateTime createdAt;
}
