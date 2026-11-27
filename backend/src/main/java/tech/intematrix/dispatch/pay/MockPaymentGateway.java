package tech.intematrix.dispatch.pay;

import lombok.extern.slf4j.Slf4j;
import tech.intematrix.dispatch.order.entity.WorkOrder;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.concurrent.ThreadLocalRandom;

/**
 * 演示用收款网关：直接视为收款成功。
 * <p>
 * 由 {@link PaymentConfig} 在没有任何真实网关实现时注册，
 * 生产接入真实渠道后本类自动不生效，不需要改业务代码。
 */
@Slf4j
public class MockPaymentGateway implements PaymentGateway {

    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("yyyyMMddHHmmss");

    @Override
    public String channel() {
        return "MOCK";
    }

    @Override
    public PayResult createPayment(WorkOrder order, BigDecimal amount) {
        String payNo = "MOCK" + LocalDateTime.now().format(TS)
                + ThreadLocalRandom.current().nextInt(1000, 9999);
        log.info("模拟收款成功 order={} amount={} payNo={}", order.getOrderNo(), amount, payNo);
        return new PayResult(true, payNo, channel(), "模拟支付成功（演示环境）");
    }
}
