package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 客户电子签名（透明 PNG）。一单一份。
 */
@Data
@TableName("order_signature")
public class OrderSignature {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long orderId;
    private String customerName;
    private String imageUrl;
    private String signIp;
    private String deviceId;
    private String userAgent;
    private LocalDateTime signedAt;
    private LocalDateTime createdAt;
}
