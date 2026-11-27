package tech.intematrix.dispatch.settlement.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import tech.intematrix.dispatch.settlement.entity.Settlement;

@Mapper
public interface SettlementMapper extends BaseMapper<Settlement> {
}
