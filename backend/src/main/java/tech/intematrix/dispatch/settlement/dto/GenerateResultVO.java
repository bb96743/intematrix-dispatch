package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.util.ArrayList;
import java.util.List;

/**
 * 生成结果：新建/重算的进 generated，已确认或低于门槛的进 skipped，
 * 让后台能一句话说清"这次点了以后到底发生了什么"。
 */
@Data
public class GenerateResultVO {

    private String month;
    private List<SettlementVO> generated = new ArrayList<>();
    private List<PreviewVO.Skipped> skipped = new ArrayList<>();
}
