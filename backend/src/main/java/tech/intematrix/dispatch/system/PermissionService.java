package tech.intematrix.dispatch.system;

import lombok.RequiredArgsConstructor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;
import tech.intematrix.dispatch.auth.dto.MenuNode;
import tech.intematrix.dispatch.system.entity.SysPermission;
import tech.intematrix.dispatch.system.mapper.SysUserMapper;

import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * 权限读取与缓存。权限变化频率低，缓存 10 分钟；改角色权限时主动清理。
 */
@Service
@RequiredArgsConstructor
public class PermissionService {

    private static final String PERM_CACHE_KEY = "auth:perm:";
    private static final Duration PERM_TTL = Duration.ofMinutes(10);

    private final SysUserMapper userMapper;
    private final StringRedisTemplate redis;

    public List<String> permissionCodes(Long userId) {
        String cacheKey = PERM_CACHE_KEY + userId;
        String cached = redis.opsForValue().get(cacheKey);
        if (cached != null) {
            return cached.isEmpty() ? List.of() : List.of(cached.split(","));
        }
        List<String> codes = userMapper.selectPermissionCodes(userId);
        redis.opsForValue().set(cacheKey, String.join(",", codes), PERM_TTL);
        return codes;
    }

    public void evict(Long userId) {
        redis.delete(PERM_CACHE_KEY + userId);
    }

    /**
     * 菜单树（DIR + MENU），按 sort 升序组装父子
     */
    public List<MenuNode> menuTree(Long userId) {
        List<SysPermission> all = userMapper.selectMenus(userId);
        Map<Long, List<SysPermission>> byParent = all.stream()
                .collect(Collectors.groupingBy(p -> p.getParentId() == null ? 0L : p.getParentId()));

        List<MenuNode> roots = new ArrayList<>();
        for (SysPermission p : byParent.getOrDefault(0L, List.of())) {
            MenuNode node = toNode(p);
            node.setChildren(buildChildren(p.getId(), byParent));
            roots.add(node);
        }
        roots.sort(Comparator.comparing(n -> n.getSort() == null ? 0 : n.getSort()));
        return roots;
    }

    private List<MenuNode> buildChildren(Long parentId, Map<Long, List<SysPermission>> byParent) {
        List<MenuNode> children = new ArrayList<>();
        for (SysPermission p : byParent.getOrDefault(parentId, List.of())) {
            MenuNode node = toNode(p);
            node.setChildren(buildChildren(p.getId(), byParent));
            children.add(node);
        }
        children.sort(Comparator.comparing(n -> n.getSort() == null ? 0 : n.getSort()));
        return children;
    }

    private MenuNode toNode(SysPermission p) {
        MenuNode node = new MenuNode();
        node.setCode(p.getPermCode());
        node.setName(p.getPermName());
        node.setPath(p.getPath());
        node.setIcon(p.getIcon());
        node.setSort(p.getSort());
        return node;
    }

    /** 供管理端列表使用 */
    public List<SysPermission> listAll() {
        return userMapper.selectAllPermissions();
    }
}
