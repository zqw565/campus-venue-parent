package com.campus.user.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
@Schema(description = "用户注册请求")
public class UserRegisterDTO {

    @NotBlank(message = "用户名不能为空")
    @Size(max = 50, message = "用户名长度不能超过50")
    @Schema(description = "用户名", example = "student2")
    private String username;

    @NotBlank(message = "密码不能为空")
    @Size(min = 6, max = 64, message = "密码长度必须为6~64位")
    @Schema(description = "密码（明文提交，服务端使用 BCrypt 加密存储）", example = "123456")
    private String password;

    @Size(max = 50, message = "真实姓名长度不能超过50")
    @Schema(description = "真实姓名", example = "王五")
    private String realName;

    @Size(max = 30, message = "学号/工号长度不能超过30")
    @Schema(description = "学号或工号", example = "2021002")
    private String studentNo;

    @Size(max = 100, message = "学院长度不能超过100")
    @Schema(description = "学院", example = "计算机学院")
    private String college;

    @Size(max = 20, message = "手机号长度不能超过20")
    @Pattern(regexp = "^$|^1[3-9]\\d{9}$", message = "手机号格式不正确")
    @Schema(description = "手机号", example = "13800138000")
    private String phone;

    @Pattern(regexp = "^(STUDENT|TEACHER|ORGANIZER|ADMIN)$", message = "角色必须是 STUDENT/TEACHER/ORGANIZER/ADMIN")
    @Schema(description = "角色，未传时默认为 STUDENT", example = "STUDENT")
    private String role;
}
