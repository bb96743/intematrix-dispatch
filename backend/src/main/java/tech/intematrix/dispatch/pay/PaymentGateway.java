package tech.intematrix.dispatch.pay;

import tech.intematrix.dispatch.order.entity.WorkOrder;

import java.math.BigDecimal;

/**
 * 收款网关抽象。
 * <p>
 * 真实接入微信/支付宝需要商户号、证书与回调验签，属于资质依赖项。
 * 这里只定义契约，默认注入 {@link MockPaymentGateway}；
 * 接入真实渠道时实现本接口并替换 Bean 即可，业务层不需要改动。
 */
public interface PaymentGateway {

    /** 渠道标识，落到 order_charge.pay_channel */
    String channel();

    /**
     * 发起收款。
     * <p>
     * 真实实现应返回预支付参数（二维码串 / 小程序支付参数），由客户端调起支付；
     * 支付结果以异步回调为准，不能以前端返回值作为收款成功的依据。
     */
    PayResult createPayment(WorkOrder order, BigDecimal amount);

    record PayResult(boolean paid, String payNo, String payChannel, String message) {
    }
}
