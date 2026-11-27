package tech.intematrix.dispatch.system.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.Data;

import java.util.List;

@Data
@JsonInclude(JsonInclude.Include.NON_NULL)
public class PermissionNodeVO {

    private Long id;
    private Long parentId;
    private String permCode;
    private String permName;
    /** DIR 目录 / MENU 菜单 / BUTTON 按钮 */
    private String permType;
    private String path;
    private String icon;
    private Integer sort;
    private List<PermissionNodeVO> children;
}
