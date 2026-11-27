package tech.intematrix.dispatch.system.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.util.List;

@Data
public class RolePermissionSaveRequest {

    @NotNull(message = "权限列表不能为空")
    private List<Long> permissionIds;
}
