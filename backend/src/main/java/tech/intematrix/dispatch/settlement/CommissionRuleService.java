package tech.intematrix.dispatch.settlement;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import tech.intematrix.dispatch.order.entity.WorkOrder;
import tech.intematrix.dispatch.settlement.entity.CommissionRule;
import tech.intematrix.dispatch.settlement.mapper.CommissionRuleMapper;
import tech.intematrix.dispatch.system.ConfigService;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;

/**
 * 提成规则匹配。
 * <p>
 * 排序口径（定了就别随意改，对账靠它）：适用范围（指定师傅 > 城市 > 全部）
 * → 计算方式（按项目 > 按单）→ priority 降序 → 生效日期最新。
 * 只取第一条命中，不做规则叠加。
 */
@Service
@RequiredArgsConstructor
public class CommissionRuleService {

    /** 计费基数是否含材料费。默认含，口径变了改配置不改代码 */
    public static final String KEY_MATERIAL_IN_BASE = "settlement.material_in_base";

    private final CommissionRuleMapper ruleMapper;
    private final ConfigService configService;

    public record MatchResult(CommissionRule rule, BigDecimal baseAmount, BigDecimal commission) {

        public boolean matched() {
            return rule != null;
        }
    }

    /** 当月启用规则一次load完，逐单匹配不再查库 */
    public List<CommissionRule> activeRules() {
        return ruleMapper.selectList(new LambdaQueryWrapper<CommissionRule>()
                .eq(CommissionRule::getEnabled, 1)
                .orderByDesc(CommissionRule::getPriority));
    }

    /**
     * 计费基数。含材料费时按工单合计；历史数据 total_fee 为 0 的按 上门费+材料费 兜底。
     */
    public BigDecimal baseAmount(WorkOrder order) {
        BigDecimal door = nvl(order.getDoorFee());
        boolean includeMaterial = configService.getBoolean(KEY_MATERIAL_IN_BASE, true);
        if (!includeMaterial) {
            return scale(door);
        }
        BigDecimal total = nvl(order.getTotalFee());
        if (total.signum() <= 0) {
            total = door.add(nvl(order.getMaterialFee()));
        }
        return scale(total);
    }

    /** project_type 的拼接口径：产品类型 + 服务类型，如「净水器」+「安装」→「净水器安装」 */
    public static String projectOf(WorkOrder order) {
        String product = order.getProductType() == null ? "" : order.getProductType().trim();
        String service = order.getServiceType() == null ? "" : order.getServiceType().trim();
        return product + service;
    }

    public MatchResult match(WorkOrder order, List<CommissionRule> rules) {
        LocalDate finished = order.getFinishedAt() == null ? LocalDate.now() : order.getFinishedAt().toLocalDate();
        String project = projectOf(order);
        BigDecimal base = baseAmount(order);

        List<CommissionRule> effective = rules.stream()
                .filter(r -> inEffect(r, finished))
                .toList();

        // 按范围逐级尝试：指定师傅 > 城市 > 全部。
        // 必须先按范围分层再挑计算方式，否则全局的「项目规则」会压住师傅的专属规则；
        // 同时某一层没有可用规则时要落到下一层，不能因为配了一条不相关的专属规则就让人拿不到提成。
        for (String scope : new String[]{CommissionRule.SCOPE_TECH, CommissionRule.SCOPE_CITY, CommissionRule.SCOPE_ALL}) {
            List<CommissionRule> scoped = effective.stream()
                    .filter(r -> scopeHit(r, order.getCity(), order.getTechnicianId()))
                    .filter(r -> scope.equals(r.getScope()))
                    .toList();
            if (scoped.isEmpty()) {
                continue;
            }
            CommissionRule rule = pick(scoped.stream()
                    .filter(r -> CommissionRule.CALC_PER_ITEM.equals(r.getCalcMode()))
                    .filter(r -> r.getProjectType() != null && r.getProjectType().trim().equals(project))
                    .toList());
            if (rule == null) {
                rule = pick(scoped.stream()
                        .filter(r -> CommissionRule.CALC_PER_ORDER.equals(r.getCalcMode()))
                        .toList());
            }
            if (rule != null) {
                return new MatchResult(rule, base, calc(rule, base));
            }
        }
        return new MatchResult(null, base, BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP));
    }

    private BigDecimal calc(CommissionRule rule, BigDecimal base) {
        if (CommissionRule.AMOUNT_FIXED.equals(rule.getAmountMode())) {
            return scale(nvl(rule.getFixedAmount()));
        }
        BigDecimal rate = nvl(rule.getRate());
        return base.multiply(rate).setScale(2, RoundingMode.HALF_UP);
    }

    /** 同一范围内按 priority 降序、生效日期最新、id 最大 */
    private CommissionRule pick(List<CommissionRule> list) {
        return list.stream()
                .max(Comparator
                        .comparingInt((CommissionRule r) -> scopeWeight(r.getScope()))
                        .thenComparingInt(r -> r.getPriority() == null ? 0 : r.getPriority())
                        .thenComparing(r -> r.getEffectiveFrom() == null ? LocalDate.MIN : r.getEffectiveFrom())
                        .thenComparing(r -> r.getId() == null ? 0L : r.getId()))
                .orElse(null);
    }

    private boolean inEffect(CommissionRule rule, LocalDate date) {
        if (rule.getEffectiveFrom() != null && date.isBefore(rule.getEffectiveFrom())) {
            return false;
        }
        return rule.getEffectiveTo() == null || !date.isAfter(rule.getEffectiveTo());
    }

    private boolean scopeHit(CommissionRule rule, String city, Long techId) {
        String scope = rule.getScope();
        if (CommissionRule.SCOPE_ALL.equals(scope)) {
            return true;
        }
        if (CommissionRule.SCOPE_CITY.equals(scope)) {
            return city != null && city.equals(rule.getScopeValue());
        }
        if (CommissionRule.SCOPE_TECH.equals(scope)) {
            return techId != null && techId.toString().equals(rule.getScopeValue());
        }
        // 未知范围按不命中处理，别让脏数据把规则套到所有人头上
        return false;
    }

    private int scopeWeight(String scope) {
        if (CommissionRule.SCOPE_TECH.equals(scope)) {
            return 3;
        }
        if (CommissionRule.SCOPE_CITY.equals(scope)) {
            return 2;
        }
        return CommissionRule.SCOPE_ALL.equals(scope) ? 1 : 0;
    }

    private static BigDecimal nvl(BigDecimal v) {
        return v == null ? BigDecimal.ZERO : v;
    }

    private static BigDecimal scale(BigDecimal v) {
        return nvl(v).setScale(2, RoundingMode.HALF_UP);
    }
}
