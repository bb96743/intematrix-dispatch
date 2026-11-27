package tech.intematrix.dispatch.settlement;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.settlement.dto.DisputeRequest;
import tech.intematrix.dispatch.settlement.dto.SettlementDetailVO;
import tech.intematrix.dispatch.settlement.dto.SettlementItemVO;

import java.util.List;

/**
 * 师傅端：我的结算单 / 对某笔提成提异议
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppSettlementController {

    private final SettlementService settlementService;

    @GetMapping("/settlements")
    public ApiResponse<List<SettlementDetailVO>> mine(@RequestParam(required = false) String month) {
        return ApiResponse.ok(settlementService.appList(SecurityUtils.currentTechnicianId(), month));
    }

    @PostMapping("/settlement-items/{id}/dispute")
    public ApiResponse<SettlementItemVO> dispute(@PathVariable Long id, @Valid @RequestBody DisputeRequest req) {
        return ApiResponse.ok(settlementService.dispute(id, req, SecurityUtils.currentTechnicianId()));
    }
}
