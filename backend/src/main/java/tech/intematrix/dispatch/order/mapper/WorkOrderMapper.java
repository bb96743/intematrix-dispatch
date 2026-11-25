package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.order.entity.WorkOrder;

@Mapper
public interface WorkOrderMapper extends BaseMapper<WorkOrder> {

    /**
     * 当天已用的最大工单序号（order_no 形如 WO + yyyyMMdd + 3 位流水）。
     * Redis 被清空或换实例后，序号必须能从这里续上，否则会撞唯一键。
     */
    @Select("""
            SELECT COALESCE(MAX(CAST(SUBSTRING(order_no, 11) AS UNSIGNED)), 0)
            FROM work_order
            WHERE order_no LIKE CONCAT('WO', #{day}, '%')
            """)
    int maxSeqOfDay(@Param("day") String day);
}
