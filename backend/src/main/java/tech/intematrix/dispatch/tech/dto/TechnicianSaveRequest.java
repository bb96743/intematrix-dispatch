package tech.intematrix.dispatch.tech.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/**
 * 新增/修改师傅。工号只在新增时生效，修改时后端忽略（工号即登录名，不允许变更）。
 */
@Data
public class TechnicianSaveRequest {

    /** 留空则按 T + 3 位序号自动生成 */
    @Pattern(regexp = "^[A-Za-z0-9-]{2,20}$", message = "工号只能是 2~20 位字母、数字或短横线")
    private String techNo;

    @NotBlank(message = "请填写姓名")
    @Size(max = 64, message = "姓名过长")
    private String name;

    @NotBlank(message = "请填写手机号")
    @Pattern(regexp = "^1[3-9]\\d{9}$", message = "手机号格式不正确")
    private String phone;

    @NotBlank(message = "请选择城市")
    @Size(max = 32, message = "城市名过长")
    private String city;

    @NotBlank(message = "请填写区域")
    @Size(max = 32, message = "区域名过长")
    private String district;

    @Min(value = 0, message = "在岗状态不合法")
    @Max(value = 1, message = "在岗状态不合法")
    private Integer onDuty;

    /** MONTHLY / WEEKLY / PER_ORDER，为空默认 MONTHLY */
    private String settleMode;

    /** 技能编码，重复项自动去重 */
    private List<String> skillCodes;

    /** 新增时的初始密码，留空用 Tech@123 */
    @Pattern(regexp = "^$|^(?=.*[A-Za-z])(?=.*\\d)(?=.{8,32}$).*$", message = "密码需 8-32 位且同时包含字母和数字")
    private String password;

    /** 修改时可选：1 启用账号 0 停用账号，null 不变 */
    @Min(value = 0, message = "账号状态不合法")
    @Max(value = 1, message = "账号状态不合法")
    private Integer accountStatus;
}
