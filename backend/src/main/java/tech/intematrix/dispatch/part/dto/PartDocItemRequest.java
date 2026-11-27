package tech.intematrix.dispatch.part.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

@Data
public class PartDocItemRequest {

    @NotNull(message = "请选择配件")
    private Long partId;

    @NotNull(message = "请填写数量")
    @Min(value = 1, message = "数量至少为 1")
    private Integer qty;
}
