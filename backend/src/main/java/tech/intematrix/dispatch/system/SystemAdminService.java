package tech.intematrix.dispatch.system;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.common.PageResult;
import tech.intematrix.dispatch.security.SecurityUtils;
import tech.intematrix.dispatch.system.dto.AdminUserQuery;
import tech.intematrix.dispatch.system.dto.AdminUserRoleRow;
import tech.intematrix.dispatch.system.dto.AdminUserSaveRequest;
import tech.intematrix.dispatch.system.dto.AdminUserVO;
import tech.intematrix.dispatch.system.dto.ConfigItemVO;
import tech.intematrix.dispatch.system.dto.ConfigSaveRequest;
import tech.intematrix.dispatch.system.dto.PasswordResetRequest;
import tech.intematrix.dispatch.system.dto.PermissionNodeVO;
import tech.intematrix.dispatch.system.dto.RoleSaveRequest;
import tech.intematrix.dispatch.system.dto.RoleVO;
import tech.intematrix.dispatch.system.entity.SysConfig;
import tech.intematrix.dispatch.system.entity.SysPermission;
import tech.intematrix.dispatch.system.entity.SysRole;
import tech.intematrix.dispatch.system.entity.SysRolePermission;
import tech.intematrix.dispatch.system.entity.SysUser;
import tech.intematrix.dispatch.system.entity.SysUserRole;
import tech.intematrix.dispatch.system.mapper.SysConfigMapper;
import tech.intematrix.dispatch.system.mapper.SysRoleMapper;
import tech.intematrix.dispatch.system.mapper.SysRolePermissionMapper;
import tech.intematrix.dispatch.system.mapper.SysUserMapper;
import tech.intematrix.dispatch.system.mapper.SysUserRoleMapper;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

