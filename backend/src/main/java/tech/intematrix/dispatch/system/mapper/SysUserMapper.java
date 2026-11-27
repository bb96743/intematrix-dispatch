package tech.intematrix.dispatch.system.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.system.entity.SysPermission;
import tech.intematrix.dispatch.system.entity.SysUser;

import java.util.List;

@Mapper
public interface SysUserMapper extends BaseMapper<SysUser> {

    @Select("SELECT * FROM sys_user WHERE username = #{username} AND deleted = 0 LIMIT 1")
    SysUser findByUsername(@Param("username") String username);

    @Select("""
            SELECT r.role_code FROM sys_role r
            JOIN sys_user_role ur ON ur.role_id = r.id
            WHERE ur.user_id = #{userId} AND r.deleted = 0
            """)
    List<String> selectRoleCodes(@Param("userId") Long userId);

    @Select("""
            SELECT DISTINCT p.perm_code FROM sys_permission p
            JOIN sys_role_permission rp ON rp.permission_id = p.id
            JOIN sys_user_role ur ON ur.role_id = rp.role_id
            WHERE ur.user_id = #{userId} AND p.deleted = 0
            """)
    List<String> selectPermissionCodes(@Param("userId") Long userId);

    /** 菜单树只取 DIR/MENU，按钮权限不进菜单 */
    @Select("""
            SELECT DISTINCT p.* FROM sys_permission p
            JOIN sys_role_permission rp ON rp.permission_id = p.id
            JOIN sys_user_role ur ON ur.role_id = rp.role_id
            WHERE ur.user_id = #{userId} AND p.deleted = 0 AND p.perm_type IN ('DIR','MENU')
            ORDER BY p.sort ASC
            """)
    List<SysPermission> selectMenus(@Param("userId") Long userId);

    @Select("SELECT * FROM sys_permission WHERE deleted = 0 ORDER BY parent_id, sort")
    List<SysPermission> selectAllPermissions();
}
