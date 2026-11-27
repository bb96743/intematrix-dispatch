package tech.intematrix.dispatch.settlement.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.math.BigDecimal;

/**
 * 调整单条提成。必须写原因——事后这行就是唯一的解释。
 */
@Data
public class AdjustRequest {

    @NotNull(message = "请填写调整后的金额")
    @DecimalMin(value = "0.00", message = "提成不能为负数")
    @Digits(integer = 10, fraction = 2, message = "金额最多两位小数")
    private BigDecimal amount;

    @NotBlank(message = "请填写调整原因")
    @Size(max = 255, message = "调整原因不能超过 255 字")
    private String remark;
}
