package tech.intematrix.dispatch.part.mapper;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.part.entity.PartDocumentItem;

import java.util.List;

@Mapper
public interface PartDocumentItemMapper extends BaseMapper<PartDocumentItem> {

    default List<PartDocumentItem> listByDocIds(List<Long> docIds) {
        if (docIds == null || docIds.isEmpty()) {
            return List.of();
        }
        return selectList(new LambdaQueryWrapper<PartDocumentItem>()
                .in(PartDocumentItem::getDocumentId, docIds)
                .orderByAsc(PartDocumentItem::getId));
    }

    default List<PartDocumentItem> listByDoc(Long docId) {
        return selectList(new LambdaQueryWrapper<PartDocumentItem>()
                .eq(PartDocumentItem::getDocumentId, docId)
                .orderByAsc(PartDocumentItem::getId));
    }

    /**
     * 师傅手上该配件的「已领未核销」数量 = 已通过领用 − 已通过核销 − 已通过退库。
     * 核销与退库都不能超过这个数，否则等于凭空消耗 / 凭空退回。
     */
    @Select("""
            SELECT IFNULL(SUM(CASE WHEN d.doc_type = 'PICK' THEN i.qty
                                   WHEN d.doc_type IN ('WRITE_OFF', 'RETURN') THEN -i.qty
                                   ELSE 0 END), 0)
            FROM part_document_item i
            JOIN part_document d ON d.id = i.document_id AND d.deleted = 0
            WHERE d.technician_id = #{techId} AND i.part_id = #{partId} AND d.status = 'APPROVED'
            """)
    int netPicked(@Param("techId") Long techId, @Param("partId") Long partId);

    /** 含待审单据的占用数，用于提交时提前挡住明显超量的申请 */
    @Select("""
            SELECT IFNULL(SUM(CASE WHEN d.doc_type = 'PICK' THEN i.qty
                                   WHEN d.doc_type IN ('WRITE_OFF', 'RETURN') THEN -i.qty
                                   ELSE 0 END), 0)
            FROM part_document_item i
            JOIN part_document d ON d.id = i.document_id AND d.deleted = 0
            WHERE d.technician_id = #{techId} AND i.part_id = #{partId}
              AND d.status IN ('APPROVED', 'PENDING')
            """)
    int netPickedWithPending(@Param("techId") Long techId, @Param("partId") Long partId);
}
