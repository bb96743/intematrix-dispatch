package tech.intematrix.dispatch.stats.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 看板概览。计数一律 int，避免 long 被序列化成字符串影响前端直接参与计算。
 */
@Data
public class OverviewVO {

    /** 今日新增工单 */
    private int todayOrders;

    /** 待派单（全量积压） */
    private int waitDispatch;

    /** 进行中：已派/已接/在路上/服务中 */
    private int inProgress;

    /** 今日完成 */
    private int completedToday;

    /** 异常打卡待审核 */
    private int abnormalCheckins;

    /** 本月已收款金额 */
    private BigDecimal monthIncome;

    /** 本月完成单量 */
    private int monthFinished;

    /** 待回访 */
    private int pendingRevisits;

    /** 待处理投诉 */
    private int pendingComplaints;
}
