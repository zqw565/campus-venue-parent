package com.campus.feedback.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.campus.feedback.common.Result;
import com.campus.feedback.feign.ReservationClient;
import com.campus.feedback.feign.VenueClient;
import com.campus.feedback.feign.dto.FeignPageResult;
import com.campus.feedback.feign.dto.ReservationDTO;
import com.campus.feedback.feign.dto.VenueDTO;
import com.campus.feedback.mapper.FeedbackMapper;
import com.campus.feedback.mapper.StatSnapshotMapper;
import com.campus.feedback.service.impl.StatsServiceImpl;
import com.campus.feedback.vo.StatsOverviewVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class StatsServiceTest {

    @Mock
    private FeedbackMapper feedbackMapper;
    @Mock
    private StatSnapshotMapper statSnapshotMapper;
    @Mock
    private ReservationClient reservationClient;
    @Mock
    private VenueClient venueClient;

    private StatsServiceImpl statsService;

    @BeforeEach
    void setUp() {
        statsService = new StatsServiceImpl(
                feedbackMapper, statSnapshotMapper, reservationClient, venueClient);
    }

    @Test
    @DisplayName("TC15 统计概览接口返回 ECharts 可用的概览 JSON 数据")
    void tc15_overviewReturnsEchartsFriendlyData() {
        ReservationDTO reservation = new ReservationDTO();
        reservation.setId(1L);
        reservation.setVenueId(2L);
        reservation.setStatus("COMPLETED");
        reservation.setCreateTime(LocalDateTime.now());

        VenueDTO venue = new VenueDTO();
        venue.setId(2L);
        venue.setName("体育馆");

        FeignPageResult<ReservationDTO> reservationPage = new FeignPageResult<>();
        reservationPage.setRecords(List.of(reservation));
        reservationPage.setTotal(1);
        reservationPage.setPage(1);
        reservationPage.setSize(100);
        reservationPage.setPages(1);

        FeignPageResult<VenueDTO> venuePage = new FeignPageResult<>();
        venuePage.setRecords(List.of(venue));
        venuePage.setTotal(1);
        venuePage.setPage(1);
        venuePage.setSize(100);
        venuePage.setPages(1);

        when(reservationClient.listReservations(1, 100))
                .thenReturn(Result.success(reservationPage));
        when(venueClient.listVenues(1, 100)).thenReturn(Result.success(venuePage));
        when(feedbackMapper.selectAverageScore()).thenReturn(new BigDecimal("4.50"));

        StatsOverviewVO result = statsService.overview();

        assertThat(result.getTotalReservations()).isEqualTo(1);
        assertThat(result.getTotalVenues()).isEqualTo(1);
        assertThat(result.getCheckinRate()).isEqualTo(100.0);
        assertThat(result.getAvgScore()).isEqualByComparingTo("4.50");

        JsonNode json = new ObjectMapper().valueToTree(Result.success(result));
        assertThat(json.path("code").asInt()).isEqualTo(200);
        assertThat(json.path("data").path("totalReservations").asLong()).isEqualTo(1);
        assertThat(json.path("data").path("totalVenues").asLong()).isEqualTo(1);
        assertThat(json.path("data").path("checkinRate").asDouble()).isEqualTo(100.0);
        assertThat(json.path("data").path("avgScore").decimalValue()).isEqualByComparingTo("4.50");
    }
}
