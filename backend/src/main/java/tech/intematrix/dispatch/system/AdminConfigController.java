package tech.intematrix.dispatch.system;

import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.system.dto.ConfigItemVO;
import tech.intematrix.dispatch.system.dto.ConfigSaveRequest;

import java.util.List;

/**
 * 管理后台：系统配置。打卡阈值、派工权重、回访延迟等参数不写死在代码里。
 */
@RestController
@RequestMapping("/api/admin/configs")
@RequiredArgsConstructor
public class AdminConfigController {

    private final SystemAdminService systemService;

    @GetMapping
    @PreAuthorize("hasAuthority('system:config')")
    public ApiResponse<List<ConfigItemVO>> list() {
        return ApiResponse.ok(systemService.configs());
    }

    /** 批量保存，只更新传上来的项；值未变化的会被跳过 */
    @PutMapping
    @PreAuthorize("hasAuthority('system:config')")
    public ApiResponse<Void> save(@RequestBody List<ConfigSaveRequest> items) {
        systemService.saveConfigs(items);
        return ApiResponse.ok();
    }
}
