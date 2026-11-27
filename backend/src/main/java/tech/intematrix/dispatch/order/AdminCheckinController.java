package tech.intematrix.dispatch.order;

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
import tech.intematrix.dispatch.order.dto.CheckinAuditRequest;
import tech.intematrix.dispatch.order.dto.CheckinQuery;
import tech.intematrix.dispatch.order.dto.CheckinVO;
import tech.intematrix.dispatch.security.SecurityUtils;

/**
 * 管理后台：打卡记录 / 异常打卡审核
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminCheckinController {

    private final CheckinService checkinService;

    @GetMapping("/checkins")
    @PreAuthorize("hasAuthority('order:view')")
    public ApiResponse<PageResult<CheckinVO>> page(CheckinQuery query) {
        return ApiResponse.ok(checkinService.page(query));
    }

    @PostMapping("/checkins/{id}/audit")
    @PreAuthorize("hasAuthority('order:audit_checkin')")
    public ApiResponse<Void> audit(@PathVariable Long id, @Valid @RequestBody CheckinAuditRequest req) {
        checkinService.audit(id, req, SecurityUtils.current());
        return ApiResponse.ok();
    }
}
