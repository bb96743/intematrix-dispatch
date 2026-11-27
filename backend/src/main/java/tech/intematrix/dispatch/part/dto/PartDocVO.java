package tech.intematrix.dispatch.part.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Data
public class PartDocVO {

    private Long id;
    private String docNo;
    private String docType;
    private String docTypeLabel;
    private Long technicianId;
    private String technicianName;
    private String techNo;
    private Long orderId;
    private String orderNo;
    private String customerName;
    private BigDecimal totalAmount;
    private String status;
    private String statusLabel;
    private String remark;
    private String auditByName;
    private LocalDateTime auditAt;
    private String auditRemark;
    private LocalDateTime createdAt;

    private List<Item> items = new ArrayList<>();

    @Data
    public static class Item {
        private Long partId;
        private String partCode;
        private String partName;
        private String unit;
        private Integer qty;
        private BigDecimal price;
        private BigDecimal amount;
        /** 当前库存，审核时给客服看够不够 */
        private Integer stock;
    }

    public static String typeLabel(String type) {
        if (type == null) {
            return "未知";
        }
        return switch (type) {
            case "PICK" -> "领用单";
            case "WRITE_OFF" -> "核销单";
            case "RETURN" -> "退库单";
            default -> type;
        };
    }

    public static String statusLabel(String status) {
        if (status == null) {
            return "未知";
        }
        return switch (status) {
            case "PENDING" -> "待审核";
            case "APPROVED" -> "已通过";
            case "REJECTED" -> "已驳回";
            default -> status;
        };
    }
}
