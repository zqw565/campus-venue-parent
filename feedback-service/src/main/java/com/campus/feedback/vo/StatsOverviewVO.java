package com.campus.feedback.vo;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class StatsOverviewVO {

    private long totalReservations;
    private long totalVenues;
    private double checkinRate;
    private BigDecimal avgScore;
}
