package com.campus.feedback.service.impl;

import com.campus.feedback.common.Result;
import com.campus.feedback.entity.StatSnapshot;
import com.campus.feedback.exception.BusinessException;
import com.campus.feedback.feign.ReservationClient;
import com.campus.feedback.feign.VenueClient;
import com.campus.feedback.feign.dto.FeignPageResult;
import com.campus.feedback.feign.dto.ReservationDTO;
import com.campus.feedback.feign.dto.VenueDTO;
import com.campus.feedback.mapper.FeedbackMapper;
import com.campus.feedback.mapper.StatSnapshotMapper;
import com.campus.feedback.service.StatsService;
import com.campus.feedback.vo.ChartDataVO;
import com.campus.feedback.vo.ScoreCountVO;
import com.campus.feedback.vo.StatsOverviewVO;
import feign.FeignException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class StatsServiceImpl implements StatsService {

    private static final int PAGE_SIZE = 100;
    private static final int MAX_PAGES = 1000;
    private static final String CHECKED_IN = "CHECKED_IN";
    private static final String COMPLETED = "COMPLETED";

    private final FeedbackMapper feedbackMapper;
    private final StatSnapshotMapper statSnapshotMapper;
    private final ReservationClient reservationClient;
    private final VenueClient venueClient;

    @Override
    public StatsOverviewVO overview() {
        List<ReservationDTO> reservations = fetchAllReservations();
        List<VenueDTO> venues = fetchAllVenues();
        long attendedCount = reservations.stream()
                .filter(reservation -> CHECKED_IN.equals(reservation.getStatus())
                        || COMPLETED.equals(reservation.getStatus()))
                .count();
        double checkinRate = reservations.isEmpty()
                ? 0.0
                : BigDecimal.valueOf(attendedCount)
                .multiply(BigDecimal.valueOf(100))
                .divide(BigDecimal.valueOf(reservations.size()), 2, RoundingMode.HALF_UP)
                .doubleValue();
        BigDecimal avgScore = feedbackMapper.selectAverageScore();
        if (avgScore == null) {
            avgScore = BigDecimal.ZERO;
        }
        avgScore = avgScore.setScale(2, RoundingMode.HALF_UP);
        return new StatsOverviewVO(reservations.size(), venues.size(), checkinRate, avgScore);
    }

    @Override
    public ChartDataVO reservationTrend(int days) {
        if (days < 1 || days > 90) {
            throw new BusinessException("days 必须在1~90之间");
        }
        LocalDate today = LocalDate.now();
        LocalDate startDate = today.minusDays(days - 1L);
        Map<LocalDate, Long> dailyCounts = new LinkedHashMap<>();
        for (int i = 0; i < days; i++) {
            dailyCounts.put(startDate.plusDays(i), 0L);
        }
        for (ReservationDTO reservation : fetchAllReservations()) {
            if (reservation.getCreateTime() == null) {
                continue;
            }
            LocalDate date = reservation.getCreateTime().toLocalDate();
            if (!date.isBefore(startDate) && !date.isAfter(today)) {
                dailyCounts.merge(date, 1L, Long::sum);
            }
        }
        List<String> categories = dailyCounts.keySet().stream()
                .map(DateTimeFormatter.ISO_LOCAL_DATE::format)
                .toList();
        List<Long> values = new ArrayList<>(dailyCounts.values());
        return new ChartDataVO(categories, values);
    }

    @Override
    public ChartDataVO venueUsage() {
        List<VenueDTO> venues = fetchAllVenues();
        Map<Long, Long> usage = new HashMap<>();
        for (ReservationDTO reservation : fetchAllReservations()) {
            if (reservation.getVenueId() != null) {
                usage.merge(reservation.getVenueId(), 1L, Long::sum);
            }
        }
        List<String> categories = venues.stream().map(VenueDTO::getName).toList();
        List<Long> values = venues.stream()
                .map(venue -> usage.getOrDefault(venue.getId(), 0L))
                .toList();
        return new ChartDataVO(categories, values);
    }

    @Override
    public ChartDataVO scoreDistribution() {
        Map<Integer, Long> counts = new HashMap<>();
        for (ScoreCountVO row : feedbackMapper.countByScore()) {
            if (row.getScore() != null) {
                counts.put(row.getScore(), row.getTotal() == null ? 0L : row.getTotal());
            }
        }
        List<String> categories = new ArrayList<>();
        List<Long> values = new ArrayList<>();
        for (int score = 1; score <= 5; score++) {
            categories.add(score + "分");
            values.add(counts.getOrDefault(score, 0L));
        }
        return new ChartDataVO(categories, values);
    }

    @Override
    public int generateSnapshot() {
        LocalDate today = LocalDate.now();
        List<VenueDTO> venues = fetchAllVenues();
        List<ReservationDTO> reservations = fetchAllReservations();
        for (VenueDTO venue : venues) {
            int reservationCount = 0;
            int checkinCount = 0;
            for (ReservationDTO reservation : reservations) {
                if (!venue.getId().equals(reservation.getVenueId())) {
                    continue;
                }
                reservationCount++;
                if (CHECKED_IN.equals(reservation.getStatus())
                        || COMPLETED.equals(reservation.getStatus())) {
                    checkinCount++;
                }
            }
            BigDecimal avgScore = feedbackMapper.selectAverageScoreByVenue(venue.getId());
            if (avgScore != null) {
                avgScore = avgScore.setScale(2, RoundingMode.HALF_UP);
            }
            StatSnapshot snapshot = new StatSnapshot();
            snapshot.setStatDate(today);
            snapshot.setVenueId(venue.getId());
            snapshot.setReservationCount(reservationCount);
            snapshot.setCheckinCount(checkinCount);
            snapshot.setAvgScore(avgScore);
            statSnapshotMapper.upsert(snapshot);
        }
        return venues.size();
    }

    private List<ReservationDTO> fetchAllReservations() {
        List<ReservationDTO> all = new ArrayList<>();
        for (int page = 1; page <= MAX_PAGES; page++) {
            Result<FeignPageResult<ReservationDTO>> response;
            try {
                response = reservationClient.listReservations(page, PAGE_SIZE);
            } catch (FeignException exception) {
                throw new BusinessException(503, "预约服务暂不可用，无法聚合统计数据");
            }
            FeignPageResult<ReservationDTO> data = requirePageData(response, "预约");
            List<ReservationDTO> records = data.getRecords();
            if (records == null || records.isEmpty()) {
                break;
            }
            all.addAll(records);
            if (all.size() >= data.getTotal() || records.size() < PAGE_SIZE) {
                break;
            }
        }
        return all;
    }

    private List<VenueDTO> fetchAllVenues() {
        List<VenueDTO> all = new ArrayList<>();
        for (int page = 1; page <= MAX_PAGES; page++) {
            Result<FeignPageResult<VenueDTO>> response;
            try {
                response = venueClient.listVenues(page, PAGE_SIZE);
            } catch (FeignException exception) {
                throw new BusinessException(503, "场馆服务暂不可用，无法聚合统计数据");
            }
            FeignPageResult<VenueDTO> data = requirePageData(response, "场馆");
            List<VenueDTO> records = data.getRecords();
            if (records == null || records.isEmpty()) {
                break;
            }
            all.addAll(records);
            if (all.size() >= data.getTotal() || records.size() < PAGE_SIZE) {
                break;
            }
        }
        return all;
    }

    private <T> FeignPageResult<T> requirePageData(Result<FeignPageResult<T>> response, String resourceName) {
        if (response == null || response.getCode() != 200 || response.getData() == null) {
            throw new BusinessException(503, resourceName + "服务统计聚合失败");
        }
        return response.getData();
    }
}
