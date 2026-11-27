package tech.intematrix.dispatch.system;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.system.dto.PermissionNodeVO;
import tech.intematrix.dispatch.system.dto.RolePermissionSaveRequest;
import tech.intematrix.dispatch.system.dto.RoleSaveRequest;
import tech.intematrix.dispatch.system.dto.RoleVO;

import java.util.List;

/**
 * 管理后台：角色与权限分配。
 * 角色列表同时给账号管理页的角色下拉用，所以 system:user 也放行。
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminRoleController {

    private final SystemAdminService systemService;

    @GetMapping("/roles")
    @PreAuthorize("hasAnyAuthority('system:user','system:role')")
    public ApiResponse<List<RoleVO>> roles() {
        return ApiResponse.ok(systemService.roles());
    }

    @PostMapping("/roles")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<RoleVO> create(@Valid @RequestBody RoleSaveRequest req) {
        return ApiResponse.ok(systemService.createRole(req));
    }

    @PutMapping("/roles/{id}")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<RoleVO> update(@PathVariable Long id, @Valid @RequestBody RoleSaveRequest req) {
        return ApiResponse.ok(systemService.updateRole(id, req));
    }

    @DeleteMapping("/roles/{id}")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<Void> delete(@PathVariable Long id) {
        systemService.deleteRole(id);
        return ApiResponse.ok();
    }

    @GetMapping("/roles/{id}/permissions")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<List<Long>> permissions(@PathVariable Long id) {
        return ApiResponse.ok(systemService.rolePermissionIds(id));
    }

    @PutMapping("/roles/{id}/permissions")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<Void> savePermissions(@PathVariable Long id,
                                             @Valid @RequestBody RolePermissionSaveRequest req) {
        systemService.saveRolePermissions(id, req.getPermissionIds());
        return ApiResponse.ok();
    }

    /** 全量权限树（目录 / 菜单 / 按钮），供角色授权页渲染 */
    @GetMapping("/permissions/tree")
    @PreAuthorize("hasAuthority('system:role')")
    public ApiResponse<List<PermissionNodeVO>> permissionTree() {
        return ApiResponse.ok(systemService.permissionTree());
    }
}
