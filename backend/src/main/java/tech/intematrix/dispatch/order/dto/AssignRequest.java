package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;

@Data
public class AssignRequest {

    @NotNull(message = "请选择师傅")
    private Long technicianId;

    /** 改派时必填 */
    private String reason;

    /** 自动推荐时的推荐分，仅用于记录 */
    private BigDecimal score;

    @NotBlank(message = "缺少派工方式")
    private String assignType = "MANUAL";
}
