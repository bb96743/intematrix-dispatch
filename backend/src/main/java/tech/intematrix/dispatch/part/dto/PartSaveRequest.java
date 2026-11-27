package tech.intematrix.dispatch.part.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;

@Data
public class PartSaveRequest {

    /** 有值即编辑，无值即新增 */
    private Long id;

    @NotBlank(message = "请填写配件编码")
    private String partCode;

    @NotBlank(message = "请填写配件名称")
    private String partName;

    @NotBlank(message = "请选择配件分类")
    private String category;

    private String unit = "个";

    @NotNull(message = "请填写单价")
    @DecimalMin(value = "0.00", message = "单价不能为负")
    private BigDecimal price;

    /** 新增时的期初库存；编辑时忽略（库存只能通过单据变动） */
    @Min(value = 0, message = "库存不能为负")
    private Integer stock = 0;

    @Min(value = 0, message = "安全库存不能为负")
    private Integer safetyStock = 0;
}
