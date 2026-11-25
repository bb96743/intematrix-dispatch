package tech.intematrix.dispatch.part.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import lombok.Data;

import java.util.List;

@Data
public class PartDocCreateRequest {

    /** PICK 领用 / WRITE_OFF 核销 / RETURN 退库 */
    @NotBlank(message = "请选择单据类型")
    private String docType;

    /** 师傅 id。后台建单必填；师傅端由登录态覆盖，不接受前端传值 */
    private Long technicianId;

    /** 核销必填，其余类型忽略 */
    private Long orderId;

    private String remark;

    @Valid
    @NotEmpty(message = "请至少添加一条配件明细")
    private List<PartDocItemRequest> items;
}
