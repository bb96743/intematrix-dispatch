package tech.intematrix.dispatch.security;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;

/**
 * 当前登录态读取
 */
public final class SecurityUtils {

    private SecurityUtils() {
    }

    public static LoginUser current() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof LoginUser user)) {
            throw new BizException(ErrorCode.UNAUTHORIZED);
        }
        return user;
    }

    public static LoginUser currentOrNull() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.getPrincipal() instanceof LoginUser user) {
            return user;
        }
        return null;
    }

    public static Long currentUserId() {
        return current().getUserId();
    }

    /** 师傅端接口取当前师傅档案 id，未绑定档案直接拒绝 */
    public static Long currentTechnicianId() {
        LoginUser user = current();
        if (user.getTechnicianId() == null) {
            throw new BizException(ErrorCode.NO_PERMISSION, "当前账号未绑定师傅档案，请联系客服");
        }
        return user.getTechnicianId();
    }
}
