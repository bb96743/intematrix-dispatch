package tech.intematrix.dispatch.settlement.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class DisputeRequest {

    @NotBlank(message = "请填写申诉理由")
    @Size(max = 255, message = "申诉理由不能超过 255 字")
    private String reason;
}
