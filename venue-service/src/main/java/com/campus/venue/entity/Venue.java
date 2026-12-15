package com.campus.venue.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("venue")
public class Venue {

    @TableId(type = IdType.AUTO)
    private Long id;
    private Long publisherId;
    private Long categoryId;
    private String name;
    private String venueType;
    private String location;
    private String description;
    private Integer capacity;
    private BigDecimal fee;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private String status;
    private String lockedReservationNo;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
