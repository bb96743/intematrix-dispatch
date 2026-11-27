package tech.intematrix.dispatch.system.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.system.dto.AdminUserRoleRow;
import tech.intematrix.dispatch.system.dto.RoleVO;
import tech.intematrix.dispatch.system.entity.SysRole;

import java.util.List;

@Mapper
public interface SysRoleMapper extends BaseMapper<SysRole> {

    /** 角色列表带账号数与权限数，避免前端再逐个查 */
    @Select("""
            SELECT r.id, r.role_code, r.role_name, r.remark,
                   (SELECT COUNT(*) FROM sys_user_role ur
                      JOIN sys_user u ON u.id = ur.user_id AND u.deleted = 0
                     WHERE ur.role_id = r.id) AS user_count,
                   (SELECT COUNT(*) FROM sys_role_permission rp
                     WHERE rp.role_id = r.id) AS perm_count
              FROM sys_role r
             WHERE r.deleted = 0
             ORDER BY r.id
            """)
    List<RoleVO> selectRoleList();

    /** 一次取回当前页账号的角色，避免 N+1 */
    @Select("""
            <script>
            SELECT ur.user_id AS userId, r.id AS roleId, r.role_code AS roleCode, r.role_name AS roleName
              FROM sys_user_role ur
              JOIN sys_role r ON r.id = ur.role_id AND r.deleted = 0
             WHERE ur.user_id IN
             <foreach collection="userIds" item="id" open="(" separator="," close=")">#{id}</foreach>
             ORDER BY r.id
            </script>
            """)
    List<AdminUserRoleRow> selectRolesByUserIds(@Param("userIds") List<Long> userIds);

    /**
     * 物理删除。角色编码有唯一索引，软删除会让同一编码无法再次使用；
     * 角色本身也没有审计价值，真正的操作痕迹在账号与工单上。
     */
    @Delete("DELETE FROM sys_role WHERE id = #{id}")
    int hardDelete(@Param("id") Long id);
}
