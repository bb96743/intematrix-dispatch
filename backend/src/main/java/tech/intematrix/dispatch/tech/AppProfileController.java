package tech.intematrix.dispatch.tech;

import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.auth.dto.LoginResponse;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.util.Map;

/**
 * 师傅端「我是谁」：App 冷启动时用本地 token 换回当前档案。
 *
 * 结构与登录响应里的 technician 完全一致，客户端恢复登录态时可以直接复用解析逻辑。
 * 账号被停用 / token 失效时由过滤器拦成 401，App 侧据此清本地登录态。
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppProfileController {

    private final TechnicianMapper technicianMapper;

    @GetMapping("/profile")
    public ApiResponse<Map<String, Object>> profile() {
        LoginUser user = SecurityUtils.current();
        Technician tech = technicianMapper.findByUserId(user.getUserId());
        if (tech == null) {
            throw new BizException(ErrorCode.NO_PERMISSION, "账号未绑定师傅档案，请联系客服");
        }
        LoginResponse.TechnicianProfile profile = new LoginResponse.TechnicianProfile();
        profile.setId(tech.getId());
        profile.setTechNo(tech.getTechNo());
        profile.setCity(tech.getCity());
        profile.setDistrict(tech.getDistrict());
        profile.setScore(tech.getScore() == null ? null : tech.getScore().toPlainString());
        profile.setCurrentOrders(tech.getCurrentOrders());
        profile.setOnDuty(tech.getOnDuty());

        return ApiResponse.ok(Map.of(
                "username", user.getUsername(),
                "realName", user.getRealName() == null ? "" : user.getRealName(),
                "technician", profile
        ));
    }
}
