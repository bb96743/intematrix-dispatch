package tech.intematrix.dispatch.part.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 库存流水：对账的唯一真相。
 * changeType = INIT 期初 / IN 入库 / PICK 领用出库 / WRITE_OFF 核销（不变更总量，仅留痕）/ RETURN 退库入库 / ADJUST 盘点调整。
 */
@Data
@TableName("part_stock_log")
public class PartStockLog {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long partId;
    private String changeType;
    /** 正数入库，负数出库 */
    private Integer changeQty;
    private Integer beforeQty;
    private Integer afterQty;
    /** 单据 id */
    private Long bizId;
    private Long orderId;
    private Long operatorId;
    private String remark;
    private LocalDateTime createdAt;
}
