package tech.intematrix.dispatch.settlement.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;

@Data
public class RuleSaveRequest {

    @NotBlank(message = "请填写规则名称")
    @Size(max = 64, message = "规则名称不能超过 64 字")
    private String ruleName;

    @NotBlank(message = "请选择适用范围")
    @Pattern(regexp = "ALL|CITY|TECH", message = "适用范围只能为 ALL / CITY / TECH")
    private String scope;

    /** CITY 填城市名，TECH 填师傅 id */
    @Size(max = 64, message = "范围取值不能超过 64 字")
    private String scopeValue;

    @NotBlank(message = "请选择计算方式")
    @Pattern(regexp = "PER_ORDER|PER_ITEM", message = "计算方式只能为 PER_ORDER / PER_ITEM")
    private String calcMode;

    /** PER_ITEM 时的服务项目 */
    @Size(max = 32, message = "服务项目不能超过 32 字")
    private String projectType;

    @NotBlank(message = "请选择金额方式")
    @Pattern(regexp = "RATE|FIXED", message = "金额方式只能为 RATE / FIXED")
    private String amountMode;

    @DecimalMin(value = "0.0000", message = "比例不能为负数")
    @Digits(integer = 2, fraction = 4, message = "比例最多四位小数，如 0.2000")
    private BigDecimal rate;

    @DecimalMin(value = "0.00", message = "固定金额不能为负数")
    @Digits(integer = 10, fraction = 2, message = "金额最多两位小数")
    private BigDecimal fixedAmount;

    @NotNull(message = "请选择生效日期")
    private LocalDate effectiveFrom;

    private LocalDate effectiveTo;
    private Integer priority;
    private Integer enabled;
}
