package tech.intematrix.dispatch.tech.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.tech.entity.TechnicianSkill;

import java.util.List;

@Mapper
public interface TechnicianSkillMapper extends BaseMapper<TechnicianSkill> {

    @Select("""
            <script>
            SELECT technician_id AS technicianId, skill_code AS skillCode,
                   skill_name AS skillName, level
            FROM technician_skill
            WHERE technician_id IN
            <foreach collection="techIds" item="id" open="(" separator="," close=")">#{id}</foreach>
            </script>
            """)
    List<TechnicianSkill> listByTechIds(@Param("techIds") List<Long> techIds);
}
