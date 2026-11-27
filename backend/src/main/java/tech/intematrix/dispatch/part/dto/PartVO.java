package tech.intematrix.dispatch.part.dto;

import lombok.Data;

import java.math.BigDecimal;

@Data
public class PartVO {

    private Long id;
    private String partCode;
    private String partName;
    private String category;
    private String unit;
    private BigDecimal price;
    private Integer stock;
    private Integer safetyStock;
    /** 库存 ≤ 安全库存 */
    private Boolean lowStock;
    /** 库存金额 = 库存 × 单价 */
    private BigDecimal stockValue;
    /** 该师傅已领未核销数（仅师傅端返回） */
    private Integer onHand;
}
