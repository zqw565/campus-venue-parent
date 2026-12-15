package com.campus.reservation.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("reservation")
public class Reservation {

    @TableId(type = IdType.AUTO)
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
