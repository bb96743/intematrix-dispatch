package tech.intematrix.dispatch.part.mapper;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import tech.intematrix.dispatch.part.entity.PartStockLog;

import java.util.List;

@Mapper
public interface PartStockLogMapper extends BaseMapper<PartStockLog> {

    default List<PartStockLog> listByPart(Long partId, int limit) {
        return selectList(new LambdaQueryWrapper<PartStockLog>()
                .eq(PartStockLog::getPartId, partId)
                .orderByDesc(PartStockLog::getId)
                .last("LIMIT " + Math.max(1, Math.min(limit, 200))));
    }

    default List<PartStockLog> listAll(int limit) {
        return selectList(new LambdaQueryWrapper<PartStockLog>()
                .orderByDesc(PartStockLog::getId)
                .last("LIMIT " + Math.max(1, Math.min(limit, 500))));
    }
}
