package tech.intematrix.dispatch.settlement.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.Data;

import java.util.List;

@Data
public class GenerateRequest {

    @NotBlank(message = "请选择结算月份")
    @Pattern(regexp = "\\d{4}-(0[1-9]|1[0-2])", message = "月份格式应为 yyyy-MM")
    private String month;

    /** 指定师傅，为空则当月有完工单的师傅全部生成 */
    private List<Long> technicianIds;
}
