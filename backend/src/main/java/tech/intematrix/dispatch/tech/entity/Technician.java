package tech.intematrix.dispatch.tech.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("technician")
public class Technician {

    @TableId(type = IdType.ASSIGN_ID)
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
    private BigDecimal lastLng;
    private BigDecimal lastLat;
    private LocalDateTime lastReportAt;
    private String settleMode;

    @JsonIgnore
    private Integer deleted;
}
