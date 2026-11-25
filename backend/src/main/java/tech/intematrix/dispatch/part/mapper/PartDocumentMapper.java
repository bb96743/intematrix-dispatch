package tech.intematrix.dispatch.part.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.part.entity.PartDocument;

@Mapper
public interface PartDocumentMapper extends BaseMapper<PartDocument> {

    /**
     * 当日该类型单据的最大流水号。单号形如 {@code LY-20261125-001}，
     * 取最后一段纯数字做 MAX，避免依赖固定列偏移（前缀长度变了也不用改）。
     */
    @Select("SELECT IFNULL(MAX(CAST(SUBSTRING_INDEX(doc_no, '-', -1) AS UNSIGNED)), 0) FROM part_document "
            + "WHERE doc_no LIKE CONCAT(#{prefix}, '-', #{day}, '-%')")
    int maxSeq(@Param("prefix") String prefix, @Param("day") String day);
}
