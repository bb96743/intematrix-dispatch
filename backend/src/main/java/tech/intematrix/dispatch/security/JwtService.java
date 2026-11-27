package tech.intematrix.dispatch.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.config.DispatchProperties;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.Date;
import java.util.List;

/**
 * JWT 签发与校验。后台 token 与师傅端 token 用 aud 隔离，互不通用。
 */
@Slf4j
@Component
public class JwtService {

    private final SecretKey key;
    private final DispatchProperties props;

    public JwtService(DispatchProperties props) {
        this.props = props;
        byte[] secret = props.getJwt().getSecret().getBytes(StandardCharsets.UTF_8);
        if (secret.length < 32) {
            throw new IllegalStateException("dispatch.jwt.secret 长度必须不少于 32 字节");
        }
        this.key = Keys.hmacShaKeyFor(secret);
    }

    public String issue(LoginUser user) {
        long minutes = user.isAdminSide()
                ? props.getJwt().getAdminExpireMinutes()
                : props.getJwt().getAppExpireMinutes();
        String audience = user.isAdminSide() ? LoginUser.AUD_ADMIN : LoginUser.AUD_APP;
        Date now = new Date();
        return Jwts.builder()
                .subject(String.valueOf(user.getUserId()))
                .audience().add(audience).and()
                .claim("username", user.getUsername())
                .claim("realName", user.getRealName())
                .claim("userType", user.getUserType())
                .claim("roles", user.getRoles())
                .claim("technicianId", user.getTechnicianId())
                .issuedAt(now)
                .expiration(new Date(now.getTime() + minutes * 60_000))
                .signWith(key)
                .compact();
    }

    public long expireSeconds(LoginUser user) {
        long minutes = user.isAdminSide()
                ? props.getJwt().getAdminExpireMinutes()
                : props.getJwt().getAppExpireMinutes();
        return minutes * 60;
    }

    /**
     * 解析并校验 aud，失败抛 401/过期错误
     */
    public LoginUser parse(String token, String expectedAudience) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(key)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            if (!claims.getAudience().contains(expectedAudience)) {
                throw new BizException(ErrorCode.UNAUTHORIZED);
            }

            LoginUser user = new LoginUser();
            user.setUserId(Long.valueOf(claims.getSubject()));
            user.setUsername(claims.get("username", String.class));
            user.setRealName(claims.get("realName", String.class));
            user.setUserType(claims.get("userType", String.class));
            List<?> roles = claims.get("roles", List.class);
            user.setRoles(roles == null ? List.of() : roles.stream().map(String::valueOf).toList());
            Object techId = claims.get("technicianId");
            user.setTechnicianId(techId == null ? null : Long.valueOf(String.valueOf(techId)));
            return user;
        } catch (BizException e) {
            throw e;
        } catch (io.jsonwebtoken.ExpiredJwtException e) {
            throw new BizException(ErrorCode.TOKEN_EXPIRED);
        } catch (Exception e) {
            log.debug("token 解析失败: {}", e.getMessage());
            throw new BizException(ErrorCode.UNAUTHORIZED);
        }
    }
}
