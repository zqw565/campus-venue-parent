package com.campus.feedback.service;

import com.campus.feedback.vo.ChartDataVO;
import com.campus.feedback.vo.StatsOverviewVO;

public interface StatsService {

    StatsOverviewVO overview();

    ChartDataVO reservationTrend(int days);

    ChartDataVO venueUsage();

    ChartDataVO scoreDistribution();

    int generateSnapshot();
}
