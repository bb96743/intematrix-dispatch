package tech.intematrix.dispatch.tech.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;
import tech.intematrix.dispatch.tech.entity.Technician;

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
}
