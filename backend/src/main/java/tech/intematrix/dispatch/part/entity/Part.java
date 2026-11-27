package tech.intematrix.dispatch.part.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 配件主数据。库存只通过 {@code PartMapper.deduct} / {@code addStock} 原子变更，
 * 任何业务代码都不允许直接 setStock 后 update，否则并发下会出现超发。
 */
@Data
@TableName("part")
public class Part {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private String partCode;
    private String partName;
    private String category;
    private String unit;
    private BigDecimal price;
    private Integer stock;
    private Integer safetyStock;
    /** 乐观锁字段，配合原子 SQL 使用 */
    private Integer version;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    @JsonIgnore
    private Integer deleted;
}
