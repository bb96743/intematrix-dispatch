package tech.intematrix.dispatch.tech.dto;

import lombok.Data;

import java.util.List;

/** 师傅管理页的字典：技能、城市区域、结算方式。 */
@Data
public class TechnicianOptionsVO {

    private List<SkillItemVO> skills;

    private List<CityOptionVO> cities;

    private List<String> settleModes;
}
