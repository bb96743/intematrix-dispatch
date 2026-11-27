package tech.intematrix.dispatch.tech.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;
import tech.intematrix.dispatch.tech.dto.TechnicianQuery;
import tech.intematrix.dispatch.tech.dto.TechnicianVO;
import tech.intematrix.dispatch.tech.entity.Technician;

import java.util.List;
import java.util.Map;

@Mapper
public interface TechnicianMapper extends BaseMapper<Technician> {

    @Select("SELECT * FROM technician WHERE user_id = #{userId} AND deleted = 0 LIMIT 1")
    Technician findByUserId(@Param("userId") Long userId);

    /**
     * 在手工单数增减（原子操作，避免并发派单时互相覆盖）
     */
    @Update("UPDATE technician SET current_orders = current_orders + #{delta} "
            + "WHERE id = #{id} AND current_orders + #{delta} >= 0")
    int changeLoad(@Param("id") Long id, @Param("delta") int delta);

    /** 列表分页：账号状态一并带出，便于识别已停用/离职的师傅。 */
    @Select("""
            <script>
            SELECT t.id, t.user_id AS userId, t.tech_no AS techNo, t.name, t.phone, t.city, t.district,
                   t.on_duty AS onDuty, t.score, t.current_orders AS currentOrders,
                   t.settle_mode AS settleMode, t.last_report_at AS lastReportAt,
                   u.status AS accountStatus
            FROM technician t
            LEFT JOIN sys_user u ON u.id = t.user_id
            WHERE t.deleted = 0
            <if test="q.city != null and q.city != ''">AND t.city = #{q.city}</if>
            <if test="q.district != null and q.district != ''">AND t.district = #{q.district}</if>
            <if test="q.onDuty != null">AND t.on_duty = #{q.onDuty}</if>
            <if test="q.accountStatus != null">AND u.status = #{q.accountStatus}</if>
            <if test="q.keyword != null and q.keyword != ''">
                AND (t.name LIKE CONCAT('%', #{q.keyword}, '%')
                     OR t.tech_no LIKE CONCAT('%', #{q.keyword}, '%')
                     OR t.phone LIKE CONCAT('%', #{q.keyword}, '%'))
            </if>
            <if test="q.skillCode != null and q.skillCode != ''">
                AND EXISTS (SELECT 1 FROM technician_skill s
                            WHERE s.technician_id = t.id AND s.skill_code = #{q.skillCode})
            </if>
            ORDER BY t.on_duty DESC, t.current_orders DESC, t.tech_no ASC
            </script>
            """)
    IPage<TechnicianVO> pageVO(IPage<TechnicianVO> page, @Param("q") TechnicianQuery q);

    @Select("SELECT DISTINCT city FROM technician WHERE deleted = 0 ORDER BY city ASC")
    List<String> listCities();

    @Select("SELECT DISTINCT city, district FROM technician WHERE deleted = 0 ORDER BY city ASC, district ASC")
    List<Map<String, Object>> listCityDistricts();

    /** 自动工号：取现有 T 开头工号的最大数字后缀 */
    @Select("SELECT IFNULL(MAX(CAST(SUBSTRING(tech_no, 2) AS UNSIGNED)), 0) FROM technician "
            + "WHERE tech_no REGEXP '^T[0-9]+$'")
    int maxTechNoSeq();
}
