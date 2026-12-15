package com.campus.user.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
@Schema(description = "用户资料修改请求")
public class UserUpdateDTO {

    @Size(max = 50, message = "真实姓名长度不能超过50")
    @Schema(description = "真实姓名", example = "张三")
    private String realName;

    @Size(max = 100, message = "学院长度不能超过100")
    @Schema(description = "学院", example = "计算机学院")
    private String college;

    @Size(max = 20, message = "手机号长度不能超过20")
    @Pattern(regexp = "^$|^1[3-9]\\d{9}$", message = "手机号格式不正确")
    @Schema(description = "手机号", example = "13800138000")
    private String phone;
}
