package tech.intematrix.dispatch.part.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 单据明细。单价与名称均做快照，主数据后续改名改价不影响历史单据对账。
 */
@Data
@TableName("part_document_item")
public class PartDocumentItem {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long documentId;
    private Long partId;
    private String partName;
    private Integer qty;
    private BigDecimal price;
    private BigDecimal amount;

    private LocalDateTime createdAt;
}
