package tech.intematrix.dispatch.system.dto;

import lombok.Data;

@Data
public class AdminUserQuery {

    private long pageNo = 1;
    private long pageSize = 10;

    /** 登录名、姓名、手机号模糊匹配 */
    private String keyword;

    /** 1 启用 / 0 停用，null 不限 */
    private Integer status;

    /** 只看某个角色下的账号 */
    private Long roleId;
}
