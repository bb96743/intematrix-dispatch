package tech.intematrix.dispatch.tech.dto;

import lombok.Data;

@Data
public class TechnicianQuery {

    private long pageNo = 1;

    private long pageSize = 10;

    private String city;

    private String district;

    /** 1 在岗 / 0 休息，null 不限 */
    private Integer onDuty;

    /** 姓名、工号、手机号模糊匹配 */
    private String keyword;

    private String skillCode;

    /** 1 只看启用账号 / 0 只看停用，null 不限 */
    private Integer accountStatus;
}
