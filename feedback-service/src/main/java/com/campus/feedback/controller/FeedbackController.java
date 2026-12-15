package com.campus.feedback.controller;

import com.campus.feedback.common.PageResult;
import com.campus.feedback.common.Result;
import com.campus.feedback.dto.FeedbackCreateDTO;
import com.campus.feedback.service.FeedbackService;
import com.campus.feedback.vo.FeedbackVO;
import com.campus.feedback.vo.VenueAverageVO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Positive;
import lombok.RequiredArgsConstructor;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Validated
@RestController
@RequestMapping("/api/feedback")
@RequiredArgsConstructor
@Tag(name = "评价管理", description = "提交评价、分页查询和场馆平均分")
public class FeedbackController {

    private final FeedbackService feedbackService;

    @Operation(summary = "提交已完成预约的评价")
    @PostMapping
    public Result<FeedbackVO> create(@Valid @RequestBody FeedbackCreateDTO dto) {
        return Result.success(feedbackService.create(dto));
    }

    @Operation(summary = "分页查询评价")
    @GetMapping
    public Result<PageResult<FeedbackVO>> page(
            @RequestParam(value = "page", defaultValue = "1") @Min(1) Integer page,
            @RequestParam(value = "size", defaultValue = "10") @Min(1) @Max(100) Integer size,
            @RequestParam(value = "venueId", required = false) Long venueId,
            @RequestParam(value = "userId", required = false) Long userId,
            @RequestParam(value = "reservationId", required = false) Long reservationId) {
        return Result.success(feedbackService.page(page, size, venueId, userId, reservationId));
    }

    @Operation(summary = "查询场馆平均分和评价数")
    @GetMapping("/venue/{venueId}/average")
    public Result<VenueAverageVO> venueAverage(@PathVariable("venueId") @Positive Long venueId) {
        return Result.success(feedbackService.venueAverage(venueId));
    }
}
