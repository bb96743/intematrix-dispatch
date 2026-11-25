package tech.intematrix.dispatch.order.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;

/**
 * 收费登记。上门费、材料费分列，便于后续对账与提成计算。
 */
@Data
public class ChargeRequest {

    @NotNull(message = "请填写上门费")
    private BigDecimal doorFee;

    @NotNull(message = "请填写材料费")
    private BigDecimal materialFee;

    /** SCAN 扫码 / CASH 现金 */
    @NotNull(message = "请选择收款方式")
    private String payMethod;

    /** 现金收款时记录收款人 */
    private String cashReceiver;

    private String remark;
}
