package tech.intematrix.dispatch.settlement.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

/**
 * 试算结果：不落库，只给后台看"点生成会发生什么"。
 */
@Data
public class PreviewVO {

    private String month;
    private List<SettlementVO> technicians;
    private List<Skipped> skipped;

    /** 合计行，避免前端自己加 */
    private Integer orderCount;
    private BigDecimal totalAmount;
    private BigDecimal commissionAmount;

    @Data
    public static class Skipped {
        private Long technicianId;
        private String techNo;
        private String technicianName;
        private BigDecimal commissionAmount;
        private String reason;

        public Skipped(Long technicianId, String techNo, String technicianName,
                       BigDecimal commissionAmount, String reason) {
            this.technicianId = technicianId;
            this.techNo = techNo;
            this.technicianName = technicianName;
            this.commissionAmount = commissionAmount;
            this.reason = reason;
        }
    }
}
