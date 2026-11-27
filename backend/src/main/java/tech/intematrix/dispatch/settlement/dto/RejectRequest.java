package tech.intematrix.dispatch.settlement.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 驳回申诉：维持原提成，但理由必须写清，师傅端会看到。
 */
@Data
public class RejectRequest {

    @NotBlank(message = "请填写驳回理由")
    @Size(max = 255, message = "驳回理由不能超过 255 字")
    private String reason;
}
