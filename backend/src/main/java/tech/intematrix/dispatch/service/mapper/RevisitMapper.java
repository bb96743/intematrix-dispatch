package tech.intematrix.dispatch.service.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;
import tech.intematrix.dispatch.service.dto.RevisitQuery;
import tech.intematrix.dispatch.service.dto.RevisitVO;
import tech.intematrix.dispatch.service.entity.Revisit;

import java.time.LocalDateTime;

@Mapper
public interface RevisitMapper extends BaseMapper<Revisit> {

    @Select("""
            <script>
            SELECT r.id, r.order_id AS orderId, r.technician_id AS technicianId,
                   r.plan_date AS planDate, r.status, r.score, r.content,
                   r.handler_id AS handlerId, r.handled_at AS handledAt, r.created_at AS createdAt,
                   o.order_no AS orderNo, o.customer_name AS customerName, o.customer_phone AS customerPhone,
                   o.city, o.district, o.address, o.product_type AS productType,
                   o.service_type AS serviceType, o.status AS orderStatus, o.finished_at AS finishedAt,
                   t.tech_no AS techNo, t.name AS technicianName, u.real_name AS handlerName,
                   cp.id AS complaintId
            FROM revisit r
            JOIN work_order o ON o.id = r.order_id
            LEFT JOIN technician t ON t.id = r.technician_id
            LEFT JOIN sys_user u ON u.id = r.handler_id
            LEFT JOIN complaint cp ON cp.revisit_id = r.id
            <where>
                <if test="q.status != null and q.status != ''">AND r.status = #{q.status}</if>
                <if test="q.technicianId != null">AND r.technician_id = #{q.technicianId}</if>
                <if test="q.due == 'OVERDUE'">AND r.status = 'PENDING' AND r.plan_date &lt; CURDATE()</if>
                <if test="q.due == 'TODAY'">AND r.status = 'PENDING' AND r.plan_date = CURDATE()</if>
                <if test="q.startDate != null and q.startDate != ''">AND r.plan_date &gt;= #{q.startDate}</if>
                <if test="q.endDate != null and q.endDate != ''">AND r.plan_date &lt;= #{q.endDate}</if>
                <if test="q.keyword != null and q.keyword != ''">
                    AND (o.order_no LIKE CONCAT('%', #{q.keyword}, '%')
                         OR o.customer_name LIKE CONCAT('%', #{q.keyword}, '%')
                         OR o.customer_phone LIKE CONCAT('%', #{q.keyword}, '%')
                         OR t.name LIKE CONCAT('%', #{q.keyword}, '%')
                         OR t.tech_no LIKE CONCAT('%', #{q.keyword}, '%'))
                </if>
            </where>
            ORDER BY CASE WHEN r.status = 'PENDING' THEN 0 ELSE 1 END,
                     r.plan_date ASC, r.id DESC
            </script>
            """)
    IPage<RevisitVO> pageVO(IPage<RevisitVO> page, @Param("q") RevisitQuery q);

    /** 原子占用待回访任务，避免两名客服重复提交。 */
    @Update("""
            UPDATE revisit
            SET status = 'DONE', score = #{score}, content = #{content},
                handler_id = #{handlerId}, handled_at = #{handledAt}, updated_at = NOW()
            WHERE id = #{id} AND status = 'PENDING'
            """)
    int submitPending(@Param("id") Long id, @Param("score") Integer score,
                      @Param("content") String content, @Param("handlerId") Long handlerId,
                      @Param("handledAt") LocalDateTime handledAt);
}
