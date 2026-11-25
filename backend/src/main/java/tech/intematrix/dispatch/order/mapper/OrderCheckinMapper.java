package tech.intematrix.dispatch.order.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.order.dto.CheckinQuery;
import tech.intematrix.dispatch.order.dto.CheckinVO;
import tech.intematrix.dispatch.order.entity.OrderCheckin;

@Mapper
public interface OrderCheckinMapper extends BaseMapper<OrderCheckin> {

    @Select("SELECT * FROM order_checkin WHERE order_id = #{orderId} AND technician_id = #{technicianId} LIMIT 1")
    OrderCheckin findByOrderAndTech(@Param("orderId") Long orderId, @Param("technicianId") Long technicianId);

    /**
     * 后台打卡记录分页。联表带出工单号、客户与师傅姓名，避免前端二次请求。
     */
    @Select("""
            <script>
            SELECT c.id, c.order_id AS orderId, c.technician_id AS technicianId, c.checkin_at AS checkinAt,
                   c.lng, c.lat, c.accuracy_m AS accuracyM, c.address_text AS addressText,
                   c.deviation_m AS deviationM, c.status, c.abnormal_reason AS abnormalReason,
                   c.photo_url AS photoUrl, c.device_id AS deviceId, c.mock_location AS mockLocation,
                   c.audit_status AS auditStatus, c.audit_at AS auditAt, c.audit_remark AS auditRemark,
                   c.created_at AS createdAt,
                   o.order_no AS orderNo, o.customer_name AS customerName, o.customer_phone AS customerPhone,
                   o.address, o.city, o.district, o.status AS orderStatus,
                   t.name AS technicianName, t.tech_no AS techNo, u.real_name AS auditByName
            FROM order_checkin c
            LEFT JOIN work_order o ON o.id = c.order_id
            LEFT JOIN technician t ON t.id = c.technician_id
            LEFT JOIN sys_user u ON u.id = c.audit_by
            <where>
                <if test="q.status != null and q.status != ''">AND c.status = #{q.status}</if>
                <if test="q.auditStatus != null and q.auditStatus != ''">AND c.audit_status = #{q.auditStatus}</if>
                <if test="q.technicianId != null">AND c.technician_id = #{q.technicianId}</if>
                <if test="q.city != null and q.city != ''">AND o.city = #{q.city}</if>
                <if test="q.startDate != null and q.startDate != ''">AND c.checkin_at &gt;= CONCAT(#{q.startDate}, ' 00:00:00')</if>
                <if test="q.endDate != null and q.endDate != ''">AND c.checkin_at &lt;= CONCAT(#{q.endDate}, ' 23:59:59')</if>
                <if test="q.keyword != null and q.keyword != ''">
                    AND (o.order_no LIKE CONCAT('%', #{q.keyword}, '%')
                         OR o.customer_name LIKE CONCAT('%', #{q.keyword}, '%')
                         OR t.name LIKE CONCAT('%', #{q.keyword}, '%'))
                </if>
            </where>
            ORDER BY c.checkin_at DESC
            </script>
            """)
    IPage<CheckinVO> pageVO(IPage<CheckinVO> page, @Param("q") CheckinQuery q);
}
