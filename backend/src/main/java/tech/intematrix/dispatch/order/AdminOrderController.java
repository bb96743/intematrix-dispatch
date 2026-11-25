package tech.intematrix.dispatch.order;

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
import tech.intematrix.dispatch.order.dto.AssignRequest;
import tech.intematrix.dispatch.order.dto.DispatchCandidate;
import tech.intematrix.dispatch.order.dto.OrderCreateRequest;
import tech.intematrix.dispatch.order.dto.OrderQuery;
import tech.intematrix.dispatch.order.dto.OrderVO;
import tech.intematrix.dispatch.order.entity.OrderAssignment;
import tech.intematrix.dispatch.order.entity.OrderStatusLog;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.tech.entity.Technician;

import java.util.List;
import java.util.Map;

/**
 * 管理后台：工单池 / 工单详情 / 派工台
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminOrderController {

    private final OrderService orderService;
    private final DispatchService dispatchService;

    @GetMapping("/orders")
    @PreAuthorize("hasAuthority('order:view')")
    public ApiResponse<PageResult<OrderVO>> page(OrderQuery query) {
        return ApiResponse.ok(orderService.page(query));
    }

    @GetMapping("/orders/{id}")
    @PreAuthorize("hasAuthority('order:view')")
    public ApiResponse<OrderVO> detail(@PathVariable Long id) {
        return ApiResponse.ok(orderService.detail(id));
    }

    @PostMapping("/orders")
    @PreAuthorize("hasAuthority('order:create')")
    public ApiResponse<OrderVO> create(@Valid @RequestBody OrderCreateRequest req) {
        LoginUser user = SecurityUtils.current();
        return ApiResponse.ok(orderService.create(req, user.getUserId(), user.getRealName()));
    }

    @PostMapping("/orders/{id}/cancel")
    @PreAuthorize("hasAuthority('order:cancel')")
    public ApiResponse<Void> cancel(@PathVariable Long id, @RequestBody Map<String, String> body) {
        LoginUser user = SecurityUtils.current();
        orderService.cancel(id, body.get("reason"), user.getUserId(), user.getRealName(), "ADMIN");
        return ApiResponse.ok();
    }

    @GetMapping("/orders/{id}/timeline")
    @PreAuthorize("hasAuthority('order:view')")
    public ApiResponse<Map<String, Object>> timeline(@PathVariable Long id) {
        List<OrderStatusLog> statusLogs = orderService.timeline(id);
        List<OrderAssignment> assignments = dispatchService.history(id);
        return ApiResponse.ok(Map.of("statusLogs", statusLogs, "assignments", assignments));
    }

    // ---------------------------------------------------------------- 派工台

    @GetMapping("/dispatch/recommend")
    @PreAuthorize("hasAuthority('order:assign')")
    public ApiResponse<List<DispatchCandidate>> recommend(@RequestParam Long orderId) {
        return ApiResponse.ok(dispatchService.recommend(orderId));
    }

    @PostMapping("/dispatch/{orderId}/assign")
    @PreAuthorize("hasAuthority('order:assign')")
    public ApiResponse<Void> assign(@PathVariable Long orderId, @Valid @RequestBody AssignRequest req) {
        LoginUser user = SecurityUtils.current();
        dispatchService.assign(orderId, req, user.getUserId(), user.getRealName());
        return ApiResponse.ok();
    }

    @PostMapping("/dispatch/{orderId}/reassign")
    @PreAuthorize("hasAuthority('order:reassign')")
    public ApiResponse<Void> reassign(@PathVariable Long orderId, @Valid @RequestBody AssignRequest req) {
        LoginUser user = SecurityUtils.current();
        dispatchService.reassign(orderId, req, user.getUserId(), user.getRealName());
        return ApiResponse.ok();
    }

    @GetMapping("/dispatch/technicians")
    @PreAuthorize("hasAuthority('order:assign')")
    public ApiResponse<List<Technician>> technicians(@RequestParam(required = false) String city) {
        return ApiResponse.ok(dispatchService.onDutyTechnicians(city));
    }
}
