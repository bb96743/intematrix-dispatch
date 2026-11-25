package tech.intematrix.dispatch.part.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 配件单据：PICK 领用 / WRITE_OFF 核销 / RETURN 退库。
 * <p>
 * 单据一经审批即不允许修改明细——库存与成本都已据此落账，改单会破坏对账链。
 */
@Data
@TableName("part_document")
public class PartDocument {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    /** LY-/HX-/TK- 前缀 + 日期 + 3 位流水 */
    private String docNo;
    /** PICK / WRITE_OFF / RETURN */
    private String docType;
    private Long technicianId;
    /** 核销必须关联工单 */
    private Long orderId;
    private BigDecimal totalAmount;
    /** PENDING / APPROVED / REJECTED */
    private String status;
    private String remark;
    private Long auditBy;
    private LocalDateTime auditAt;
    private String auditRemark;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    @JsonIgnore
    private Integer deleted;
}
