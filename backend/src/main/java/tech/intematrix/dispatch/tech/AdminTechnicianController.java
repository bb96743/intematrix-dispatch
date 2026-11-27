package tech.intematrix.dispatch.tech;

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
import tech.intematrix.dispatch.tech.dto.PasswordResetRequest;
import tech.intematrix.dispatch.tech.dto.TechnicianOptionsVO;
import tech.intematrix.dispatch.tech.dto.TechnicianQuery;
import tech.intematrix.dispatch.tech.dto.TechnicianSaveRequest;
import tech.intematrix.dispatch.tech.dto.TechnicianVO;

/**
 * 管理后台：师傅档案（列表 / 详情 / 新增 / 修改 / 在岗切换 / 重置密码）。
 */
@RestController
@RequestMapping("/api/admin/technicians")
@RequiredArgsConstructor
public class AdminTechnicianController {

    private final TechnicianAdminService technicianService;

    @GetMapping
    @PreAuthorize("hasAuthority('tech:view')")
    public ApiResponse<PageResult<TechnicianVO>> page(TechnicianQuery query) {
        return ApiResponse.ok(technicianService.page(query));
    }

    /** 字典：技能、城市区域、结算方式。放在 {id} 之前只是可读性考虑。 */
    @GetMapping("/options")
    @PreAuthorize("hasAuthority('tech:view')")
    public ApiResponse<TechnicianOptionsVO> options() {
        return ApiResponse.ok(technicianService.options());
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('tech:view')")
    public ApiResponse<TechnicianVO> detail(@PathVariable Long id) {
        return ApiResponse.ok(technicianService.detail(id));
    }

    @PostMapping
    @PreAuthorize("hasAuthority('tech:edit')")
    public ApiResponse<TechnicianVO> create(@Valid @RequestBody TechnicianSaveRequest req) {
        return ApiResponse.ok(technicianService.create(req));
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('tech:edit')")
    public ApiResponse<TechnicianVO> update(@PathVariable Long id,
                                            @Valid @RequestBody TechnicianSaveRequest req) {
        return ApiResponse.ok(technicianService.update(id, req));
    }

    @PostMapping("/{id}/duty")
    @PreAuthorize("hasAuthority('tech:edit')")
    public ApiResponse<TechnicianVO> toggleDuty(@PathVariable Long id, @RequestParam Integer onDuty) {
        return ApiResponse.ok(technicianService.toggleDuty(id, onDuty));
    }

    @PostMapping("/{id}/reset-password")
    @PreAuthorize("hasAuthority('tech:edit')")
    public ApiResponse<Void> resetPassword(@PathVariable Long id,
                                           @RequestBody(required = false) @Valid PasswordResetRequest req) {
        technicianService.resetPassword(id, req);
        return ApiResponse.ok();
    }
}
