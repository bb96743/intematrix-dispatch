package tech.intematrix.dispatch.part.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;
import tech.intematrix.dispatch.part.entity.Part;

@Mapper
public interface PartMapper extends BaseMapper<Part> {

    /**
     * 原子出库：{@code stock >= qty} 写在 WHERE 里，由数据库保证不超发。
     * 影响行数为 0 即库存不足，调用方据此抛业务异常，不用先查后改。
     */
    @Update("UPDATE part SET stock = stock - #{qty}, version = version + 1 "
            + "WHERE id = #{id} AND deleted = 0 AND stock >= #{qty}")
    int deduct(@Param("id") Long id, @Param("qty") int qty);

    /** 原子入库，返回变更后的库存 */
    @Update("UPDATE part SET stock = stock + #{qty}, version = version + 1 "
            + "WHERE id = #{id} AND deleted = 0")
    int addStock(@Param("id") Long id, @Param("qty") int qty);

    @Select("SELECT COUNT(*) FROM part WHERE deleted = 0 AND stock <= safety_stock")
    int countLowStock();

    @Select("SELECT IFNULL(SUM(stock * price), 0) FROM part WHERE deleted = 0")
    java.math.BigDecimal totalStockValue();
}
