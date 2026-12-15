package com.campus.reservation.controller;

import com.campus.reservation.common.PageResult;
import com.campus.reservation.common.Result;
import com.campus.reservation.dto.ReservationCreateDTO;
import com.campus.reservation.exception.BusinessException;
import com.campus.reservation.service.ReservationService;
import com.campus.reservation.vo.ReservationVO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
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
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Validated
@RestController
@RequestMapping("/api/reservations")
@RequiredArgsConstructor
@Tag(name = "预约管理", description = "预约创建、查询、审核、签到、完成、取消与过期扫描")
public class ReservationController {

    private final ReservationService reservationService;

    @Operation(summary = "创建预约：Feign 校验用户与场馆，条件锁定场馆后保存待审核记录")
    @PostMapping
    public Result<ReservationVO> create(@Valid @RequestBody ReservationCreateDTO dto) {
        return Result.success(reservationService.create(dto));
    }

    @Operation(summary = "分页查询预约")
    @GetMapping
    public Result<PageResult<ReservationVO>> page(
            @RequestParam(value = "page", defaultValue = "1") @Min(1) Integer page,
            @RequestParam(value = "size", defaultValue = "10") @Min(1) @Max(100) Integer size,
            @RequestParam(value = "reservationNo", required = false) String reservationNo,
            @RequestParam(value = "userId", required = false) Long userId,
            @RequestParam(value = "venueId", required = false) Long venueId,
            @RequestParam(value = "status", required = false) String status) {
        return Result.success(reservationService.page(page, size, reservationNo, userId, venueId, status));
    }

    @Operation(summary = "查询预约详情（供 feedback-service Feign 调用）")
    @GetMapping("/{id}")
    public Result<ReservationVO> getById(@PathVariable("id") @Positive Long id) {
        return Result.success(reservationService.getById(id));
    }

    @Operation(summary = "管理员审核预约：PENDING_AUDIT -> APPROVED/CANCELLED，拒绝时解锁场馆")
    @PutMapping("/{id}/audit")
    public Result<ReservationVO> audit(
            @PathVariable("id") @Positive Long id,
            @RequestParam("pass") Boolean pass,
            @Parameter(description = "管理员ID，也可使用 operatorId 参数传入")
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(reservationService.audit(
                id, pass, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "预约签到：APPROVED -> CHECKED_IN")
    @PutMapping("/{id}/checkin")
    public Result<ReservationVO> checkin(
            @PathVariable("id") @Positive Long id,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(reservationService.checkin(
                id, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "完成预约：CHECKED_IN/APPROVED -> COMPLETED，并结束场馆")
    @PutMapping("/{id}/complete")
    public Result<ReservationVO> complete(
            @PathVariable("id") @Positive Long id,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(reservationService.complete(
                id, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "取消预约：PENDING_AUDIT/APPROVED -> CANCELLED，并解锁场馆")
    @PutMapping("/{id}/cancel")
    public Result<ReservationVO> cancel(
            @PathVariable("id") @Positive Long id,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(reservationService.cancel(
                id, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "手动触发过期预约扫描（定时任务也调用同一逻辑）")
    @PostMapping("/expire-scan")
    public Result<Integer> expireScan() {
        return Result.success(reservationService.expireScan());
    }

    private Long resolveOperatorId(Long headerOperatorId, Long operatorId) {
        Long resolved = headerOperatorId != null ? headerOperatorId : operatorId;
        if (resolved == null) {
            throw new BusinessException(403, "缺少操作人ID，请通过 X-User-Id 请求头或 operatorId 参数传入");
        }
        return resolved;
    }
}
