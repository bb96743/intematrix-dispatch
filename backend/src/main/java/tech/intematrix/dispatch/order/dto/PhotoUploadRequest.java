package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 过程照片上报。图片本身先走 /api/files/upload，这里只登记业务属性。
 */
@Data
public class PhotoUploadRequest {

    /** BEFORE / AFTER / SITE */
    @NotBlank(message = "请选择照片类型")
    private String photoType;

    @NotBlank(message = "缺少图片地址")
    private String url;

    /** 水印文本，必须包含工单号，否则视为无效留证 */
    @NotBlank(message = "照片缺少水印信息")
    private String watermarkText;

    private LocalDateTime shotAt;
    private BigDecimal shotLng;
    private BigDecimal shotLat;
}
