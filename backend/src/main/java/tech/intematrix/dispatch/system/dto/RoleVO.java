package tech.intematrix.dispatch.system.dto;

import lombok.Data;

@Data
public class RoleVO {

    private Long id;
    private String roleCode;
    private String roleName;
    private String remark;
    /** 绑定该角色的后台账号数 */
    private Integer userCount;
    /** 已分配的权限项数 */
    private Integer permCount;
}
