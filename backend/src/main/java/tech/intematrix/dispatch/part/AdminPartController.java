package tech.intematrix.dispatch.part;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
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
import tech.intematrix.dispatch.order.OrderService;
import tech.intematrix.dispatch.order.dto.OrderQuery;
import tech.intematrix.dispatch.order.dto.OrderVO;
import tech.intematrix.dispatch.part.dto.PartDocAuditRequest;
import tech.intematrix.dispatch.part.dto.PartDocCreateRequest;
import tech.intematrix.dispatch.part.dto.PartDocQuery;
import tech.intematrix.dispatch.part.dto.PartDocVO;
import tech.intematrix.dispatch.part.dto.PartQuery;
import tech.intematrix.dispatch.part.dto.PartSaveRequest;
import tech.intematrix.dispatch.part.dto.PartStatsVO;
import tech.intematrix.dispatch.part.dto.PartVO;
import tech.intematrix.dispatch.part.dto.StockLogVO;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.tech.entity.Technician;

import java.util.List;

/**
 * 管理后台：配件台账 / 三单（领用·核销·退库）/ 库存流水。
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminPartController {

    private final PartService partService;
    private final OrderService orderService;

    // ---------------------------------------------------------------- 台账

    @GetMapping("/parts")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<PageResult<PartVO>> parts(PartQuery query) {
        return ApiResponse.ok(partService.pageParts(query));
    }

    @GetMapping("/parts/categories")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<List<String>> categories() {
        return ApiResponse.ok(partService.categories());
    }

    @PostMapping("/parts")
    @PreAuthorize("hasAuthority('part:edit')")
    public ApiResponse<PartVO> savePart(@Valid @RequestBody PartSaveRequest req) {
        return ApiResponse.ok(partService.savePart(req));
    }

    @GetMapping("/parts/{id}/stock-logs")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<List<StockLogVO>> partStockLogs(@PathVariable Long id,
                                                       @RequestParam(defaultValue = "50") int limit) {
        return ApiResponse.ok(partService.stockLogs(id, limit));
    }

    @GetMapping("/part-stock-logs")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<List<StockLogVO>> stockLogs(@RequestParam(required = false) Long partId,
                                                   @RequestParam(defaultValue = "100") int limit) {
        return ApiResponse.ok(partService.stockLogs(partId, limit));
    }

    // ---------------------------------------------------------------- 三单

    @GetMapping("/part-docs")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<PageResult<PartDocVO>> docs(PartDocQuery query) {
        return ApiResponse.ok(partService.pageDocs(query));
    }

    @GetMapping("/part-docs/{id}")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<PartDocVO> doc(@PathVariable Long id) {
        return ApiResponse.ok(partService.docDetail(id));
    }

    @PostMapping("/part-docs")
    @PreAuthorize("hasAuthority('part:edit')")
    public ApiResponse<PartDocVO> create(@Valid @RequestBody PartDocCreateRequest req) {
        LoginUser user = SecurityUtils.current();
        return ApiResponse.ok(partService.create(req, user.getUserId(), user.getRealName()));
    }

    @PostMapping("/part-docs/{id}/audit")
    @PreAuthorize("hasAuthority('part:audit')")
    public ApiResponse<PartDocVO> audit(@PathVariable Long id, @Valid @RequestBody PartDocAuditRequest req) {
        LoginUser user = SecurityUtils.current();
        return ApiResponse.ok(partService.audit(id, Boolean.TRUE.equals(req.getPass()),
                req.getRemark(), user.getUserId(), user.getRealName()));
    }

    @GetMapping("/part-stats")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<PartStatsVO> stats() {
        return ApiResponse.ok(partService.stats());
    }

    // ---------------------------------------------------------------- 建单辅助

    @GetMapping("/part-technicians")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<List<Technician>> technicians(@RequestParam(required = false) String keyword) {
        return ApiResponse.ok(partService.technicians(keyword));
    }

    /** 核销建单时按师傅挑工单，避免选到别人的单 */
    @GetMapping("/part-tech-orders")
    @PreAuthorize("hasAuthority('part:view')")
    public ApiResponse<List<OrderVO>> techOrders(@RequestParam Long technicianId) {
        OrderQuery q = new OrderQuery();
        q.setTechnicianId(technicianId);
        q.setPageSize(50);
        return ApiResponse.ok(orderService.page(q).getRecords());
    }
}
