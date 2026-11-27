package tech.intematrix.dispatch.stats;

import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import tech.intematrix.dispatch.common.BizException;
import tech.intematrix.dispatch.common.ErrorCode;
import tech.intematrix.dispatch.stats.dto.CityIncomeVO;
import tech.intematrix.dispatch.stats.dto.IncomeStructureVO;
import tech.intematrix.dispatch.stats.dto.OverviewVO;
import tech.intematrix.dispatch.stats.dto.TechRankVO;
import tech.intematrix.dispatch.stats.dto.TrendPointVO;
import tech.intematrix.dispatch.stats.dto.TrendVO;
import tech.intematrix.dispatch.stats.mapper.StatsMapper;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 统计看板：只读聚合，不做任何写入。
 */
@Service
@RequiredArgsConstructor
public class StatsService {

    private static final int MAX_TREND_DAYS = 90;
    private static final int MAX_RANK_SIZE = 50;

    private final StatsMapper statsMapper;

    public OverviewVO overview() {
        LocalDate today = LocalDate.now();
        LocalDateTime todayStart = today.atStartOfDay();
        LocalDateTime tomorrowStart = today.plusDays(1).atStartOfDay();

        YearMonth month = YearMonth.from(today);
        LocalDateTime monthStart = month.atDay(1).atStartOfDay();
        LocalDateTime nextMonthStart = month.plusMonths(1).atDay(1).atStartOfDay();

        OverviewVO vo = new OverviewVO();
        vo.setTodayOrders(statsMapper.countCreatedBetween(todayStart, tomorrowStart));
        vo.setCompletedToday(statsMapper.countFinishedBetween(todayStart, tomorrowStart));
        vo.setWaitDispatch(statsMapper.countWaitDispatch());
        vo.setInProgress(statsMapper.countInProgress());
        vo.setAbnormalCheckins(statsMapper.countAbnormalCheckins());
        vo.setMonthIncome(statsMapper.sumPaidBetween(monthStart, nextMonthStart));
        vo.setMonthFinished(statsMapper.countFinishedBetween(monthStart, nextMonthStart));
        vo.setPendingRevisits(statsMapper.countPendingRevisits());
        vo.setPendingComplaints(statsMapper.countPendingComplaints());
        return vo;
    }

    /** 近 days 天趋势，缺失日期补零，保证折线连续。 */
    public TrendVO trend(Integer days) {
        int span = days == null ? 30 : days;
        if (span < 7 || span > MAX_TREND_DAYS) {
            throw new BizException(ErrorCode.PARAM_INVALID, "统计天数需在 7~90 之间");
        }
        LocalDate from = LocalDate.now().minusDays(span - 1L);
        LocalDateTime start = from.atStartOfDay();

        Map<LocalDate, TrendPointVO> bucket = new LinkedHashMap<>();
        for (int i = 0; i < span; i++) {
            LocalDate date = from.plusDays(i);
            TrendPointVO point = new TrendPointVO();
            point.setDate(date);
            bucket.put(date, point);
        }

        int createdTotal = 0;
        for (TrendPointVO row : statsMapper.countCreatedByDay(start)) {
            TrendPointVO point = bucket.get(row.getDate());
            if (point != null) {
                point.setCreated(row.getCreated());
                createdTotal += row.getCreated();
            }
        }

        int finishedTotal = 0;
        for (TrendPointVO row : statsMapper.countFinishedByDay(start)) {
            TrendPointVO point = bucket.get(row.getDate());
            if (point != null) {
                point.setFinished(row.getFinished());
                finishedTotal += row.getFinished();
            }
        }

        TrendVO vo = new TrendVO();
        vo.setPoints(new ArrayList<>(bucket.values()));
        vo.setCreatedTotal(createdTotal);
        vo.setFinishedTotal(finishedTotal);
        vo.setDays(span);
        return vo;
    }

    public List<TechRankVO> technicianRank(String month, Integer top) {
        YearMonth ym = parseMonth(month);
        int size = top == null ? 10 : top;
        if (size <= 0 || size > MAX_RANK_SIZE) {
            throw new BizException(ErrorCode.PARAM_INVALID, "排行条数需在 1~50 之间");
        }
        List<TechRankVO> list = statsMapper.rankTechnicians(
                ym.atDay(1).atStartOfDay(), ym.plusMonths(1).atDay(1).atStartOfDay(), size);
        int rank = 1;
        for (TechRankVO row : list) {
            row.setRank(rank++);
            // 无准时样本时保持 null，前端显示「--」
            if (row.getOnTimeBase() <= 0) {
                row.setOnTimeRate(null);
            }
        }
        return list;
    }

    public IncomeStructureVO incomeStructure(String month) {
        YearMonth ym = parseMonth(month);
        LocalDateTime start = ym.atDay(1).atStartOfDay();
        LocalDateTime end = ym.plusMonths(1).atDay(1).atStartOfDay();

        IncomeStructureVO vo = statsMapper.sumIncome(start, end);
        List<CityIncomeVO> cities = statsMapper.incomeByCity(start, end);
        vo.setCities(cities);
        vo.setAvgAmount(vo.getOrderCount() == 0 ? BigDecimal.ZERO
                : vo.getTotalAmount().divide(BigDecimal.valueOf(vo.getOrderCount()), 2, RoundingMode.HALF_UP));
        return vo;
    }

    /** month 为空取当前月；格式非法直接报参数错误，不做静默兜底。 */
    private YearMonth parseMonth(String month) {
        if (month == null || month.isBlank()) {
            return YearMonth.now();
        }
        try {
            return YearMonth.parse(month.trim());
        } catch (DateTimeParseException e) {
            throw new BizException(ErrorCode.PARAM_INVALID, "月份格式应为 yyyy-MM");
        }
    }
}
