package tech.intematrix.dispatch.part.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class StockLogVO {

    private Long id;
    private Long partId;
    private String partCode;
    private String partName;
    private String unit;
    private String changeType;
    private String changeTypeLabel;
    private Integer changeQty;
    private Integer beforeQty;
    private Integer afterQty;
    /** 关联单据 */
    private Long bizId;
    private String docNo;
    private Long orderId;
    private String orderNo;
    private String remark;
    private LocalDateTime createdAt;

    public static String label(String type) {
        if (type == null) {
            return "未知";
        }
        return switch (type) {
            case "INIT" -> "期初导入";
            case "IN" -> "采购入库";
            case "PICK" -> "领用出库";
            case "WRITE_OFF" -> "核销归集";
            case "RETURN" -> "退库入库";
            case "ADJUST" -> "盘点调整";
            default -> type;
        };
    }
}
