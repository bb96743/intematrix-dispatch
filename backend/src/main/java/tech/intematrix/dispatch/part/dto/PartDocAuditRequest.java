package tech.intematrix.dispatch.part.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

@Data
public class PartDocAuditRequest {

    @NotNull(message = "请选择审核结论")
    private Boolean pass;

    /** 驳回必填，通过时可填核实情况 */
    private String remark;
}
