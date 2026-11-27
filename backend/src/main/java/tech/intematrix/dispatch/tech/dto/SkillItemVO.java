package tech.intematrix.dispatch.tech.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

/** 师傅技能项。level 1~5，派工当前只按「是否具备」判断，等级用于展示与后续加权。 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class SkillItemVO {

    private String skillCode;

    private String skillName;

    private Integer level;
}
