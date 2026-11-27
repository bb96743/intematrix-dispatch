package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.order.entity.WorkOrder;

import java.util.List;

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

    /** 停机恢复/历史数据补偿：找出已完工但还没有回访任务的工单。 */
    @Select("""
            SELECT o.*
            FROM work_order o
            LEFT JOIN revisit r ON r.order_id = o.id
            WHERE o.deleted = 0 AND o.status = 'COMPLETED'
              AND o.finished_at IS NOT NULL AND o.technician_id IS NOT NULL
              AND r.id IS NULL
            ORDER BY o.finished_at ASC
            LIMIT 500
            """)
    List<WorkOrder> listCompletedWithoutRevisit();
}
