package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

@Data
public class RuleVO {

    private Long id;
    private String ruleName;
    private String scope;
    private String scopeValue;
    /** 给页面的可读文本：全部 / 武汉市 / T002 刘海涛 */
    private String scopeLabel;

    private String calcMode;
    private String projectType;
    private String amountMode;
    private BigDecimal rate;
    private BigDecimal fixedAmount;

    private LocalDate effectiveFrom;
    private LocalDate effectiveTo;
    private Integer priority;
    private Integer enabled;
    /** 生效中的规则，页面置顶或标绿 */
    private Boolean effective;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
