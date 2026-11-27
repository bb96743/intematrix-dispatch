package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 异常打卡审核
 */
@Data
public class CheckinAuditRequest {

    @NotNull(message = "请选择审核结果")
    private Boolean pass;

    /** 驳回时必填，用于向师傅说明补正要求 */
    private String remark;
}
