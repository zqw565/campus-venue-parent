package com.campus.reservation.feign.dto;

import lombok.Data;

@Data
public class UserStatusDTO {

    private Long id;
    private Integer status;
    private String role;
    private Integer creditScore;
}
