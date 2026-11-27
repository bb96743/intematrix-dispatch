package tech.intematrix.dispatch.settlement;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.settlement.dto.RuleSaveRequest;
import tech.intematrix.dispatch.settlement.dto.RuleVO;
import tech.intematrix.dispatch.settlement.entity.CommissionRule;
import tech.intematrix.dispatch.settlement.mapper.CommissionRuleMapper;
import tech.intematrix.dispatch.tech.entity.Technician;
import tech.intematrix.dispatch.tech.mapper.TechnicianMapper;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

/**
 * 提成规则的查询与维护。规则本身很少改，但改错了影响所有人的钱，校验做得紧一点。
 */
@Service
@RequiredArgsConstructor
public class CommissionRuleAdminService {

    private final CommissionRuleMapper ruleMapper;
    private final TechnicianMapper technicianMapper;

    public List<RuleVO> list() {
        List<CommissionRule> rules = ruleMapper.selectList(new LambdaQueryWrapper<CommissionRule>()
                .orderByDesc(CommissionRule::getEnabled)
                .orderByDesc(CommissionRule::getPriority)
                .orderByDesc(CommissionRule::getEffectiveFrom));
        Map<Long, Technician> techs = techMap(rules);
        LocalDate today = LocalDate.now();
        return rules.stream().map(r -> toVO(r, techs, today)).toList();
    }

    @Transactional
    public RuleVO save(RuleSaveRequest req) {
        validate(req);
        CommissionRule rule = new CommissionRule();
        rule.setRuleName(req.getRuleName().trim());
        rule.setScope(req.getScope());
        rule.setScopeValue(req.getScopeValue() == null ? null : req.getScopeValue().trim());
        rule.setCalcMode(req.getCalcMode());
        rule.setProjectType(CommissionRule.CALC_PER_ITEM.equals(req.getCalcMode())
                ? req.getProjectType().trim() : null);
        rule.setAmountMode(req.getAmountMode());
        rule.setRate(CommissionRule.AMOUNT_RATE.equals(req.getAmountMode()) ? req.getRate() : BigDecimal.ZERO);
        rule.setFixedAmount(CommissionRule.AMOUNT_FIXED.equals(req.getAmountMode())
                ? req.getFixedAmount() : BigDecimal.ZERO);
        rule.setEffectiveFrom(req.getEffectiveFrom());
        rule.setEffectiveTo(req.getEffectiveTo());
        rule.setPriority(req.getPriority() == null ? 0 : req.getPriority());
        rule.setEnabled(req.getEnabled() == null ? 1 : req.getEnabled());
        rule.setCreatedAt(LocalDateTime.now());
        rule.setUpdatedAt(LocalDateTime.now());
        rule.setDeleted(0);
        ruleMapper.insert(rule);
        return toVO(rule, techMap(List.of(rule)), LocalDate.now());
    }

    @Transactional
    public RuleVO toggle(Long id, Integer enabled) {
        CommissionRule rule = ruleMapper.selectById(id);
        if (rule == null) {
            throw new BizException(ErrorCode.NOT_FOUND, "规则不存在");
        }
        rule.setEnabled(enabled != null && enabled == 1 ? 1 : 0);
        rule.setUpdatedAt(LocalDateTime.now());
        ruleMapper.updateById(rule);
        return toVO(rule, techMap(List.of(rule)), LocalDate.now());
    }

