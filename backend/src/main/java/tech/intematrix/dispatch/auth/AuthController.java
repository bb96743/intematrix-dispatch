package tech.intematrix.dispatch.auth;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.auth.dto.LoginRequest;
import tech.intematrix.dispatch.auth.dto.LoginResponse;
import tech.intematrix.dispatch.auth.dto.MenuNode;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.system.PermissionService;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final PermissionService permissionService;

    @PostMapping("/admin/login")
    public ApiResponse<LoginResponse> adminLogin(@Valid @RequestBody LoginRequest req) {
        return ApiResponse.ok(authService.login(req, true));
    }

    @PostMapping("/app/login")
    public ApiResponse<LoginResponse> appLogin(@Valid @RequestBody LoginRequest req) {
        return ApiResponse.ok(authService.login(req, false));
    }

    @PostMapping("/logout")
    public ApiResponse<Void> logout(HttpServletRequest request) {
        String header = request.getHeader("Authorization");
        String token = header != null && header.startsWith("Bearer ") ? header.substring(7).trim() : null;
        authService.logout(token, SecurityUtils.currentOrNull());
        return ApiResponse.ok();
    }

    @GetMapping("/me")
    public ApiResponse<Map<String, Object>> me() {
        LoginUser user = SecurityUtils.current();
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("userId", user.getUserId());
        data.put("username", user.getUsername());
        data.put("realName", user.getRealName());
        data.put("userType", user.getUserType());
        data.put("roles", user.getRoles());
        data.put("technicianId", user.getTechnicianId());
        if (user.isAdminSide()) {
            data.put("permissions", permissionService.permissionCodes(user.getUserId()));
        }
        return ApiResponse.ok(data);
    }

    @GetMapping("/menus")
    public ApiResponse<List<MenuNode>> menus() {
        return ApiResponse.ok(permissionService.menuTree(SecurityUtils.currentUserId()));
    }
}
