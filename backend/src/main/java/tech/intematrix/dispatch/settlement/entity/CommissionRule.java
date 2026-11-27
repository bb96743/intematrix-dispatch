package tech.intematrix.dispatch.settlement.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 提成规则。匹配顺序见 CommissionRuleService：
 * scope（指定师傅 > 城市 > 全部）→ 计算方式（按项目 > 按单）→ priority → 生效日期最新。
 */
@Data
@TableName("commission_rule")
public class CommissionRule {

    public static final String SCOPE_ALL = "ALL";
    public static final String SCOPE_CITY = "CITY";
    public static final String SCOPE_TECH = "TECH";

    public static final String CALC_PER_ORDER = "PER_ORDER";
    public static final String CALC_PER_ITEM = "PER_ITEM";

    public static final String AMOUNT_RATE = "RATE";
    public static final String AMOUNT_FIXED = "FIXED";

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private String ruleName;
    private String scope;
    /** CITY 时为城市名，TECH 时为师傅 id */
    private String scopeValue;

    private String calcMode;
    /** PER_ITEM 时的服务项目，取 product_type + service_type 拼接 */
    private String projectType;
    private String amountMode;

    /** 0.2 表示 20% */
    private BigDecimal rate;
    private BigDecimal fixedAmount;

    private LocalDate effectiveFrom;
    private LocalDate effectiveTo;
    private Integer priority;
    private Integer enabled;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    @JsonIgnore
    private Integer deleted;
}
