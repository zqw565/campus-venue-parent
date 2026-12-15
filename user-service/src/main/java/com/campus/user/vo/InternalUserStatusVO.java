package com.campus.user.vo;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class InternalUserStatusVO {

    private Long id;
    private Integer status;
    private String role;
    private Integer creditScore;
}
