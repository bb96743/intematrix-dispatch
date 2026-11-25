package tech.intematrix.dispatch.order;

import lombok.RequiredArgsConstructor;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;

import java.util.Set;
import java.util.stream.Collectors;

/**
 * 状态机守卫：状态白名单 + 业务证据校验。
 * 证据类校验（打卡、照片、签名、收费）由调用方通过 guard 传入，保证拦截点集中在服务层。
 */
public final class OrderStateMachine {

    private OrderStateMachine() {
    }

    public static void assertCanTransit(String fromCode, OrderStatus target) {
        OrderStatus from = OrderStatus.of(fromCode);
        if (!from.canTransitTo(target)) {
            throw new BizException(ErrorCode.STATUS_TRANSITION_ILLEGAL,
                    "工单当前状态为「" + from.getLabel() + "」，不能直接变更为「" + target.getLabel() + "」");
        }
    }

    /** 把当前状态允许的操作回给前端，用于按钮置灰 */
    public static Set<String> allowedNext(String fromCode) {
        OrderStatus from = OrderStatus.of(fromCode);
        return from.allowedTargets().stream().map(Enum::name).collect(Collectors.toSet());
    }
}
