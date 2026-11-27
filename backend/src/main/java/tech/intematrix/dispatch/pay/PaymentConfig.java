package tech.intematrix.dispatch.pay;

import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 收款网关装配：没有真实实现时才注册 Mock。
 */
@Configuration
public class PaymentConfig {

    @Bean
    @ConditionalOnMissingBean(PaymentGateway.class)
    public PaymentGateway mockPaymentGateway() {
        return new MockPaymentGateway();
    }
}
