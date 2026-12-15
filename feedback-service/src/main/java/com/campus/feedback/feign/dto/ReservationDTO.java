package com.campus.feedback.feign.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class ReservationDTO {

    private Long id;
    private String reservationNo;
    private Long userId;
    private Long venueId;
    private String venueName;
    private BigDecimal feeSnapshot;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private Integer participants;
    private String status;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
