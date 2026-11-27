package tech.intematrix.dispatch.system.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

@Data
@JsonInclude(JsonInclude.Include.NON_NULL)
public class AdminUserVO {

    private Long id;
    private String username;
    private String realName;
    private String phone;
    private String userType;
    /** 1 启用 0 停用 */
    private Integer status;
    private LocalDateTime lastLoginAt;
    private LocalDateTime createdAt;
    private List<AdminUserRoleRow> roles;
}
