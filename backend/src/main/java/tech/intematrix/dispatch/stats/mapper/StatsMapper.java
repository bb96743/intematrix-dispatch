package tech.intematrix.dispatch.stats.mapper;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import tech.intematrix.dispatch.stats.dto.CityIncomeVO;
import tech.intematrix.dispatch.stats.dto.IncomeStructureVO;
import tech.intematrix.dispatch.stats.dto.TechRankVO;
import tech.intematrix.dispatch.stats.dto.TrendPointVO;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 看板聚合查询。全部下推到 SQL 做 COUNT/SUM/GROUP BY，不在应用层捞全表。
 */
@Mapper
public interface StatsMapper {

    // ------------------------------------------------------------ 概览

    @Select("""
            SELECT COUNT(*) FROM work_order
            WHERE deleted = 0 AND created_at >= #{start} AND created_at < #{end}
            """)
    int countCreatedBetween(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);

    @Select("""
            SELECT COUNT(*) FROM work_order
            WHERE deleted = 0 AND finished_at >= #{start} AND finished_at < #{end}
            """)
    int countFinishedBetween(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);

    @Select("SELECT COUNT(*) FROM work_order WHERE deleted = 0 AND status = 'WAIT_DISPATCH'")
    int countWaitDispatch();

    @Select("""
            SELECT COUNT(*) FROM work_order
            WHERE deleted = 0 AND status IN ('DISPATCHED', 'ACCEPTED', 'ON_THE_WAY', 'IN_SERVICE')
            """)
    int countInProgress();

    @Select("""
            SELECT COUNT(*) FROM order_checkin
            WHERE status = 'ABNORMAL' AND audit_status = 'PENDING'
            """)
    int countAbnormalCheckins();

    /** 本月已收款金额：以收款时间落月为准，未付款不计入。 */
    @Select("""
            SELECT IFNULL(SUM(total_fee), 0) FROM order_charge
            WHERE pay_status = 'PAID' AND paid_at >= #{start} AND paid_at < #{end}
            """)
    BigDecimal sumPaidBetween(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);

    @Select("""
            SELECT COUNT(*) FROM revisit
            WHERE status = 'PENDING' AND plan_date <= CURDATE()
            """)
    int countPendingRevisits();

    @Select("""
            SELECT COUNT(*) FROM complaint
            WHERE status IN ('PENDING', 'PROCESSING')
            """)
    int countPendingComplaints();

    // ------------------------------------------------------------ 趋势

    @Select("""
            SELECT DATE(created_at) AS date, COUNT(*) AS created
            FROM work_order
            WHERE deleted = 0 AND created_at >= #{start}
            GROUP BY DATE(created_at)
            """)
    List<TrendPointVO> countCreatedByDay(@Param("start") LocalDateTime start);

    @Select("""
            SELECT DATE(finished_at) AS date, COUNT(*) AS finished
            FROM work_order
            WHERE deleted = 0 AND finished_at >= #{start}
            GROUP BY DATE(finished_at)
            """)
    List<TrendPointVO> countFinishedByDay(@Param("start") LocalDateTime start);

    // ------------------------------------------------------------ 排行

    /**
     * 准时口径：有客户期望时间（require_time）且已到场（arrived_at）的工单里，
     * arrived_at <= require_time 记为准时；无样本时准时率为 null，避免拿 0% 误导。
     */
    @Select("""
            SELECT t.id AS technician_id, t.tech_no AS tech_no, t.name, t.city, t.score,
                   COUNT(o.id) AS finished_count,
                   IFNULL(SUM(o.total_fee), 0) AS income,
                   SUM(CASE WHEN o.require_time IS NOT NULL AND o.arrived_at IS NOT NULL
                             AND o.arrived_at <= o.require_time THEN 1 ELSE 0 END) AS on_time_count,
                   SUM(CASE WHEN o.require_time IS NOT NULL AND o.arrived_at IS NOT NULL
                            THEN 1 ELSE 0 END) AS on_time_base,
                   ROUND(
                       SUM(CASE WHEN o.require_time IS NOT NULL AND o.arrived_at IS NOT NULL
                                 AND o.arrived_at <= o.require_time THEN 1 ELSE 0 END) * 100.0
                       / NULLIF(SUM(CASE WHEN o.require_time IS NOT NULL AND o.arrived_at IS NOT NULL
                                          THEN 1 ELSE 0 END), 0), 2) AS on_time_rate
            FROM work_order o
            JOIN technician t ON t.id = o.technician_id
            WHERE o.deleted = 0 AND t.deleted = 0
              AND o.finished_at >= #{start} AND o.finished_at < #{end}
            GROUP BY t.id, t.tech_no, t.name, t.city, t.score
            ORDER BY finished_count DESC, income DESC, t.id ASC
            LIMIT #{top}
            """)
    List<TechRankVO> rankTechnicians(@Param("start") LocalDateTime start,
                                     @Param("end") LocalDateTime end,
                                     @Param("top") int top);

    // ------------------------------------------------------------ 收入结构

    @Select("""
            SELECT IFNULL(SUM(door_fee), 0) AS door_fee,
                   IFNULL(SUM(material_fee), 0) AS material_fee,
                   IFNULL(SUM(total_fee), 0) AS total_amount,
                   COUNT(*) AS order_count
            FROM work_order
            WHERE deleted = 0 AND finished_at >= #{start} AND finished_at < #{end}
            """)
    IncomeStructureVO sumIncome(@Param("start") LocalDateTime start,
                                                                   @Param("end") LocalDateTime end);

    @Select("""
            SELECT city, COUNT(*) AS order_count, IFNULL(SUM(total_fee), 0) AS amount
            FROM work_order
            WHERE deleted = 0 AND finished_at >= #{start} AND finished_at < #{end}
            GROUP BY city
            ORDER BY amount DESC, city ASC
            """)
    List<CityIncomeVO> incomeByCity(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);
}
