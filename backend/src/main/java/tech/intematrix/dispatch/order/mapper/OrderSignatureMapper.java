package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.order.entity.OrderSignature;

@Mapper
public interface OrderSignatureMapper extends BaseMapper<OrderSignature> {

    @Select("SELECT * FROM order_signature WHERE order_id = #{orderId} LIMIT 1")
    OrderSignature findByOrder(@Param("orderId") Long orderId);
}
