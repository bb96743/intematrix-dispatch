package tech.intematrix.dispatch.security;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

/**
 * 登录态主体（后台账号 / 师傅账号共用）
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class LoginUser {

    public static final String AUD_ADMIN = "admin";
    public static final String AUD_APP = "app";

    private Long userId;
    private String username;
    private String realName;
    /** ADMIN / TECH */
    private String userType;
    private List<String> roles;
    private List<String> permissions;
    /** 师傅端登录时关联的师傅档案 id */
    private Long technicianId;

    public boolean isAdminSide() {
        return "ADMIN".equals(userType);
    }
}
