package com.campus.feedback.controller;

import com.campus.feedback.common.Result;
import com.campus.feedback.service.StatsService;
import com.campus.feedback.vo.ChartDataVO;
import com.campus.feedback.vo.StatsOverviewVO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import lombok.RequiredArgsConstructor;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.Map;

@Validated
@RestController
@RequestMapping("/api/stats")
@RequiredArgsConstructor
@Tag(name = "数据统计", description = "ECharts 可直接使用的统计 JSON 与每日快照")
public class StatsController {

    private final StatsService statsService;

    @Operation(summary = "统计概览：总预约数、总场馆数、签到率、平均分")
    @GetMapping("/overview")
    public Result<StatsOverviewVO> overview() {
        return Result.success(statsService.overview());
    }

    @Operation(summary = "预约趋势：按天统计最近 days 天预约量")
    @GetMapping("/reservation-trend")
    public Result<ChartDataVO> reservationTrend(
            @RequestParam(value = "days", defaultValue = "7") @Min(1) @Max(90) Integer days) {
        return Result.success(statsService.reservationTrend(days));
    }

    @Operation(summary = "场馆使用量：各场馆预约量")
    @GetMapping("/venue-usage")
    public Result<ChartDataVO> venueUsage() {
        return Result.success(statsService.venueUsage());
    }

    @Operation(summary = "评分分布：1~5 分评价数量")
    @GetMapping("/score-distribution")
    public Result<ChartDataVO> scoreDistribution() {
        return Result.success(statsService.scoreDistribution());
    }

    @Operation(summary = "生成当日统计快照，写入 feedback 库的 stat_snapshot 表")
    @PostMapping("/snapshot")
    public Result<Map<String, Object>> snapshot() {
        int venueCount = statsService.generateSnapshot();
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("statDate", LocalDate.now().toString());
        result.put("venueCount", venueCount);
        return Result.success(result);
    }
}
