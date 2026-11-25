package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 收费登记。一单一条，完工前必须已收款。
 */
@Data
@TableName("order_charge")
public class OrderCharge {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long orderId;
    private Long technicianId;

    private BigDecimal doorFee;
    private BigDecimal materialFee;
    private BigDecimal totalFee;

    /** SCAN 扫码 / CASH 现金 */
    private String payMethod;
    /** UNPAID / PAID */
    private String payStatus;
    private String payNo;
    /** MOCK / WECHAT / ALIPAY */
    private String payChannel;
    private String cashReceiver;
    private LocalDateTime paidAt;
    private String remark;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
