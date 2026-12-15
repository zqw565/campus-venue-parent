package com.campus.feedback.service;

import com.campus.feedback.common.Result;
import com.campus.feedback.dto.FeedbackCreateDTO;
import com.campus.feedback.entity.Feedback;
import com.campus.feedback.exception.BusinessException;
import com.campus.feedback.feign.ReservationClient;
import com.campus.feedback.feign.VenueClient;
import com.campus.feedback.feign.dto.ReservationDTO;
import com.campus.feedback.feign.dto.VenueDTO;
import com.campus.feedback.mapper.FeedbackMapper;
import com.campus.feedback.service.impl.FeedbackServiceImpl;
import com.campus.feedback.vo.FeedbackVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class FeedbackServiceTest {

    @Mock
    private FeedbackMapper feedbackMapper;
    @Mock
    private ReservationClient reservationClient;
    @Mock
    private VenueClient venueClient;

    private FeedbackServiceImpl feedbackService;

    @BeforeEach
    void setUp() {
        feedbackService = new FeedbackServiceImpl(feedbackMapper, reservationClient, venueClient);
    }

    @Test
    @DisplayName("TC13 对未完成预约评价失败")
    void tc13_feedbackOnUnfinishedReservationFails() {
        when(reservationClient.getReservation(10L))
                .thenReturn(Result.success(reservation(10L, 1L, 2L, "APPROVED")));

        assertThatThrownBy(() -> feedbackService.create(feedbackDto(10L, 1L, 5)))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("仅已完成的预约可以评价");
        verify(feedbackMapper, never()).insert(any(Feedback.class));
    }

    @Test
    @DisplayName("TC14 对已完成预约评价成功，venueId 取自预约详情")
    void tc14_feedbackOnCompletedReservationSucceeds() {
        when(reservationClient.getReservation(10L))
                .thenReturn(Result.success(reservation(10L, 1L, 2L, "COMPLETED")));
        when(venueClient.getVenue(2L)).thenReturn(Result.success(venue(2L)));
        when(feedbackMapper.selectCount(any())).thenReturn(0L);
        when(feedbackMapper.insert(any(Feedback.class))).thenAnswer(invocation -> {
            Feedback feedback = invocation.getArgument(0);
            feedback.setId(100L);
            return 1;
        });

        FeedbackVO result = feedbackService.create(feedbackDto(10L, 1L, 5));

        assertThat(result.getId()).isEqualTo(100L);
        assertThat(result.getVenueId()).isEqualTo(2L);
        assertThat(result.getScore()).isEqualTo(5);
        verify(feedbackMapper).insert(any(Feedback.class));
    }

    private FeedbackCreateDTO feedbackDto(Long reservationId, Long userId, int score) {
        FeedbackCreateDTO dto = new FeedbackCreateDTO();
        dto.setReservationId(reservationId);
        dto.setUserId(userId);
        dto.setScore(score);
        dto.setContent("场馆环境很好，组织有序。");
        return dto;
    }

    private ReservationDTO reservation(Long id, Long userId, Long venueId, String status) {
        ReservationDTO dto = new ReservationDTO();
        dto.setId(id);
        dto.setUserId(userId);
        dto.setVenueId(venueId);
        dto.setStatus(status);
        return dto;
    }

    private VenueDTO venue(Long id) {
        VenueDTO dto = new VenueDTO();
        dto.setId(id);
        dto.setName("体育馆");
        dto.setStatus("AVAILABLE");
        return dto;
    }
}
