package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

/**
 * 客户电子签名上报（透明 PNG，客户端 Canvas 手写导出）
 */
@Data
public class SignatureRequest {

    @NotBlank(message = "请填写客户签署姓名")
    private String customerName;

    @NotBlank(message = "缺少签名图片")
    private String imageUrl;

    private String deviceId;
}
