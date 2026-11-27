package tech.intematrix.dispatch.service;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.service.dto.ComplaintVO;
import tech.intematrix.dispatch.service.dto.RevisitQuery;
import tech.intematrix.dispatch.service.dto.RevisitSubmitRequest;
import tech.intematrix.dispatch.service.dto.RevisitSummaryVO;
import tech.intematrix.dispatch.service.dto.RevisitVO;
import tech.intematrix.dispatch.service.dto.ToComplaintRequest;

import java.util.Map;

@RestController
@RequestMapping("/api/admin/revisits")
@RequiredArgsConstructor
public class AdminRevisitController {

    private final RevisitService revisitService;

    @GetMapping
    @PreAuthorize("hasAuthority('revisit:view')")
    public ApiResponse<PageResult<RevisitVO>> page(RevisitQuery query) {
        return ApiResponse.ok(revisitService.page(query));
    }

    @GetMapping("/summary")
    @PreAuthorize("hasAuthority('revisit:view')")
    public ApiResponse<RevisitSummaryVO> summary() {
        return ApiResponse.ok(revisitService.summary());
    }

    @PostMapping("/{id}/submit")
    @PreAuthorize("hasAuthority('revisit:handle')")
    public ApiResponse<Void> submit(@PathVariable Long id, @Valid @RequestBody RevisitSubmitRequest req) {
        revisitService.submit(id, req, SecurityUtils.current());
        return ApiResponse.ok();
    }

    @PostMapping("/{id}/to-complaint")
    @PreAuthorize("hasAuthority('revisit:handle') and hasAuthority('complaint:handle')")
    public ApiResponse<ComplaintVO> toComplaint(@PathVariable Long id, @Valid @RequestBody ToComplaintRequest req) {
        return ApiResponse.ok(revisitService.toComplaint(id, req, SecurityUtils.current()));
    }

    /** 手动触发历史补偿，便于运维核对；日常仍由完工钩子和定时任务自动执行。 */
    @PostMapping("/backfill")
    @PreAuthorize("hasAuthority('revisit:handle')")
    public ApiResponse<Map<String, Integer>> backfill() {
        return ApiResponse.ok(Map.of("created", revisitService.backfillMissing()));
    }
}
