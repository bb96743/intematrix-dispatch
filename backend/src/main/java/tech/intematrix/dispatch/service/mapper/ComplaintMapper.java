package tech.intematrix.dispatch.service.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.service.dto.ComplaintQuery;
import tech.intematrix.dispatch.service.dto.ComplaintVO;
import tech.intematrix.dispatch.service.entity.Complaint;

@Mapper
public interface ComplaintMapper extends BaseMapper<Complaint> {

    @Select("""
            <script>
            SELECT c.id, c.complaint_no AS complaintNo, c.revisit_id AS revisitId,
                   c.order_id AS orderId, c.technician_id AS technicianId,
                   c.customer_name AS customerName, c.customer_phone AS customerPhone,
                   c.type, c.content, c.status, c.handle_result AS handleResult,
                   c.handler_id AS handlerId, c.handled_at AS handledAt, c.source,
                   c.created_at AS createdAt, c.updated_at AS updatedAt,
                   o.order_no AS orderNo, o.status AS orderStatus, o.address,
                   t.tech_no AS techNo, t.name AS technicianName, u.real_name AS handlerName
            FROM complaint c
            LEFT JOIN work_order o ON o.id = c.order_id
            LEFT JOIN technician t ON t.id = c.technician_id
            LEFT JOIN sys_user u ON u.id = c.handler_id
            <where>
                <if test="q.status != null and q.status != ''">AND c.status = #{q.status}</if>
                <if test="q.type != null and q.type != ''">AND c.type = #{q.type}</if>
                <if test="q.technicianId != null">AND c.technician_id = #{q.technicianId}</if>
                <if test="q.startDate != null and q.startDate != ''">AND c.created_at &gt;= CONCAT(#{q.startDate}, ' 00:00:00')</if>
                <if test="q.endDate != null and q.endDate != ''">AND c.created_at &lt; DATE_ADD(#{q.endDate}, INTERVAL 1 DAY)</if>
                <if test="q.keyword != null and q.keyword != ''">
                    AND (c.complaint_no LIKE CONCAT('%', #{q.keyword}, '%')
                         OR o.order_no LIKE CONCAT('%', #{q.keyword}, '%')
                         OR c.customer_name LIKE CONCAT('%', #{q.keyword}, '%')
                         OR c.customer_phone LIKE CONCAT('%', #{q.keyword}, '%')
                         OR t.name LIKE CONCAT('%', #{q.keyword}, '%')
                         OR t.tech_no LIKE CONCAT('%', #{q.keyword}, '%'))
                </if>
            </where>
            ORDER BY CASE c.status WHEN 'PENDING' THEN 0 WHEN 'PROCESSING' THEN 1
                                   WHEN 'RESOLVED' THEN 2 ELSE 3 END,
                     c.created_at DESC, c.id DESC
            </script>
            """)
    IPage<ComplaintVO> pageVO(IPage<ComplaintVO> page, @Param("q") ComplaintQuery q);

    @Select("""
            SELECT COALESCE(MAX(CAST(SUBSTRING(complaint_no, 11) AS UNSIGNED)), 0)
            FROM complaint
            WHERE complaint_no LIKE CONCAT('TS', #{day}, '%')
            """)
    int maxSeqOfDay(@Param("day") String day);

    @Select("""
            SELECT c.id, c.complaint_no AS complaintNo, c.revisit_id AS revisitId,
                   c.order_id AS orderId, c.technician_id AS technicianId,
                   c.customer_name AS customerName, c.customer_phone AS customerPhone,
                   c.type, c.content, c.status, c.handle_result AS handleResult,
                   c.handler_id AS handlerId, c.handled_at AS handledAt, c.source,
                   c.created_at AS createdAt, c.updated_at AS updatedAt,
                   o.order_no AS orderNo, o.status AS orderStatus, o.address,
                   t.tech_no AS techNo, t.name AS technicianName, u.real_name AS handlerName
            FROM complaint c
            LEFT JOIN work_order o ON o.id = c.order_id
            LEFT JOIN technician t ON t.id = c.technician_id
            LEFT JOIN sys_user u ON u.id = c.handler_id
            WHERE c.id = #{id}
            """)
    ComplaintVO getVO(@Param("id") Long id);
}
