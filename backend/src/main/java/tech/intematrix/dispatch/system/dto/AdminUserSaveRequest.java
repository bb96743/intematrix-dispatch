package tech.intematrix.dispatch.system.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

@Data
public class AdminUserSaveRequest {

    /** 登录名；创建时必填，修改时忽略（登录名不可改） */
    @Pattern(regexp = "^[A-Za-z0-9_]{3,32}$", message = "登录名需为 3~32 位字母、数字或下划线")
    private String username;

    @NotBlank(message = "请填写姓名")
    @Size(max = 64, message = "姓名过长")
    private String realName;

    @Pattern(regexp = "^$|^1[3-9]\\d{9}$", message = "手机号格式不正确")
    private String phone;

    /** 创建时可选，留空用默认口令 */
    @Pattern(regexp = "^$|^(?=.*[A-Za-z])(?=.*\\d)(?=.{8,32}$).*$", message = "密码需 8-32 位且同时包含字母和数字")
    private String password;

    /** 1 启用 0 停用；创建默认启用 */
    private Integer status;

    @NotEmpty(message = "请至少选择一个角色")
    private List<Long> roleIds;
}
