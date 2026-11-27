package tech.intematrix.dispatch.order;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.order.dto.ChargeRequest;
import tech.intematrix.dispatch.order.dto.EvidenceVO;
import tech.intematrix.dispatch.order.dto.PhotoUploadRequest;
import tech.intematrix.dispatch.order.dto.SignatureRequest;
import tech.intematrix.dispatch.order.entity.OrderCharge;
import tech.intematrix.dispatch.order.entity.OrderPhoto;
import tech.intematrix.dispatch.order.entity.OrderSignature;
import tech.intematrix.dispatch.security.SecurityUtils;

import java.util.List;

/**
 * 师傅端：过程照片 / 客户签名 / 收费登记 / 证据总览 / 提交完工
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppEvidenceController {

    private final EvidenceService evidenceService;
    private final AppOrderService appOrderService;

    // ---------------------------------------------------------------- 照片

    @PostMapping("/orders/{id}/photos")
    public ApiResponse<OrderPhoto> addPhoto(@PathVariable Long id, @Valid @RequestBody PhotoUploadRequest req) {
        return ApiResponse.ok(evidenceService.addPhoto(id, SecurityUtils.currentTechnicianId(), req,
                SecurityUtils.current().getRealName()));
    }

    @GetMapping("/orders/{id}/photos")
    public ApiResponse<List<OrderPhoto>> listPhotos(@PathVariable Long id) {
        appOrderService.detail(id, SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(evidenceService.listPhotos(id));
    }

    @DeleteMapping("/photos/{photoId}")
    public ApiResponse<Void> deletePhoto(@PathVariable Long photoId) {
        evidenceService.deletePhoto(photoId, SecurityUtils.currentTechnicianId(),
                SecurityUtils.current().getRealName());
        return ApiResponse.ok();
    }

    // ---------------------------------------------------------------- 签名

    @PostMapping("/orders/{id}/signature")
    public ApiResponse<OrderSignature> saveSignature(@PathVariable Long id,
                                                     @Valid @RequestBody SignatureRequest req,
                                                     HttpServletRequest servletRequest) {
        return ApiResponse.ok(evidenceService.saveSignature(id, SecurityUtils.currentTechnicianId(), req,
                clientIp(servletRequest), servletRequest.getHeader("User-Agent"),
                SecurityUtils.current().getRealName()));
    }

    @GetMapping("/orders/{id}/signature")
    public ApiResponse<OrderSignature> getSignature(@PathVariable Long id) {
        appOrderService.detail(id, SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(evidenceService.getSignature(id));
    }

    // ---------------------------------------------------------------- 收费

    @PostMapping("/orders/{id}/charges")
    public ApiResponse<OrderCharge> registerCharge(@PathVariable Long id, @Valid @RequestBody ChargeRequest req) {
        return ApiResponse.ok(evidenceService.registerCharge(id, SecurityUtils.currentTechnicianId(), req,
                SecurityUtils.current().getRealName()));
    }

    @GetMapping("/orders/{id}/charges")
    public ApiResponse<OrderCharge> getCharge(@PathVariable Long id) {
        appOrderService.detail(id, SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(evidenceService.getCharge(id));
    }

    // ---------------------------------------------------------------- 证据与完工

    @GetMapping("/orders/{id}/evidence")
    public ApiResponse<EvidenceVO> evidence(@PathVariable Long id) {
        appOrderService.detail(id, SecurityUtils.currentTechnicianId());
        return ApiResponse.ok(evidenceService.evidence(id));
    }

    @PostMapping("/orders/{id}/complete")
    public ApiResponse<Void> complete(@PathVariable Long id) {
        appOrderService.complete(id, SecurityUtils.current());
        return ApiResponse.ok();
    }

    private String clientIp(HttpServletRequest request) {
        String forwarded = request.getHeader("X-Forwarded-For");
        if (forwarded != null && !forwarded.isBlank()) {
            return forwarded.split(",")[0].trim();
        }
        return request.getRemoteAddr();
    }
}
