package tech.intematrix.dispatch.tech.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

@Data
@TableName("technician_skill")
public class TechnicianSkill {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long technicianId;
    private String skillCode;
    private String skillName;
    private Integer level;
}
