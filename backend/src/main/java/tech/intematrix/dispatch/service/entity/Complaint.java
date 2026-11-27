package tech.intematrix.dispatch.service.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("complaint")
public class Complaint {
    public static final String PENDING = "PENDING";
    public static final String PROCESSING = "PROCESSING";
    public static final String RESOLVED = "RESOLVED";
    public static final String CLOSED = "CLOSED";
    public static final String SOURCE_MANUAL = "MANUAL";
    public static final String SOURCE_REVISIT = "REVISIT";

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;
    private String complaintNo;
    private Long revisitId;
    private Long orderId;
    private Long technicianId;
    private String customerName;
    private String customerPhone;
    private String type;
    private String content;
    private String status;
    private String handleResult;
    private Long handlerId;
    private LocalDateTime handledAt;
    private String source;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
