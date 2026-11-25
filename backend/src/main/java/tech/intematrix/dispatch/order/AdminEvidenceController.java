package tech.intematrix.dispatch.order;

import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.order.dto.EvidenceVO;

/**
 * 管理后台：查看工单留证（照片 / 签名 / 收费 / 打卡）
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminEvidenceController {

    private final EvidenceService evidenceService;

    @GetMapping("/orders/{id}/evidence")
    @PreAuthorize("hasAuthority('order:view')")
    public ApiResponse<EvidenceVO> evidence(@PathVariable Long id) {
        return ApiResponse.ok(evidenceService.evidence(id));
    }
}
