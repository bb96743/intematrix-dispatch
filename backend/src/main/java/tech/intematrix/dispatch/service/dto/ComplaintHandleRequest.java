package tech.intematrix.dispatch.service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class ComplaintHandleRequest {
    /** 仅允许下一步：PROCESSING / RESOLVED / CLOSED */
    @NotBlank(message = "缺少目标状态")
    private String targetStatus;

    @Size(max = 500, message = "处理说明不能超过 500 字")
    private String note;
}
