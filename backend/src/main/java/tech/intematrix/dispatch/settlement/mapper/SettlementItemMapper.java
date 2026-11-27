package tech.intematrix.dispatch.settlement.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import tech.intematrix.dispatch.settlement.entity.SettlementItem;

@Mapper
public interface SettlementItemMapper extends BaseMapper<SettlementItem> {
}
