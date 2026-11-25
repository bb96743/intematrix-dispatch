package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.order.entity.OrderCharge;

@Mapper
public interface OrderChargeMapper extends BaseMapper<OrderCharge> {

    @Select("SELECT * FROM order_charge WHERE order_id = #{orderId} LIMIT 1")
    OrderCharge findByOrder(@Param("orderId") Long orderId);
}
