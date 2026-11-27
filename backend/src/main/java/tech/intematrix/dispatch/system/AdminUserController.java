package tech.intematrix.dispatch.system;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.system.dto.AdminUserQuery;
import tech.intematrix.dispatch.system.dto.AdminUserSaveRequest;
import tech.intematrix.dispatch.system.dto.AdminUserVO;
import tech.intematrix.dispatch.system.dto.PasswordResetRequest;

/**
 * 管理后台：账号管理（列表 / 新增 / 修改 / 启停 / 重置密码）。
 * 不提供删除，离职用停用，保留工单与结算上的操作人轨迹。
 */
@RestController
@RequestMapping("/api/admin/users")
@RequiredArgsConstructor
public class AdminUserController {

    private final SystemAdminService systemService;

    @GetMapping
    @PreAuthorize("hasAuthority('system:user')")
    public ApiResponse<PageResult<AdminUserVO>> page(AdminUserQuery query) {
        return ApiResponse.ok(systemService.pageUsers(query));
    }

    @PostMapping
    @PreAuthorize("hasAuthority('system:user')")
    public ApiResponse<AdminUserVO> create(@Valid @RequestBody AdminUserSaveRequest req) {
        return ApiResponse.ok(systemService.createUser(req));
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('system:user')")
    public ApiResponse<AdminUserVO> update(@PathVariable Long id,
                                           @Valid @RequestBody AdminUserSaveRequest req) {
        return ApiResponse.ok(systemService.updateUser(id, req));
    }

    @PostMapping("/{id}/status")
    @PreAuthorize("hasAuthority('system:user')")
    public ApiResponse<AdminUserVO> toggleStatus(@PathVariable Long id, @RequestParam Integer status) {
        return ApiResponse.ok(systemService.toggleStatus(id, status));
    }

    @PostMapping("/{id}/reset-password")
    @PreAuthorize("hasAuthority('system:user')")
    public ApiResponse<Void> resetPassword(@PathVariable Long id,
                                           @RequestBody(required = false) @Valid PasswordResetRequest req) {
        systemService.resetPassword(id, req);
        return ApiResponse.ok();
    }
}
