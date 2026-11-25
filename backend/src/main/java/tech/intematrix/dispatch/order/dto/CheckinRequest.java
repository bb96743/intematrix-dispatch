package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;

/**
 * 师傅端打卡上报。坐标、精度、模拟定位标记全部来自设备，服务端只做校验与计算。
 */
@Data
public class CheckinRequest {

    @NotNull(message = "缺少定位经度")
    @DecimalMin(value = "-180", message = "经度不合法")
    @DecimalMax(value = "180", message = "经度不合法")
    private BigDecimal lng;

    @NotNull(message = "缺少定位纬度")
    @DecimalMin(value = "-90", message = "纬度不合法")
    @DecimalMax(value = "90", message = "纬度不合法")
    private BigDecimal lat;

    /** 设备上报的定位精度（米），越大越不准 */
    private BigDecimal accuracyM;

    /** 逆地理编码得到的文字地址，仅作展示与人工核验参考 */
    private String addressText;

    /** 现场照片（可先打卡后补，不强制） */
    private String photoUrl;

    private String deviceId;

    /** 设备是否处于模拟定位环境（Android isFromMockProvider） */
    private Boolean mockLocation;
}
