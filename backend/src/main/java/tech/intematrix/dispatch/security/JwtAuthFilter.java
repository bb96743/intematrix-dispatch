package tech.intematrix.dispatch.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.system.PermissionService;

import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * JWT 鉴权过滤器。按路径前缀决定接受的 aud：/api/app/** 只认师傅端 token，其余只认后台 token。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class JwtAuthFilter extends OncePerRequestFilter {

    private static final String HEADER = "Authorization";
    private static final String BEARER = "Bearer ";
    private static final String BLACKLIST_KEY = "auth:blacklist:";

    private final JwtService jwtService;
    private final PermissionService permissionService;
    private final StringRedisTemplate redis;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String token = resolveToken(request);
        if (token == null) {
            chain.doFilter(request, response);
            return;
        }

        String path = request.getRequestURI();
        String expectedAud = path.startsWith("/api/app/") ? LoginUser.AUD_APP : LoginUser.AUD_ADMIN;

        try {
            if (Boolean.TRUE.equals(redis.hasKey(BLACKLIST_KEY + tokenHash(token)))) {
                throw new BizException(tech.intematrix.dispatch.common.ErrorCode.TOKEN_EXPIRED);
            }
            LoginUser user = jwtService.parse(token, expectedAud);
            user.setPermissions(user.isAdminSide() ? permissionService.permissionCodes(user.getUserId()) : List.of());

            List<SimpleGrantedAuthority> authorities = new ArrayList<>();
            authorities.add(new SimpleGrantedAuthority(user.isAdminSide() ? "ROLE_ADMIN" : "ROLE_TECH"));
            user.getPermissions().forEach(p -> authorities.add(new SimpleGrantedAuthority(p)));

            UsernamePasswordAuthenticationToken auth =
                    new UsernamePasswordAuthenticationToken(user, null, authorities);
            SecurityContextHolder.getContext().setAuthentication(auth);
        } catch (BizException e) {
            // 交给 SecurityConfig 的 entryPoint 统一返回 401 结构
            request.setAttribute("auth_error_code", e.getCode());
            request.setAttribute("auth_error_msg", e.getMessage());
            SecurityContextHolder.clearContext();
        }

        chain.doFilter(request, response);
    }

    private String resolveToken(HttpServletRequest request) {
        String header = request.getHeader(HEADER);
        if (header != null && header.startsWith(BEARER)) {
            return header.substring(BEARER.length()).trim();
        }
        return null;
    }

    private String tokenHash(String token) {
        return Integer.toHexString(token.hashCode()) + ":" + token.length();
    }
}
