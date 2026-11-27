package tech.intematrix.dispatch.service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class ComplaintCreateRequest {
    @NotBlank(message = "请填写关联工单号")
    @Size(max = 32, message = "工单号不能超过 32 字")
    private String orderNo;

    @NotBlank(message = "请选择投诉类型")
    @Size(max = 32, message = "投诉类型不能超过 32 字")
    private String type;

    @NotBlank(message = "请填写投诉内容")
    @Size(max = 500, message = "投诉内容不能超过 500 字")
    private String content;
}
