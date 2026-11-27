package tech.intematrix.dispatch.order;

import lombok.Getter;

import java.util.Map;
import java.util.Set;

/**
 * 工单七态状态机。
 * 主链：待派 → 已派 → 已接单 → 已出发 → 服务中 → 已完成 → 已回访
 * 旁路：待派/已派/已接单 可取消（CANCELLED），不影响七态主链
 * 任何不在白名单内的跳转一律拒绝。
 */
@Getter
public enum OrderStatus {

    WAIT_DISPATCH("待派"),
    DISPATCHED("已派"),
    ACCEPTED("已接单"),
    ON_THE_WAY("已出发"),
    IN_SERVICE("服务中"),
    COMPLETED("已完成"),
    REVISITED("已回访"),
    CANCELLED("已取消");

    private final String label;

    OrderStatus(String label) {
        this.label = label;
    }

    /** 白名单：key 可流转到 value 集合 */
    private static final Map<OrderStatus, Set<OrderStatus>> TRANSITIONS = Map.of(
            WAIT_DISPATCH, Set.of(DISPATCHED, CANCELLED),
            DISPATCHED, Set.of(ACCEPTED, WAIT_DISPATCH, CANCELLED),
            ACCEPTED, Set.of(ON_THE_WAY, WAIT_DISPATCH, CANCELLED),
            ON_THE_WAY, Set.of(IN_SERVICE),
            IN_SERVICE, Set.of(COMPLETED),
            COMPLETED, Set.of(REVISITED),
            REVISITED, Set.of(),
            CANCELLED, Set.of()
    );

    public boolean canTransitTo(OrderStatus target) {
        return TRANSITIONS.getOrDefault(this, Set.of()).contains(target);
    }

    /** 当前状态允许流转到的目标集合（前端用于按钮控制） */
    public Set<OrderStatus> allowedTargets() {
        return TRANSITIONS.getOrDefault(this, Set.of());
    }

    public static OrderStatus of(String code) {
        for (OrderStatus s : values()) {
            if (s.name().equals(code)) {
                return s;
            }
        }
        throw new IllegalArgumentException("未知工单状态: " + code);
    }
}
