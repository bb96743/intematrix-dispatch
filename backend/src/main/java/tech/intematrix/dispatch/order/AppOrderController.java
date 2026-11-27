package tech.intematrix.dispatch.order;

import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.order.dto.OrderVO;
import tech.intematrix.dispatch.order.entity.OrderStatusLog;
import tech.intematrix.dispatch.security.SecurityUtils;

import java.util.List;
import java.util.Map;

/**
 * 师傅端：待接单 / 我的工单 / 接单 / 拒单 / 出发
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppOrderController {

    private final AppOrderService appOrderService;

    @GetMapping("/home/summary")
    public ApiResponse<Map<String, Object>> summary() {
        return ApiResponse.ok(appOrderService.homeSummary(SecurityUtils.currentTechnicianId()));
    }

    @GetMapping("/orders/pending")
    public ApiResponse<List<OrderVO>> pending() {
        return ApiResponse.ok(appOrderService.pending(SecurityUtils.currentTechnicianId()));
    }

    @GetMapping("/orders/mine")
    public ApiResponse<List<OrderVO>> mine(@RequestParam(required = false) String status) {
        return ApiResponse.ok(appOrderService.mine(SecurityUtils.currentTechnicianId(), status));
    }

    @GetMapping("/orders/{id}")
    public ApiResponse<OrderVO> detail(@PathVariable Long id) {
        return ApiResponse.ok(appOrderService.detail(id, SecurityUtils.currentTechnicianId()));
    }

    /** 我的工单流转记录（时间轴） */
    @GetMapping("/orders/{id}/timeline")
    public ApiResponse<List<OrderStatusLog>> timeline(@PathVariable Long id) {
        return ApiResponse.ok(appOrderService.timeline(id, SecurityUtils.currentTechnicianId()));
    }

    @PostMapping("/orders/{id}/accept")
    public ApiResponse<Void> accept(@PathVariable Long id) {
        appOrderService.accept(id, SecurityUtils.current());
        return ApiResponse.ok();
    }

    @PostMapping("/orders/{id}/reject")
    public ApiResponse<Void> reject(@PathVariable Long id, @RequestBody Map<String, String> body) {
        appOrderService.reject(id, SecurityUtils.current(), body.get("reason"));
        return ApiResponse.ok();
    }

    @PostMapping("/orders/{id}/depart")
    public ApiResponse<Void> depart(@PathVariable Long id) {
        appOrderService.depart(id, SecurityUtils.current());
        return ApiResponse.ok();
    }

    /** 开始服务：内部强校验到场打卡有效性 */
    @PostMapping("/orders/{id}/start")
    public ApiResponse<Void> start(@PathVariable Long id) {
        appOrderService.start(id, SecurityUtils.current());
        return ApiResponse.ok();
    }

    /** 导航信息：目的地坐标 + 电话，客户端调起高德/百度地图 */
    @GetMapping("/orders/{id}/navigation")
    public ApiResponse<Map<String, Object>> navigation(@PathVariable Long id) {
        OrderVO vo = appOrderService.detail(id, SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(Map.of(
                "orderNo", vo.getOrderNo(),
                "address", vo.getAddress(),
                "lng", vo.getLng(),
                "lat", vo.getLat(),
                "customerName", vo.getCustomerName(),
                "customerPhone", vo.getCustomerPhone()
        ));
    }
}
