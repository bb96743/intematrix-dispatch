package tech.intematrix.dispatch.auth.dto;

import lombok.Data;

import java.util.List;

/**
 * 前端菜单节点
 */
@Data
public class MenuNode {
    private String code;
    private String name;
    private String path;
    private String icon;
    private Integer sort;
    private List<MenuNode> children;
}
