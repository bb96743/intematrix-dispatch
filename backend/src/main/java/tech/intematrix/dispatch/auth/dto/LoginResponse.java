package tech.intematrix.dispatch.auth.dto;

import lombok.Data;

import java.util.List;

@Data
public class LoginResponse {

    private String token;
    private String tokenType = "Bearer";
    private long expiresIn;
    private Long userId;
    private String username;
    private String realName;
    private String userType;
    private List<String> roles;
    private List<String> permissions;
    private List<MenuNode> menus;
    /** 师傅端登录时有值 */
    private TechnicianProfile technician;

    @Data
    public static class TechnicianProfile {
        private Long id;
        private String techNo;
        private String city;
        private String district;
        private String score;
        private Integer currentOrders;
        private Integer onDuty;
    }
}