    private void validate(RuleSaveRequest req) {
        if (!CommissionRule.SCOPE_ALL.equals(req.getScope())) {
            if (req.getScopeValue() == null || req.getScopeValue().isBlank()) {
                throw new BizException(ErrorCode.PARAM_INVALID,
                        CommissionRule.SCOPE_TECH.equals(req.getScope()) ? "指定师傅的规则要选择师傅" : "按城市的规则要填城市");
            }
        }
        if (CommissionRule.SCOPE_TECH.equals(req.getScope())) {
            try {
                Long techId = Long.parseLong(req.getScopeValue().trim());
                if (technicianMapper.selectById(techId) == null) {
                    throw new BizException(ErrorCode.PARAM_INVALID, "指定的师傅不存在");
                }
            } catch (NumberFormatException e) {
                throw new BizException(ErrorCode.PARAM_INVALID, "指定师傅时范围取值应为师傅 id");
            }
        }
        if (CommissionRule.CALC_PER_ITEM.equals(req.getCalcMode())
                && (req.getProjectType() == null || req.getProjectType().isBlank())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "按项目的规则要填服务项目，如「净水器安装」");
        }
        if (CommissionRule.AMOUNT_RATE.equals(req.getAmountMode())) {
            if (req.getRate() == null) {
                throw new BizException(ErrorCode.PARAM_INVALID, "按比例提成要填比例");
            }
            if (req.getRate().compareTo(BigDecimal.ONE) > 0) {
                throw new BizException(ErrorCode.PARAM_INVALID, "比例不能大于 1，20% 请填 0.2");
            }
        }
        if (CommissionRule.AMOUNT_FIXED.equals(req.getAmountMode()) && req.getFixedAmount() == null) {
            throw new BizException(ErrorCode.PARAM_INVALID, "按固定额提成要填金额");
        }
        if (req.getEffectiveTo() != null && req.getEffectiveTo().isBefore(req.getEffectiveFrom())) {
            throw new BizException(ErrorCode.PARAM_INVALID, "失效日期不能早于生效日期");
        }
    }

    private Map<Long, Technician> techMap(List<CommissionRule> rules) {
        List<Long> ids = rules.stream()
                .filter(r -> CommissionRule.SCOPE_TECH.equals(r.getScope()))
                .map(r -> {
                    try {
                        return Long.parseLong(String.valueOf(r.getScopeValue()));
                    } catch (NumberFormatException e) {
                        return null;
                    }
                })
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        if (ids.isEmpty()) {
            return Map.of();
        }
        return technicianMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(Technician::getId, t -> t, (a, b) -> a));
    }

    private RuleVO toVO(CommissionRule r, Map<Long, Technician> techs, LocalDate today) {
        RuleVO vo = new RuleVO();
        vo.setId(r.getId());
        vo.setRuleName(r.getRuleName());
        vo.setScope(r.getScope());
        vo.setScopeValue(r.getScopeValue());
        vo.setScopeLabel(scopeLabel(r, techs));
        vo.setCalcMode(r.getCalcMode());
        vo.setProjectType(r.getProjectType());
        vo.setAmountMode(r.getAmountMode());
        vo.setRate(r.getRate());
        vo.setFixedAmount(r.getFixedAmount());
        vo.setEffectiveFrom(r.getEffectiveFrom());
        vo.setEffectiveTo(r.getEffectiveTo());
        vo.setPriority(r.getPriority());
        vo.setEnabled(r.getEnabled());
        vo.setEffective(isEffective(r, today));
        vo.setCreatedAt(r.getCreatedAt());
        vo.setUpdatedAt(r.getUpdatedAt());
        return vo;
    }

    private String scopeLabel(CommissionRule r, Map<Long, Technician> techs) {
        if (CommissionRule.SCOPE_CITY.equals(r.getScope())) {
            return r.getScopeValue();
        }
        if (CommissionRule.SCOPE_TECH.equals(r.getScope())) {
            try {
                Technician t = techs.get(Long.parseLong(String.valueOf(r.getScopeValue())));
                return t == null ? "师傅 " + r.getScopeValue() : t.getTechNo() + " " + t.getName();
            } catch (NumberFormatException e) {
                return "师傅 " + r.getScopeValue();
            }
        }
        return "全部";
    }

    private boolean isEffective(CommissionRule r, LocalDate today) {
        if (r.getEnabled() == null || r.getEnabled() != 1) {
            return false;
        }
        if (r.getEffectiveFrom() != null && today.isBefore(r.getEffectiveFrom())) {
            return false;
        }
        return r.getEffectiveTo() == null || !today.isAfter(r.getEffectiveTo());
    }
}
