package tech.intematrix.dispatch.service.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

@Data
@TableName("revisit")
public class Revisit {
    public static final String PENDING = "PENDING";
    public static final String DONE = "DONE";

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;
    private Long orderId;
    private Long technicianId;
    private LocalDate planDate;
    private String status;
    private Integer score;
    private String content;
    private Long handlerId;
    private LocalDateTime handledAt;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
