package tech.intematrix.dispatch.part.dto;

import lombok.Data;

@Data
public class PartQuery {

    private long pageNo = 1;
    private long pageSize = 10;
    /** 编码 / 名称 模糊 */
    private String keyword;
    private String category;
    /** true 只看低于安全库存的 */
    private Boolean lowStock;
}
