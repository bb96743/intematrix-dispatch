package tech.intematrix.dispatch.tech.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

/** 城市及其已有区域，供筛选与表单联想。 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class CityOptionVO {

    private String city;

    private List<String> districts;
}
