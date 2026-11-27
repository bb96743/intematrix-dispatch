package tech.intematrix.dispatch.system.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class RoleSaveRequest {

    /** 创建时必填，仅允许大写字母/数字/下划线；创建后不可改 */
    @Pattern(regexp = "^[A-Z][A-Z0-9_]{2,31}$", message = "角色编码需为大写字母开头，3~32 位大写字母、数字或下划线")
    private String roleCode;

    @NotBlank(message = "请填写角色名称")
    @Size(max = 64, message = "角色名称过长")
    private String roleName;

    @Size(max = 255, message = "备注过长")
    private String remark;
}
