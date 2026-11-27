package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.util.List;

@Data
public class SettlementDetailVO {

    private SettlementVO settlement;
    private List<SettlementItemVO> items;
}
