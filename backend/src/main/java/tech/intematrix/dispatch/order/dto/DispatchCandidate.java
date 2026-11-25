package tech.intematrix.dispatch.order.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

/**
 * 派工推荐候选人
 */
@Data
public class DispatchCandidate {

    private Long technicianId;
    private String techNo;
    private String name;
    private String phone;
    private String city;
    private String district;
    private Integer currentOrders;
    private BigDecimal scoreValue;

    private BigDecimal totalScore;
    private BigDecimal regionScore;
    private BigDecimal skillScore;
    private BigDecimal loadScore;
    private BigDecimal ratingScore;
    private BigDecimal distanceScore;
    private Double distanceKm;

    /** 推荐理由，直接展示给客服 */
    private List<String> reasons;
}
