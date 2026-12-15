package com.campus.reservation.service;

import com.campus.reservation.common.Result;
import com.campus.reservation.dto.ReservationCreateDTO;
import com.campus.reservation.entity.Reservation;
import com.campus.reservation.exception.BusinessException;
import com.campus.reservation.feign.UserClient;
import com.campus.reservation.feign.VenueClient;
import com.campus.reservation.feign.dto.UserStatusDTO;
import com.campus.reservation.feign.dto.VenueDTO;
import com.campus.reservation.mapper.ReservationMapper;
import com.campus.reservation.service.impl.ReservationServiceImpl;
import com.campus.reservation.vo.ReservationVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.LocalDateTime;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class ReservationServiceTest {

    @Mock
    private ReservationMapper reservationMapper;
    @Mock
    private UserClient userClient;
    @Mock
    private VenueClient venueClient;

    private ReservationServiceImpl reservationService;

    @BeforeEach
    void setUp() {
        reservationService = new ReservationServiceImpl(reservationMapper, userClient, venueClient);
    }

    @Test
    @DisplayName("TC07 预约 AVAILABLE 场馆成功：场馆 LOCKED，预约 PENDING_AUDIT，金额取场馆服务")
    void tc07_createReservationSuccess() {
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 100)));
        when(venueClient.getVenue(2L)).thenReturn(Result.success(availableVenue(2L, 2L)));
        when(venueClient.lockVenue(eq(2L), anyString())).thenReturn(Result.success(true));
        when(reservationMapper.insert(any(Reservation.class))).thenAnswer(invocation -> {
            Reservation reservation = invocation.getArgument(0);
            reservation.setId(20L);
            return 1;
        });

        ReservationVO result = reservationService.create(createDto(1L, 2L));

        assertThat(result.getId()).isEqualTo(20L);
        assertThat(result.getStatus()).isEqualTo("PENDING_AUDIT");
        assertThat(result.getFeeSnapshot()).isEqualByComparingTo("120.00");
        assertThat(result.getVenueName()).isEqualTo("体育馆");
        verify(venueClient).lockVenue(eq(2L), anyString());
    }

    @Test
    @DisplayName("TC08 预约自己发布的场馆失败")
    void tc08_cannotReserveOwnVenue() {
        when(userClient.getUserStatus(2L)).thenReturn(Result.success(user(2L, 1, "TEACHER", 100)));
        when(venueClient.getVenue(2L)).thenReturn(Result.success(availableVenue(2L, 2L)));

        assertThatThrownBy(() -> reservationService.create(createDto(2L, 2L)))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("不能预约自己发布的场馆");
        verify(venueClient, never()).lockVenue(any(), anyString());
    }

    @Test
    @DisplayName("TC09 信用分不足 60 的用户预约失败")
    void tc09_lowCreditCannotReserve() {
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 59)));

        assertThatThrownBy(() -> reservationService.create(createDto(1L, 2L)))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("信用分不足60");
        verifyNoInteractions(venueClient);
    }

    @Test
    @DisplayName("TC10 预约审核通过并签到，状态变为 CHECKED_IN")
    void tc10_auditPassAndCheckin() {
        Reservation reservation = reservation(10L, "PENDING_AUDIT");
        when(reservationMapper.selectById(10L)).thenReturn(reservation);
        when(userClient.getUserStatus(3L)).thenReturn(Result.success(user(3L, 1, "ADMIN", 100)));
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 100)));
        when(reservationMapper.updateById(any(Reservation.class))).thenReturn(1);

        ReservationVO approved = reservationService.audit(10L, true, 3L);
        assertThat(approved.getStatus()).isEqualTo("APPROVED");

        ReservationVO checkedIn = reservationService.checkin(10L, 1L);
        assertThat(checkedIn.getStatus()).isEqualTo("CHECKED_IN");
    }

    @Test
    @DisplayName("TC11 预约完成，预约 COMPLETED，场馆 FINISHED")
    void tc11_completeReservationFinishesVenue() {
        Reservation reservation = reservation(10L, "CHECKED_IN");
        when(reservationMapper.selectById(10L)).thenReturn(reservation);
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 100)));
        when(reservationMapper.updateById(any(Reservation.class))).thenReturn(1);
        when(venueClient.finishVenue(2L, reservation.getReservationNo())).thenReturn(Result.success(true));

        ReservationVO result = reservationService.complete(10L, 1L);

        assertThat(result.getStatus()).isEqualTo("COMPLETED");
        verify(venueClient).finishVenue(2L, reservation.getReservationNo());
    }

    @Test
    @DisplayName("TC12 取消预约，预约 CANCELLED，场馆恢复 AVAILABLE")
    void tc12_cancelReservationUnlocksVenue() {
        Reservation reservation = reservation(10L, "APPROVED");
        when(reservationMapper.selectById(10L)).thenReturn(reservation);
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 100)));
        when(reservationMapper.updateById(any(Reservation.class))).thenReturn(1);
        when(venueClient.unlockVenue(2L, reservation.getReservationNo())).thenReturn(Result.success(true));

        ReservationVO result = reservationService.cancel(10L, 1L);

        assertThat(result.getStatus()).isEqualTo("CANCELLED");
        verify(venueClient).unlockVenue(2L, reservation.getReservationNo());
    }

    @Test
    @DisplayName("创建预约保存失败时释放属于本预约单号的场馆锁定")
    void createFailureCompensatesLock() {
        when(userClient.getUserStatus(1L)).thenReturn(Result.success(user(1L, 1, "STUDENT", 100)));
        when(venueClient.getVenue(2L)).thenReturn(Result.success(availableVenue(2L, 2L)));
        when(venueClient.lockVenue(eq(2L), anyString())).thenReturn(Result.success(true));
        when(reservationMapper.insert(any(Reservation.class))).thenThrow(new RuntimeException("db down"));

        assertThatThrownBy(() -> reservationService.create(createDto(1L, 2L)))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("已释放场馆锁定");

        ArgumentCaptor<String> reservationNoCaptor = ArgumentCaptor.forClass(String.class);
        verify(venueClient).lockVenue(eq(2L), reservationNoCaptor.capture());
        verify(venueClient).unlockVenue(2L, reservationNoCaptor.getValue());
    }

    private ReservationCreateDTO createDto(Long userId, Long venueId) {
        ReservationCreateDTO dto = new ReservationCreateDTO();
        dto.setUserId(userId);
        dto.setVenueId(venueId);
        dto.setStartTime(LocalDateTime.now().plusDays(1));
        dto.setEndTime(LocalDateTime.now().plusDays(1).plusHours(2));
        dto.setParticipants(10);
        return dto;
    }

    private UserStatusDTO user(Long id, int status, String role, int creditScore) {
        UserStatusDTO dto = new UserStatusDTO();
        dto.setId(id);
        dto.setStatus(status);
        dto.setRole(role);
        dto.setCreditScore(creditScore);
        return dto;
    }

    private VenueDTO availableVenue(Long id, Long publisherId) {
        VenueDTO dto = new VenueDTO();
        dto.setId(id);
        dto.setPublisherId(publisherId);
        dto.setName("体育馆");
        dto.setCapacity(200);
        dto.setFee(new BigDecimal("120.00"));
        dto.setStatus("AVAILABLE");
        return dto;
    }

    private Reservation reservation(Long id, String status) {
        Reservation reservation = new Reservation();
        reservation.setId(id);
        reservation.setReservationNo("RSV20261215TEST0001");
        reservation.setUserId(1L);
        reservation.setVenueId(2L);
        reservation.setVenueName("体育馆");
        reservation.setFeeSnapshot(new BigDecimal("120.00"));
        reservation.setStartTime(LocalDateTime.now().plusDays(1));
        reservation.setEndTime(LocalDateTime.now().plusDays(1).plusHours(2));
        reservation.setParticipants(10);
        reservation.setStatus(status);
        return reservation;
    }
}
