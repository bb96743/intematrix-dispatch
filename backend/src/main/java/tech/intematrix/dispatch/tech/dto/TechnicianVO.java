package tech.intematrix.dispatch.tech.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

/** 师傅列表/详情共用。accountStatus 取自 sys_user.status，1 启用 0 停用。 */
@Data
public class TechnicianVO {

    private Long id;

    private Long userId;

    private String techNo;

    private String name;

    private String phone;

    private String city;

    private String district;

    /** 1 在岗 0 休息 */
    private Integer onDuty;

    private BigDecimal score;

    private Integer currentOrders;

    private String settleMode;

    private Integer accountStatus;

    private LocalDateTime lastReportAt;

    private List<SkillItemVO> skills;
}
