package com.campus.user.controller;

import com.campus.user.common.PageResult;
import com.campus.user.common.Result;
import com.campus.user.dto.UserLoginDTO;
import com.campus.user.dto.UserRegisterDTO;
import com.campus.user.dto.UserUpdateDTO;
import com.campus.user.exception.BusinessException;
import com.campus.user.service.UserService;
import com.campus.user.vo.InternalUserStatusVO;
import com.campus.user.vo.UserVO;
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
@RequestMapping("/api/users")
@RequiredArgsConstructor
@Tag(name = "用户管理", description = "用户注册、登录、资料、状态、信用分与分页查询")
public class UserController {

    private final UserService userService;

    @Operation(summary = "用户注册")
    @PostMapping("/register")
    public Result<UserVO> register(@Valid @RequestBody UserRegisterDTO dto) {
        return Result.success(userService.register(dto));
    }

    @Operation(summary = "用户登录")
    @PostMapping("/login")
    public Result<UserVO> login(@Valid @RequestBody UserLoginDTO dto) {
        return Result.success(userService.login(dto));
    }

    @Operation(summary = "查询用户详情（脱敏）")
    @GetMapping("/{id}")
    public Result<UserVO> getById(@PathVariable("id") @Positive Long id) {
        return Result.success(userService.getById(id));
    }

    @Operation(summary = "修改用户资料")
    @PutMapping("/{id}")
    public Result<UserVO> update(@PathVariable("id") @Positive Long id,
                                 @Valid @RequestBody UserUpdateDTO dto) {
        return Result.success(userService.update(id, dto));
    }

    @Operation(summary = "管理员修改用户启用状态")
    @PutMapping("/{id}/status")
    public Result<UserVO> updateStatus(
            @PathVariable("id") @Positive Long id,
            @RequestParam("status") @Min(0) @Max(1) Integer status,
            @Parameter(description = "管理员用户ID，也可使用 operatorId 参数传入")
            @RequestHeader(value = "X-User-Id", required = false) Long headerOperatorId,
            @Parameter(description = "管理员用户ID")
            @RequestParam(value = "operatorId", required = false) Long operatorId) {
        return Result.success(userService.updateStatus(id, status, resolveOperatorId(headerOperatorId, operatorId)));
    }

    @Operation(summary = "内部接口：查询用户状态、角色与信用分")
    @GetMapping("/{id}/status")
    public Result<InternalUserStatusVO> getStatus(@PathVariable("id") @Positive Long id) {
        return Result.success(userService.getStatus(id));
    }

    @Operation(summary = "内部接口：扣减信用分，最低为0")
    @PutMapping("/{id}/credit/deduct")
    public Result<UserVO> deductCredit(
            @PathVariable("id") @Positive Long id,
            @RequestParam(value = "points", defaultValue = "5") @Min(1) @Max(100) Integer points) {
        return Result.success(userService.deductCredit(id, points));
    }

    @Operation(summary = "分页查询用户")
    @GetMapping
    public Result<PageResult<UserVO>> page(
            @RequestParam(value = "page", defaultValue = "1") @Min(1) Integer page,
            @RequestParam(value = "size", defaultValue = "10") @Min(1) @Max(100) Integer size,
            @RequestParam(value = "username", required = false) String username,
            @RequestParam(value = "role", required = false) String role,
            @RequestParam(value = "status", required = false) Integer status) {
        return Result.success(userService.page(page, size, username, role, status));
    }

    private Long resolveOperatorId(Long headerOperatorId, Long operatorId) {
        Long resolved = headerOperatorId != null ? headerOperatorId : operatorId;
        if (resolved == null) {
            throw new BusinessException(403, "缺少操作人ID，请通过 X-User-Id 请求头或 operatorId 参数传入");
        }
        return resolved;
    }
}