/**
 * 后台账号与角色权限维护。
 * <p>
 * 安全约束：
 * 1. 登录名即账号标识，创建后不可修改（token 与审计日志都按它对齐）；
 * 2. 不提供账号删除，离职用「停用」，保留工单/结算上的操作人轨迹；
 * 3. 不允许停用自己、不允许移除自己最后一个超级管理员角色，避免把自己锁在系统外；
 * 4. 超级管理员角色默认拥有全部权限，不接受单独裁剪。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class SystemAdminService {

    static final String DEFAULT_PASSWORD = "Admin@123";
    private static final String USER_TYPE_ADMIN = "ADMIN";
    private static final String SUPER_ADMIN = "SUPER_ADMIN";
    private static final String TECH_ROLE = "TECH";

    private final SysUserMapper userMapper;
    private final SysRoleMapper roleMapper;
    private final SysUserRoleMapper userRoleMapper;
    private final SysRolePermissionMapper rolePermissionMapper;
    private final SysConfigMapper configMapper;
    private final PasswordEncoder passwordEncoder;
    private final PermissionService permissionService;

    // ------------------------------------------------------------ 账号

    public PageResult<AdminUserVO> pageUsers(AdminUserQuery q) {
        long pageNo = Math.max(1, q.getPageNo());
        long pageSize = q.getPageSize() <= 0 ? 10 : Math.min(q.getPageSize(), 100);

        String keyword = q.getKeyword() == null ? null : q.getKeyword().trim();
        LambdaQueryWrapper<SysUser> w = new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getUserType, USER_TYPE_ADMIN)
                .eq(SysUser::getDeleted, 0)
                .eq(q.getStatus() != null, SysUser::getStatus, q.getStatus())
                .and(keyword != null && !keyword.isEmpty(), x -> x
                        .like(SysUser::getUsername, keyword).or()
                        .like(SysUser::getRealName, keyword).or()
                        .like(SysUser::getPhone, keyword))
                .inSql(q.getRoleId() != null, SysUser::getId,
                        "SELECT user_id FROM sys_user_role WHERE role_id = " + q.getRoleId())
                .orderByDesc(SysUser::getId);

        IPage<SysUser> page = userMapper.selectPage(new Page<>(pageNo, pageSize), w);
        List<AdminUserVO> records = toUserVOs(page.getRecords());
        return PageResult.of(records, page.getTotal(), pageNo, pageSize);
    }

    @Transactional
    public AdminUserVO createUser(AdminUserSaveRequest req) {
        String username = req.getUsername() == null ? "" : req.getUsername().trim();
        if (username.isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请填写登录名");
        }
        Long exists = userMapper.selectCount(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getUsername, username));
        if (exists != null && exists > 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "登录名 " + username + " 已被占用");
        }
        List<SysRole> roles = requireRoles(req.getRoleIds());

        String rawPassword = req.getPassword() == null || req.getPassword().isBlank()
                ? DEFAULT_PASSWORD : req.getPassword();

        SysUser user = new SysUser();
        user.setUsername(username);
        user.setPassword(passwordEncoder.encode(rawPassword));
        user.setRealName(req.getRealName().trim());
        user.setPhone(blankToNull(req.getPhone()));
        user.setUserType(USER_TYPE_ADMIN);
        user.setStatus(req.getStatus() == null ? 1 : req.getStatus());
        user.setDeleted(0);
        userMapper.insert(user);

        replaceUserRoles(user.getId(), roles);
        log.info("新增后台账号 username={} roles={}", username,
                roles.stream().map(SysRole::getRoleCode).toList());
        return toUserVO(userMapper.selectById(user.getId()));
    }

    @Transactional
    public AdminUserVO updateUser(Long id, AdminUserSaveRequest req) {
        SysUser user = getAdminUser(id);
        List<SysRole> roles = requireRoles(req.getRoleIds());
        int status = req.getStatus() == null
                ? (user.getStatus() == null ? 1 : user.getStatus())
                : req.getStatus();

        boolean self = Objects.equals(id, SecurityUtils.currentUserId());
        if (self && status != 1) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "不能停用当前登录的账号");
        }
        boolean keepSuper = roles.stream().anyMatch(r -> SUPER_ADMIN.equals(r.getRoleCode()));
        if (isLastSuperAdmin(id) && (status != 1 || !keepSuper)) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "该账号是最后一个可用的超级管理员，不能停用或移除其超级管理员角色");
        }

        userMapper.update(null, new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, id)
                .set(SysUser::getRealName, req.getRealName().trim())
                .set(SysUser::getPhone, blankToNull(req.getPhone()))
                .set(SysUser::getStatus, status));

        replaceUserRoles(id, roles);
        permissionService.evict(id);
        log.info("修改后台账号 id={} status={} roles={}", id, status,
                roles.stream().map(SysRole::getRoleCode).toList());
        return toUserVO(userMapper.selectById(id));
    }

    @Transactional
    public AdminUserVO toggleStatus(Long id, Integer status) {
        if (status == null || (status != 0 && status != 1)) {
            throw new BizException(ErrorCode.PARAM_INVALID, "状态只能是 0 或 1");
        }
        SysUser user = getAdminUser(id);
        if (Objects.equals(id, SecurityUtils.currentUserId()) && status == 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "不能停用当前登录的账号");
        }
        if (status == 0 && isLastSuperAdmin(id)) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "该账号是最后一个可用的超级管理员，不能停用");
        }
        userMapper.update(null, new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, id)
                .set(SysUser::getStatus, status));
        permissionService.evict(id);
        user.setStatus(status);
        log.info("后台账号 id={} 状态改为 {}", id, status);
        return toUserVO(user);
    }

    public void resetPassword(Long id, PasswordResetRequest req) {
        getAdminUser(id);
        String raw = req == null || req.getPassword() == null || req.getPassword().isBlank()
                ? DEFAULT_PASSWORD : req.getPassword();
        userMapper.update(null, new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, id)
                .set(SysUser::getPassword, passwordEncoder.encode(raw)));
        log.info("重置后台账号密码 id={}", id);
    }

    // ------------------------------------------------------------ 角色

    public List<RoleVO> roles() {
        return roleMapper.selectRoleList();
    }

    @Transactional
    public RoleVO createRole(RoleSaveRequest req) {
        String code = req.getRoleCode() == null ? "" : req.getRoleCode().trim();
        if (code.isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请填写角色编码");
        }
        Long exists = roleMapper.selectCount(new LambdaQueryWrapper<SysRole>()
                .eq(SysRole::getRoleCode, code));
        if (exists != null && exists > 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "角色编码 " + code + " 已存在");
        }
        SysRole role = new SysRole();
        role.setRoleCode(code);
        role.setRoleName(req.getRoleName().trim());
        role.setRemark(blankToNull(req.getRemark()));
        role.setDeleted(0);
        roleMapper.insert(role);
        log.info("新增角色 code={}", code);
        return getRoleVO(role.getId());
    }

    public RoleVO updateRole(Long id, RoleSaveRequest req) {
        SysRole role = getRole(id);
        roleMapper.update(null, new LambdaUpdateWrapper<SysRole>()
                .eq(SysRole::getId, id)
                .set(SysRole::getRoleName, req.getRoleName().trim())
                .set(SysRole::getRemark, blankToNull(req.getRemark())));
        role.setRoleName(req.getRoleName().trim());
        role.setRemark(blankToNull(req.getRemark()));
        log.info("修改角色 id={} code={}", id, role.getRoleCode());
        return getRoleVO(id);
    }

    @Transactional
    public void deleteRole(Long id) {
        SysRole role = getRole(id);
        if (SUPER_ADMIN.equals(role.getRoleCode()) || TECH_ROLE.equals(role.getRoleCode())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "内置角色不允许删除");
        }
        Long bound = userRoleMapper.selectCount(new LambdaQueryWrapper<SysUserRole>()
                .eq(SysUserRole::getRoleId, id));
        if (bound != null && bound > 0) {
            throw new BizException(ErrorCode.OPERATION_DENIED,
                    "该角色下还有 " + bound + " 个账号，请先调整这些账号的角色");
        }
        rolePermissionMapper.delete(new LambdaQueryWrapper<SysRolePermission>()
                .eq(SysRolePermission::getRoleId, id));
        roleMapper.hardDelete(id);
        log.info("删除角色 id={} code={}", id, role.getRoleCode());
    }

    public List<Long> rolePermissionIds(Long roleId) {
        getRole(roleId);
        return rolePermissionMapper.selectList(new LambdaQueryWrapper<SysRolePermission>()
                        .eq(SysRolePermission::getRoleId, roleId))
                .stream().map(SysRolePermission::getPermissionId).toList();
    }

    @Transactional
    public void saveRolePermissions(Long roleId, List<Long> permissionIds) {
        SysRole role = getRole(roleId);
        if (SUPER_ADMIN.equals(role.getRoleCode())) {
            throw new BizException(ErrorCode.OPERATION_DENIED, "超级管理员默认拥有全部权限，无需单独配置");
        }
        List<Long> ids = permissionIds == null ? List.of() : permissionIds.stream().distinct().toList();
        if (!ids.isEmpty()) {
            List<SysPermission> found = userMapper.selectAllPermissions().stream()
                    .filter(p -> ids.contains(p.getId())).toList();
            if (found.size() != ids.size()) {
                throw new BizException(ErrorCode.PARAM_INVALID, "存在无效的权限项，请刷新后重试");
            }
        }

        rolePermissionMapper.delete(new LambdaQueryWrapper<SysRolePermission>()
                .eq(SysRolePermission::getRoleId, roleId));
        for (Long permId : ids) {
            SysRolePermission rp = new SysRolePermission();
            rp.setRoleId(roleId);
            rp.setPermissionId(permId);
            rolePermissionMapper.insert(rp);
        }

        // 权限缓存按用户维度存在 Redis，改角色后必须逐个清掉，否则最长要等 10 分钟
        List<SysUserRole> binds = userRoleMapper.selectList(new LambdaQueryWrapper<SysUserRole>()
                .eq(SysUserRole::getRoleId, roleId));
        binds.forEach(b -> permissionService.evict(b.getUserId()));
        log.info("角色 {} 权限更新为 {} 项，影响 {} 个账号", role.getRoleCode(), ids.size(), binds.size());
    }

    public List<PermissionNodeVO> permissionTree() {
        List<SysPermission> all = userMapper.selectAllPermissions();
        Map<Long, List<SysPermission>> byParent = all.stream()
                .collect(Collectors.groupingBy(p -> p.getParentId() == null ? 0L : p.getParentId()));
        return buildNodes(byParent.getOrDefault(0L, List.of()), byParent);
    }

    private List<PermissionNodeVO> buildNodes(List<SysPermission> nodes,
                                              Map<Long, List<SysPermission>> byParent) {
        List<PermissionNodeVO> out = new ArrayList<>();
        for (SysPermission p : nodes) {
            PermissionNodeVO vo = new PermissionNodeVO();
            vo.setId(p.getId());
            vo.setParentId(p.getParentId());
            vo.setPermCode(p.getPermCode());
            vo.setPermName(p.getPermName());
            vo.setPermType(p.getPermType());
            vo.setPath(p.getPath());
            vo.setIcon(p.getIcon());
            vo.setSort(p.getSort());
            List<PermissionNodeVO> children = buildNodes(byParent.getOrDefault(p.getId(), List.of()), byParent);
            if (!children.isEmpty()) {
                vo.setChildren(children);
            }
            out.add(vo);
        }
        out.sort(Comparator.comparing(n -> n.getSort() == null ? 0 : n.getSort()));
        return out;
    }

    // ------------------------------------------------------------ 系统配置

    public List<ConfigItemVO> configs() {
        return configMapper.selectList(new LambdaQueryWrapper<SysConfig>()
                        .orderByAsc(SysConfig::getId))
                .stream().map(c -> {
                    ConfigItemVO vo = new ConfigItemVO();
                    vo.setId(c.getId());
                    vo.setConfigKey(c.getConfigKey());
                    vo.setConfigValue(c.getConfigValue());
                    vo.setRemark(c.getRemark());
                    vo.setUpdatedAt(c.getUpdatedAt());
                    return vo;
                }).toList();
    }

    @Transactional
    public void saveConfigs(List<ConfigSaveRequest> items) {
        if (items == null || items.isEmpty()) {
            return;
        }
        Long operator = SecurityUtils.currentUserId();
        for (ConfigSaveRequest item : items) {
            if (item.getConfigKey() == null || item.getConfigKey().isBlank()) {
                throw new BizException(ErrorCode.PARAM_INVALID, "配置项不能为空");
            }
            SysConfig config = configMapper.selectOne(new LambdaQueryWrapper<SysConfig>()
                    .eq(SysConfig::getConfigKey, item.getConfigKey()).last("LIMIT 1"));
            if (config == null) {
                throw new BizException(ErrorCode.NOT_FOUND, "配置项 " + item.getConfigKey() + " 不存在");
            }
            String old = config.getConfigValue();
            if (Objects.equals(old, item.getConfigValue())) {
                continue;
            }
            config.setConfigValue(item.getConfigValue());
            config.setUpdatedBy(operator);
            config.setUpdatedAt(LocalDateTime.now());
            configMapper.updateById(config);
            log.info("配置 {} 由 {} 改为 {}", item.getConfigKey(), old, item.getConfigValue());
        }
    }

    // ------------------------------------------------------------ 内部

    private SysUser getAdminUser(Long id) {
        SysUser user = userMapper.selectById(id);
        if (user == null || !Integer.valueOf(0).equals(user.getDeleted())
                || !USER_TYPE_ADMIN.equals(user.getUserType())) {
            throw new BizException(ErrorCode.NOT_FOUND, "账号不存在");
        }
        return user;
    }

    private SysRole getRole(Long id) {
        SysRole role = roleMapper.selectById(id);
        if (role == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "角色不存在");
        }
        return role;
    }

    private RoleVO getRoleVO(Long id) {
        return roleMapper.selectRoleList().stream()
                .filter(r -> Objects.equals(r.getId(), id))
                .findFirst()
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "角色不存在"));
    }

    private List<SysRole> requireRoles(List<Long> roleIds) {
        if (roleIds == null || roleIds.isEmpty()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "请至少选择一个角色");
        }
        List<SysRole> roles = roleMapper.selectBatchIds(roleIds.stream().distinct().toList());
        if (roles.size() != roleIds.stream().distinct().count()) {
            throw new BizException(ErrorCode.PARAM_INVALID, "存在无效的角色，请刷新后重试");
        }
        return roles;
    }

    private void replaceUserRoles(Long userId, List<SysRole> roles) {
        userRoleMapper.delete(new LambdaQueryWrapper<SysUserRole>()
                .eq(SysUserRole::getUserId, userId));
        for (SysRole role : roles) {
            SysUserRole ur = new SysUserRole();
            ur.setUserId(userId);
            ur.setRoleId(role.getId());
            userRoleMapper.insert(ur);
        }
    }

    /** 是否系统里最后一个「启用中的超级管理员」，用于阻止把自己锁死 */
    private boolean isLastSuperAdmin(Long userId) {
        SysRole superRole = roleMapper.selectOne(new LambdaQueryWrapper<SysRole>()
                .eq(SysRole::getRoleCode, SUPER_ADMIN).last("LIMIT 1"));
        if (superRole == null) {
            return false;
        }
        Long mine = userRoleMapper.selectCount(new LambdaQueryWrapper<SysUserRole>()
                .eq(SysUserRole::getUserId, userId)
                .eq(SysUserRole::getRoleId, superRole.getId()));
        if (mine == null || mine == 0) {
            return false;
        }
        Long others = userMapper.selectCount(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getUserType, USER_TYPE_ADMIN)
                .eq(SysUser::getStatus, 1)
                .eq(SysUser::getDeleted, 0)
                .ne(SysUser::getId, userId)
                .inSql(SysUser::getId,
                        "SELECT user_id FROM sys_user_role WHERE role_id = " + superRole.getId()));
        return others == null || others == 0;
    }

    private List<AdminUserVO> toUserVOs(List<SysUser> users) {
        if (users.isEmpty()) {
            return List.of();
        }
        Map<Long, List<AdminUserRoleRow>> byUser = roleMapper
                .selectRolesByUserIds(users.stream().map(SysUser::getId).toList())
                .stream().collect(Collectors.groupingBy(AdminUserRoleRow::getUserId,
                        LinkedHashMap::new, Collectors.toList()));
        return users.stream().map(u -> {
            AdminUserVO vo = toBaseVO(u);
            vo.setRoles(byUser.getOrDefault(u.getId(), List.of()));
            return vo;
        }).toList();
    }

    private AdminUserVO toUserVO(SysUser u) {
        AdminUserVO vo = toBaseVO(u);
        vo.setRoles(roleMapper.selectRolesByUserIds(List.of(u.getId())));
        return vo;
    }

    private AdminUserVO toBaseVO(SysUser u) {
        AdminUserVO vo = new AdminUserVO();
        vo.setId(u.getId());
        vo.setUsername(u.getUsername());
        vo.setRealName(u.getRealName());
        vo.setPhone(u.getPhone());
        vo.setUserType(u.getUserType());
        vo.setStatus(u.getStatus());
        vo.setLastLoginAt(u.getLastLoginAt());
        vo.setCreatedAt(u.getCreatedAt());
        return vo;
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.trim();
    }
}
