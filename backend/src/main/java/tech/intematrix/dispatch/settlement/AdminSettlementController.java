package tech.intematrix.dispatch.settlement;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.settlement.dto.AdjustRequest;
import tech.intematrix.dispatch.settlement.dto.GenerateRequest;
import tech.intematrix.dispatch.settlement.dto.GenerateResultVO;
import tech.intematrix.dispatch.settlement.dto.PreviewVO;
import tech.intematrix.dispatch.settlement.dto.RejectRequest;
import tech.intematrix.dispatch.settlement.dto.RuleSaveRequest;
import tech.intematrix.dispatch.settlement.dto.RuleVO;
import tech.intematrix.dispatch.settlement.dto.SettlementDetailVO;
import tech.intematrix.dispatch.settlement.dto.SettlementItemVO;
import tech.intematrix.dispatch.settlement.dto.SettlementQuery;
import tech.intematrix.dispatch.settlement.dto.SettlementVO;

import java.nio.charset.StandardCharsets;
import java.util.List;

/**
 * 管理后台：结算单 / 试算 / 生成 / 确认 / 调整 / 申诉 / 导出 / 提成规则
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminSettlementController {

    private static final MediaType XLSX =
            MediaType.parseMediaType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

    private final SettlementService settlementService;
    private final CommissionRuleAdminService ruleAdminService;

    @GetMapping("/settlements")
    @PreAuthorize("hasAuthority('settle:view')")
    public ApiResponse<PageResult<SettlementVO>> page(SettlementQuery query) {
        return ApiResponse.ok(settlementService.page(query));
    }

    /** 试算放在 {id} 之前只是可读性考虑，Spring 会按字面量优先匹配 */
    @PostMapping("/settlements/preview")
    @PreAuthorize("hasAuthority('settle:generate')")
    public ApiResponse<PreviewVO> preview(@RequestParam String month) {
        return ApiResponse.ok(settlementService.preview(month));
    }

    @PostMapping("/settlements/generate")
    @PreAuthorize("hasAuthority('settle:generate')")
    public ApiResponse<GenerateResultVO> generate(@Valid @RequestBody GenerateRequest req) {
        return ApiResponse.ok(settlementService.generate(req, SecurityUtils.current()));
    }

    @GetMapping("/settlements/export")
    @PreAuthorize("hasAuthority('settle:export')")
    public ResponseEntity<ByteArrayResource> export(@RequestParam String month) {
        byte[] bytes = settlementService.export(month);
        String filename = "结算单_" + month.trim() + ".xlsx";
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(XLSX);
        headers.setContentDisposition(ContentDisposition.attachment()
                .filename(filename, StandardCharsets.UTF_8).build());
        headers.setContentLength(bytes.length);
        return ResponseEntity.ok().headers(headers).body(new ByteArrayResource(bytes));
    }

    @GetMapping("/settlements/{id}")
    @PreAuthorize("hasAuthority('settle:view')")
    public ApiResponse<SettlementDetailVO> detail(@PathVariable Long id) {
        return ApiResponse.ok(settlementService.detail(id));
    }

    @PostMapping("/settlements/{id}/confirm")
    @PreAuthorize("hasAuthority('settle:generate')")
    public ApiResponse<SettlementVO> confirm(@PathVariable Long id) {
        return ApiResponse.ok(settlementService.confirm(id, SecurityUtils.current()));
    }

    @PostMapping("/settlement-items/{id}/adjust")
    @PreAuthorize("hasAuthority('settle:dispute')")
    public ApiResponse<SettlementItemVO> adjust(@PathVariable Long id, @Valid @RequestBody AdjustRequest req) {
        return ApiResponse.ok(settlementService.adjust(id, req, SecurityUtils.current()));
    }

    @PostMapping("/settlement-items/{id}/reject")
    @PreAuthorize("hasAuthority('settle:dispute')")
    public ApiResponse<SettlementItemVO> reject(@PathVariable Long id, @Valid @RequestBody RejectRequest req) {
        return ApiResponse.ok(settlementService.reject(id, req, SecurityUtils.current()));
    }

    @GetMapping("/settlement-disputes")
    @PreAuthorize("hasAuthority('settle:dispute')")
    public ApiResponse<List<SettlementItemVO>> disputes(@RequestParam(required = false) String month,
                                                        @RequestParam(required = false) String status) {
        return ApiResponse.ok(settlementService.disputes(month, status));
    }

    // ---------------------------------------------------------------- 规则

    @GetMapping("/commission-rules")
    @PreAuthorize("hasAuthority('settle:view')")
    public ApiResponse<List<RuleVO>> rules() {
        return ApiResponse.ok(ruleAdminService.list());
    }

    @PostMapping("/commission-rules")
    @PreAuthorize("hasAuthority('settle:generate')")
    public ApiResponse<RuleVO> saveRule(@Valid @RequestBody RuleSaveRequest req) {
        return ApiResponse.ok(ruleAdminService.save(req));
    }

    @PostMapping("/commission-rules/{id}/toggle")
    @PreAuthorize("hasAuthority('settle:generate')")
    public ApiResponse<RuleVO> toggle(@PathVariable Long id,
                                      @RequestParam(required = false) Integer enabled) {
        return ApiResponse.ok(ruleAdminService.toggle(id, enabled));
    }
}
