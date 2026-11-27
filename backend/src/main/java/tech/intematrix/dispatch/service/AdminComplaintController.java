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
import tech.intematrix.dispatch.service.dto.ComplaintCreateRequest;
import tech.intematrix.dispatch.service.dto.ComplaintDetailVO;
import tech.intematrix.dispatch.service.dto.ComplaintHandleRequest;
import tech.intematrix.dispatch.service.dto.ComplaintQuery;
import tech.intematrix.dispatch.service.dto.ComplaintVO;

import java.util.Map;

@RestController
@RequestMapping("/api/admin/complaints")
@RequiredArgsConstructor
public class AdminComplaintController {

    private final ComplaintService complaintService;

    @GetMapping
    @PreAuthorize("hasAuthority('complaint:view')")
    public ApiResponse<PageResult<ComplaintVO>> page(ComplaintQuery query) {
        return ApiResponse.ok(complaintService.page(query));
    }

    @GetMapping("/summary")
    @PreAuthorize("hasAuthority('complaint:view')")
    public ApiResponse<Map<String, Integer>> summary() {
        return ApiResponse.ok(complaintService.summary());
    }

    @PostMapping
    @PreAuthorize("hasAuthority('complaint:handle')")
    public ApiResponse<ComplaintVO> create(@Valid @RequestBody ComplaintCreateRequest req) {
        return ApiResponse.ok(complaintService.createManual(req, SecurityUtils.current()));
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('complaint:view')")
    public ApiResponse<ComplaintDetailVO> detail(@PathVariable Long id) {
        return ApiResponse.ok(complaintService.detail(id));
    }

    @PostMapping("/{id}/handle")
    @PreAuthorize("hasAuthority('complaint:handle')")
    public ApiResponse<ComplaintDetailVO> handle(@PathVariable Long id,
                                                 @Valid @RequestBody ComplaintHandleRequest req) {
        return ApiResponse.ok(complaintService.handle(id, req, SecurityUtils.current()));
    }
}
