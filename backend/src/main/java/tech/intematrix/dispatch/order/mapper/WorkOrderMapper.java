package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import tech.intematrix.dispatch.order.entity.WorkOrder;

@Mapper
public interface WorkOrderMapper extends BaseMapper<WorkOrder> {
}
