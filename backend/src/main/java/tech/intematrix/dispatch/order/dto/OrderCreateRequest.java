package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class OrderCreateRequest {

    @NotBlank(message = "请填写客户姓名")
    private String customerName;

    @NotBlank(message = "请填写客户电话")
    private String customerPhone;

    @NotBlank(message = "请选择城市")
    private String city;

    @NotBlank(message = "请选择区域")
    private String district;

    @NotBlank(message = "请填写详细地址")
    private String address;

    @NotNull(message = "缺少地址坐标，无法做打卡校验")
    private BigDecimal lng;

    @NotNull(message = "缺少地址坐标，无法做打卡校验")
    private BigDecimal lat;

    @NotBlank(message = "请选择产品类型")
    private String productType;

    @NotBlank(message = "请选择服务类型")
    private String serviceType;

    private LocalDateTime requireTime;
    private String remark;

    /** 上门费，默认 50 */
    private BigDecimal doorFee;
}
