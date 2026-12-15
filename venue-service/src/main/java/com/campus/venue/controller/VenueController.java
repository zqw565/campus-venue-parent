package com.campus.venue.controller;

import com.campus.venue.common.PageResult;
import com.campus.venue.common.Result;
import com.campus.venue.dto.VenueCreateDTO;
import com.campus.venue.dto.VenueUpdateDTO;
import com.campus.venue.exception.BusinessException;
import com.campus.venue.service.VenueService;
import com.campus.venue.vo.VenueVO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Positive;
import lombok.RequiredArgsConstructor;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;

@Validated
@RestController
@RequestMapping("/api/venues")
@RequiredArgsConstructor
@Tag(name = "场馆管理", description = "场馆发布、查询、修改、审核、下架及锁定接口")
public class VenueController {

    private final VenueService venueService;

    @Operation(summary = "发布场馆/活动，初始状态 PENDING_AUDIT")
    @PostMapping
    public Result<VenueVO> create(@Valid @RequestBody VenueCreateDTO dto) {
        return Result.success(venueService.createVenue(dto));
    }

    @Operation(summary = "分页查询场馆")
    @GetMapping
    public Result<PageResult<VenueVO>> page(
            @RequestParam(value = "page", defaultValue = "1") @Min(1) Integer page,
            @RequestParam(value = "size", defaultValue = "10") @Min(1) @Max(100) Integer size,
            @RequestParam(value = "name", required = false) String name,
            @RequestParam(value = "categoryId", required = false) Long categoryId,
            @RequestParam(value = "status", required = false) String status,
            @RequestParam(value = "minFee", required = false) @DecimalMin("0.00") BigDecimal minFee,
            @RequestParam(value = "maxFee", required = false) @DecimalMin("0.00") BigDecimal maxFee) {
        return Result.success(venueService.page(page, size, name, categoryId, status, minFee, maxFee));
    }

    @Operation(summary = "查询场馆详情（供其他服务 Feign 调用）")
    @GetMapping("/{id}")
    public Result<VenueVO> getById(@PathVariable("id") @Positive Long id) {
        return Result.success(venueService.getById(id));
    }

    @Operation(summary = "修改场馆，校验发布者或管理员权限及状态")
    @PutMapping("/{id}")
    public Result<VenueVO> update(
            @PathVariable("id") @Positive Long id,
            @Valid @RequestBody VenueUpdateDTO dto,
            @Parameter(description = "操作人ID，也可使用 operatorId 参数传入")
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(venueService.updateVenue(
                id, dto, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "删除或下架场馆，校验发布者或管理员权限")
    @DeleteMapping("/{id}")
    public Result<Void> delete(
            @PathVariable("id") @Positive Long id,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        venueService.deleteVenue(id, resolveOperatorId(headerOperatorId, operatorId));
        return Result.success();
    }

    @Operation(summary = "管理员审核场馆：PENDING_AUDIT -> AVAILABLE/OFFLINE")
    @PutMapping("/{id}/audit")
    public Result<VenueVO> audit(
            @PathVariable("id") @Positive Long id,
            @RequestParam("pass") Boolean pass,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(venueService.auditVenue(
                id, pass, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "下架场馆：仅 AVAILABLE -> OFFLINE")
    @PutMapping("/{id}/offline")
    public Result<VenueVO> offline(
            @PathVariable("id") @Positive Long id,
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(venueService.offlineVenue(
                id, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "内部接口：条件锁定场馆，仅 AVAILABLE 可锁定")
    @PutMapping("/{id}/lock")
    public Result<Boolean> lock(
            @PathVariable("id") @Positive Long id,
            @RequestParam("reservationNo") String reservationNo) {
        return Result.success(venueService.lockVenue(id, reservationNo));
    }

    @Operation(summary = "内部接口：条件解锁场馆，仅锁定单号匹配时可解锁")
    @PutMapping("/{id}/unlock")
    public Result<Boolean> unlock(
            @PathVariable("id") @Positive Long id,
            @RequestParam("reservationNo") String reservationNo) {
        return Result.success(venueService.unlockVenue(id, reservationNo));
    }

    @Operation(summary = "内部接口：条件结束场馆，仅锁定单号匹配时更新 FINISHED")
    @PutMapping("/{id}/finish")
    public Result<Boolean> finish(
            @PathVariable("id") @Positive Long id,
            @RequestParam("reservationNo") String reservationNo) {
        return Result.success(venueService.finishVenue(id, reservationNo));
    }

    private Long resolveOperatorId(Long headerOperatorId, Long operatorId) {
        Long resolved = headerOperatorId != null ? headerOperatorId : operatorId;
        if (resolved == null) {
            throw new BusinessException(403, "缺少操作人ID，请通过 X-User-Id 请求头或 operatorId 参数传入");
        }
        return resolved;
    }
}
