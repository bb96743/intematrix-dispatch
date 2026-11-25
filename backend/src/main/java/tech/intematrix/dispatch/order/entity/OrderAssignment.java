package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("order_assignment")
public class OrderAssignment {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long orderId;
    /** AUTO / MANUAL / REASSIGN */
    private String assignType;
    private Long fromTechId;
    private Long toTechId;
    private BigDecimal score;
    private String reason;
    private Long operatorId;
    private String operatorName;
    private LocalDateTime createdAt;
}
