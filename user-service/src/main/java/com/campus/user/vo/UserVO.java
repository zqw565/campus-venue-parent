package com.campus.user.vo;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@Schema(description = "脱敏用户信息（不包含密码）")
public class UserVO {

    private Long id;
    private String username;
    private String realName;
    private String studentNo;
    private String college;
    private String phone;
    private String role;
    private Integer creditScore;
    private Integer status;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
