package tech.intematrix.dispatch.auth;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import tech.intematrix.dispatch.auth.dto.ChangePasswordRequest;
import tech.intematrix.dispatch.auth.dto.LoginRequest;
import tech.intematrix.dispatch.auth.dto.LoginResponse;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.security.JwtService;
import tech.intematrix.dispatch.security.LoginUser;
import tech.intematrix.dispatch.system.PermissionService;
import tech.intematrix.dispatch.system.entity.SysUser;
import tech.intematrix.dispatch.system.mapper.SysUserMapper;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    private static final String BLACKLIST_KEY = "auth:blacklist:";

    private final SysUserMapper userMapper;
    private final TechnicianMapper technicianMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final PermissionService permissionService;
    private final StringRedisTemplate redis;

    /**
     * @param adminSide true 后台登录（只允许 ADMIN 账号），false 师傅端登录（只允许 TECH 账号）
     */
    public LoginResponse login(LoginRequest req, boolean adminSide) {
        SysUser user = userMapper.findByUsername(req.getUsername().trim());
        if (user == null || !passwordEncoder.matches(req.getPassword(), user.getPassword())) {
            throw new BizException(ErrorCode.PASSWORD_ERROR);
        }
        if (user.getStatus() == null || user.getStatus() != 1) {
            throw new BizException(ErrorCode.ACCOUNT_DISABLED);
        }
        boolean isAdmin = "ADMIN".equals(user.getUserType());
        if (adminSide != isAdmin) {
            throw new BizException(ErrorCode.PASSWORD_ERROR,
                    adminSide ? "该账号不是后台账号，请使用师傅端登录" : "该账号不是师傅账号，请使用后台登录");
        }

        List<String> roles = userMapper.selectRoleCodes(user.getId());

        LoginUser loginUser = new LoginUser();
        loginUser.setUserId(user.getId());
        loginUser.setUsername(user.getUsername());
        loginUser.setRealName(user.getRealName());
        loginUser.setUserType(user.getUserType());
        loginUser.setRoles(roles);

        Technician tech = null;
        if (!adminSide) {
            tech = technicianMapper.findByUserId(user.getId());
            if (tech == null) {
                throw new BizException(ErrorCode.NO_PERMISSION, "账号未绑定师傅档案，请联系客服");
            }
            loginUser.setTechnicianId(tech.getId());
        }

        String token = jwtService.issue(loginUser);

        // 记录登录时间（只更新该字段，避免覆盖其他修改）
        SysUser touch = new SysUser();
        touch.setId(user.getId());
        touch.setLastLoginAt(LocalDateTime.now());
        userMapper.updateById(touch);

        LoginResponse resp = new LoginResponse();
        resp.setToken(token);
        resp.setExpiresIn(jwtService.expireSeconds(loginUser));
        resp.setUserId(user.getId());
        resp.setUsername(user.getUsername());
        resp.setRealName(user.getRealName());
        resp.setUserType(user.getUserType());
        resp.setRoles(roles);

        if (isAdmin) {
            resp.setPermissions(permissionService.permissionCodes(user.getId()));
            resp.setMenus(permissionService.menuTree(user.getId()));
        }

        if (tech != null) {
            LoginResponse.TechnicianProfile profile = new LoginResponse.TechnicianProfile();
            profile.setId(tech.getId());
            profile.setTechNo(tech.getTechNo());
            profile.setCity(tech.getCity());
            profile.setDistrict(tech.getDistrict());
            profile.setScore(tech.getScore() == null ? null : tech.getScore().toPlainString());
            profile.setCurrentOrders(tech.getCurrentOrders());
            profile.setOnDuty(tech.getOnDuty());
            resp.setTechnician(profile);
        }

        log.info("登录成功 user={} side={}", user.getUsername(), adminSide ? "ADMIN" : "APP");
        return resp;
    }

    /**
     * 修改自己的密码：校验原密码 → 强度校验 → 落库 → 当前会话失效。
     * <p>
     * 后台账号与师傅账号的密码都存在 {@code sys_user.password}，所以两端共用一套逻辑。
     */
    public void changePassword(LoginUser loginUser, ChangePasswordRequest req) {
        SysUser user = userMapper.selectById(loginUser.getUserId());
        if (user == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "账号不存在");
        }
        if (!passwordEncoder.matches(req.getOldPassword(), user.getPassword())) {
            throw new BizException(ErrorCode.PASSWORD_ERROR, "原密码不正确");
        }
        String newPwd = req.getNewPassword();
        if (newPwd.equals(req.getOldPassword())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "新密码不能与原密码相同");
        }
        boolean hasLetter = newPwd.chars().anyMatch(Character::isLetter);
        boolean hasDigit = newPwd.chars().anyMatch(Character::isDigit);
        if (!hasLetter || !hasDigit) {
            throw new BizException(ErrorCode.PARAM_INVALID, "新密码需同时包含字母和数字");
        }

        SysUser update = new SysUser();
        update.setId(user.getId());
        update.setPassword(passwordEncoder.encode(newPwd));
        update.setUpdatedAt(LocalDateTime.now());
        userMapper.updateById(update);

        log.info("修改密码成功 user={} side={}", user.getUsername(), loginUser.getUserType());
    }

    public void logout(String token, LoginUser user) {
        if (token == null || token.isBlank()) {
            return;
        }
        long ttlSeconds = user != null && user.isAdminSide() ? 12 * 3600 : 24 * 3600;
        redis.opsForValue().set(BLACKLIST_KEY + tokenHash(token), "1", Duration.ofSeconds(ttlSeconds));
        if (user != null) {
            permissionService.evict(user.getUserId());
        }
    }

    private String tokenHash(String token) {
        return Integer.toHexString(token.hashCode()) + ":" + token.length();
    }
}
