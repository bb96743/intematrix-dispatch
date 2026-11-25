package tech.intematrix.dispatch.order;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.order.dto.CheckinRequest;
import tech.intematrix.dispatch.order.dto.CheckinVO;
import tech.intematrix.dispatch.security.SecurityUtils;

/**
 * 师傅端：到场打卡 / 查询本单打卡状态
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppCheckinController {

    private final CheckinService checkinService;

    @PostMapping("/orders/{id}/checkin")
    public ApiResponse<CheckinVO> checkin(@PathVariable Long id, @Valid @RequestBody CheckinRequest req) {
        return ApiResponse.ok(checkinService.checkin(id, SecurityUtils.currentTechnicianId(), req,
                SecurityUtils.current()));
    }

    /** 无打卡记录时返回 null，前端据此显示"到场打卡"按钮 */
    @GetMapping("/orders/{id}/checkin")
    public ApiResponse<CheckinVO> myCheckin(@PathVariable Long id) {
        return ApiResponse.ok(checkinService.myCheckin(id, SecurityUtils.currentTechnicianId()));
    }
}
