package com.campus.feedback.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

@Data
@TableName("stat_snapshot")
public class StatSnapshot {

    @TableId(type = IdType.AUTO)
    private Long id;
    private LocalDate statDate;
    private Long venueId;
    private Integer reservationCount;
    private Integer checkinCount;
    private BigDecimal avgScore;
    private LocalDateTime createTime;
}
