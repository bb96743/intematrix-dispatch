package tech.intematrix.dispatch.system.dto;

import lombok.Data;

@Data
public class AdminUserRoleRow {

    private Long userId;
    private Long roleId;
    private String roleCode;
    private String roleName;
}
