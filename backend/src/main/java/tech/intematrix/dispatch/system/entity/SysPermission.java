package tech.intematrix.dispatch.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

@Data
@TableName("sys_permission")
public class SysPermission {

    @TableId(type = IdType.ASSIGN_ID)
    private Long id;

    private Long parentId;
    private String permCode;
    private String permName;
    /** DIR / MENU / BUTTON */
    private String permType;
    private String path;
    private String icon;
    private Integer sort;

    @JsonIgnore
    private Integer deleted;
}
