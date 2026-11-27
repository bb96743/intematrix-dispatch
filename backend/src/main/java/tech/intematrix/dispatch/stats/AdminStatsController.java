package tech.intematrix.dispatch.stats;

import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tech.intematrix.dispatch.common.ApiResponse;
import tech.intematrix.dispatch.stats.dto.IncomeStructureVO;
import tech.intematrix.dispatch.stats.dto.OverviewVO;
import tech.intematrix.dispatch.stats.dto.TechRankVO;
import tech.intematrix.dispatch.stats.dto.TrendVO;

import java.util.List;

/**
 * 管理后台：统计看板（概览 / 趋势 / 师傅排行 / 收入结构）。
 */
@RestController
@RequestMapping("/api/admin/stats")
@RequiredArgsConstructor
public class AdminStatsController {

    private final StatsService statsService;

    @GetMapping("/overview")
    @PreAuthorize("hasAuthority('stats:view')")
    public ApiResponse<OverviewVO> overview() {
        return ApiResponse.ok(statsService.overview());
    }

    @GetMapping("/order-trend")
    @PreAuthorize("hasAuthority('stats:view')")
    public ApiResponse<TrendVO> orderTrend(@RequestParam(required = false) Integer days) {
        return ApiResponse.ok(statsService.trend(days));
    }

    @GetMapping("/technician-rank")
    @PreAuthorize("hasAuthority('stats:view')")
    public ApiResponse<List<TechRankVO>> technicianRank(@RequestParam(required = false) String month,
                                                        @RequestParam(required = false) Integer top) {
        return ApiResponse.ok(statsService.technicianRank(month, top));
    }

    @GetMapping("/income-structure")
    @PreAuthorize("hasAuthority('stats:view')")
    public ApiResponse<IncomeStructureVO> incomeStructure(@RequestParam(required = false) String month) {
        return ApiResponse.ok(statsService.incomeStructure(month));
    }
}
