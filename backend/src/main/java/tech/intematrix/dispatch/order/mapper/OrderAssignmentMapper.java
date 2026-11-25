package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import tech.intematrix.dispatch.order.entity.OrderAssignment;

import java.util.List;

@Mapper
public interface OrderAssignmentMapper extends BaseMapper<OrderAssignment> {

    default List<OrderAssignment> listByOrder(Long orderId) {
        return selectList(new LambdaQueryWrapper<OrderAssignment>()
                .eq(OrderAssignment::getOrderId, orderId)
                .orderByAsc(OrderAssignment::getCreatedAt));
    }
}
