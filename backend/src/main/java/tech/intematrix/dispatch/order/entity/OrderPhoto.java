package tech.intematrix.dispatch.order.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 过程照片。水印内容由客户端合成到图片上，同时以文本形式落库，服务端做一致性校验。
 */
@Data
@TableName("order_photo")
public class OrderPhoto {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long orderId;
    private Long technicianId;
    /** BEFORE 安装前 / AFTER 安装后 / SITE 现场 */
    private String photoType;
    private String url;
    /** 水印文本：工单号 + 时间 + 坐标 */
    private String watermarkText;
    private LocalDateTime shotAt;
    private BigDecimal shotLng;
    private BigDecimal shotLat;
    private LocalDateTime createdAt;
}
