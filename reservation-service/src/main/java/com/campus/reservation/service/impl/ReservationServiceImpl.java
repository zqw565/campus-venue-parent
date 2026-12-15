package com.campus.reservation.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.campus.reservation.common.PageResult;
import com.campus.reservation.common.Result;
import com.campus.reservation.dto.ReservationCreateDTO;
import com.campus.reservation.entity.Reservation;
import com.campus.reservation.exception.BusinessException;
import com.campus.reservation.feign.UserClient;
import com.campus.reservation.feign.VenueClient;
import com.campus.reservation.feign.dto.UserStatusDTO;
import com.campus.reservation.feign.dto.VenueDTO;
import com.campus.reservation.mapper.ReservationMapper;
import com.campus.reservation.service.ReservationService;
import com.campus.reservation.vo.ReservationVO;
import feign.FeignException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class ReservationServiceImpl implements ReservationService {

    private static final String PENDING_AUDIT = "PENDING_AUDIT";
    private static final String APPROVED = "APPROVED";
    private static final String CANCELLED = "CANCELLED";
    private static final String CHECKED_IN = "CHECKED_IN";
    private static final String COMPLETED = "COMPLETED";

    private static final String AVAILABLE = "AVAILABLE";
    private static final String LOCKED = "LOCKED";
    private static final String FINISHED = "FINISHED";

    private static final DateTimeFormatter NUMBER_TIME_FORMAT =
            DateTimeFormatter.ofPattern("yyyyMMddHHmmssSSS");

    private final ReservationMapper reservationMapper;
    private final UserClient userClient;
    private final VenueClient venueClient;

    @Value("${reservation.audit-timeout-minutes:30}")
    private long auditTimeoutMinutes = 30;

    @Value("${reservation.checkin-timeout-minutes:30}")
    private long checkinTimeoutMinutes = 30;

    @Override
    public ReservationVO create(ReservationCreateDTO dto) {
        UserStatusDTO user = requireActiveUser(dto.getUserId(), "预约人");
        if (user.getCreditScore() == null || user.getCreditScore() < 60) {
            throw new BusinessException(403, "信用分不足60分，无法创建预约");
        }

        VenueDTO venue = requireVenue(dto.getVenueId());
        if (!AVAILABLE.equals(venue.getStatus())) {
            throw new BusinessException(409, "场馆当前状态为 " + venue.getStatus() + "，不可预约");
        }
        if (Objects.equals(venue.getPublisherId(), dto.getUserId())) {
            throw new BusinessException(400, "不能预约自己发布的场馆");
        }
        validateReservationTime(dto.getStartTime(), dto.getEndTime());
        if (dto.getParticipants() == null || dto.getParticipants() < 1) {
            throw new BusinessException("参与人数必须大于等于1");
        }
        if (venue.getCapacity() != null && dto.getParticipants() > venue.getCapacity()) {
            throw new BusinessException("参与人数不能超过场馆容量 " + venue.getCapacity());
        }

        String reservationNo = generateReservationNo();
        acquireVenueLock(dto.getVenueId(), reservationNo);

        Reservation reservation = new Reservation();
        reservation.setReservationNo(reservationNo);
        reservation.setUserId(dto.getUserId());
        reservation.setVenueId(dto.getVenueId());
        reservation.setVenueName(venue.getName());
        reservation.setFeeSnapshot(venue.getFee() == null ? BigDecimal.ZERO : venue.getFee());
        reservation.setStartTime(dto.getStartTime());
        reservation.setEndTime(dto.getEndTime());
        reservation.setParticipants(dto.getParticipants());
        reservation.setStatus(PENDING_AUDIT);

        try {
            if (reservationMapper.insert(reservation) != 1) {
                throw new IllegalStateException("预约记录写入行数为0");
            }
        } catch (Exception exception) {
            log.error("预约保存失败，开始释放场馆锁定 reservationNo={}, venueId={}",
                    reservationNo, dto.getVenueId(), exception);
            bestEffortUnlock(dto.getVenueId(), reservationNo);
            throw new BusinessException(500, "预约保存失败，已释放场馆锁定，请稍后重试");
        }

        LocalDateTime now = LocalDateTime.now();
        reservation.setCreateTime(now);
        reservation.setUpdateTime(now);
        return toVO(reservation);
    }

    @Override
    public PageResult<ReservationVO> page(int page, int size, String reservationNo,
                                          Long userId, Long venueId, String status) {
        int pageNo = Math.max(page, 1);
        int pageSize = Math.min(Math.max(size, 1), 100);
        LambdaQueryWrapper<Reservation> wrapper = Wrappers.lambdaQuery();
        wrapper.eq(StringUtils.hasText(reservationNo), Reservation::getReservationNo,
                        reservationNo == null ? null : reservationNo.trim())
                .eq(userId != null, Reservation::getUserId, userId)
                .eq(venueId != null, Reservation::getVenueId, venueId)
                .eq(StringUtils.hasText(status), Reservation::getStatus,
                        status == null ? null : status.trim().toUpperCase(Locale.ROOT))
                .orderByDesc(Reservation::getCreateTime)
                .orderByDesc(Reservation::getId);
        Page<Reservation> result = reservationMapper.selectPage(new Page<>(pageNo, pageSize), wrapper);
        List<ReservationVO> records = result.getRecords().stream().map(this::toVO).toList();
        return PageResult.of(result, records);
    }

    @Override
    public ReservationVO getById(Long id) {
        return toVO(requireReservation(id));
    }

    @Override
    public ReservationVO audit(Long id, boolean pass, Long operatorId) {
        UserStatusDTO operator = requireActiveUser(operatorId, "审核人");
        if (!"ADMIN".equals(operator.getRole())) {
            throw new BusinessException(403, "仅管理员可以审核预约");
        }
        Reservation reservation = requireReservation(id);
        if (!PENDING_AUDIT.equals(reservation.getStatus())) {
            throw new BusinessException(409, "仅待审核预约可以执行审核");
        }
        if (pass) {
            updateReservationStatus(reservation, APPROVED);
        } else {
            updateStatusWithVenueRelease(reservation, CANCELLED);
        }
        return toVO(reservation);
    }

    @Override
    public ReservationVO checkin(Long id, Long operatorId) {
        Reservation reservation = requireReservation(id);
        UserStatusDTO operator = requireOperator(operatorId);
        assertOwnerOrAdmin(reservation, operator);
        if (!APPROVED.equals(reservation.getStatus())) {
            throw new BusinessException(409, "仅已审核通过的预约可以签到");
        }
        updateReservationStatus(reservation, CHECKED_IN);
        return toVO(reservation);
    }

    @Override
    public ReservationVO complete(Long id, Long operatorId) {
        Reservation reservation = requireReservation(id);
        UserStatusDTO operator = requireOperator(operatorId);
        assertOwnerOrAdmin(reservation, operator);
        if (!CHECKED_IN.equals(reservation.getStatus()) && !APPROVED.equals(reservation.getStatus())) {
            throw new BusinessException(409, "仅已签到或已审核通过的预约可以完成");
        }
        updateStatusWithVenueFinish(reservation, COMPLETED);
        return toVO(reservation);
    }

    @Override
    public ReservationVO cancel(Long id, Long operatorId) {
        Reservation reservation = requireReservation(id);
        UserStatusDTO operator = requireOperator(operatorId);
        assertOwnerOrAdmin(reservation, operator);
        if (!PENDING_AUDIT.equals(reservation.getStatus()) && !APPROVED.equals(reservation.getStatus())) {
            throw new BusinessException(409, "仅待审核或已审核通过的预约可以取消");
        }
        updateStatusWithVenueRelease(reservation, CANCELLED);
        return toVO(reservation);
    }

    @Override
    public int expireScan() {
        LocalDateTime now = LocalDateTime.now();
        LocalDateTime auditCutoff = now.minusMinutes(auditTimeoutMinutes);
        LocalDateTime checkinCutoff = now.minusMinutes(checkinTimeoutMinutes);

        LambdaQueryWrapper<Reservation> wrapper = Wrappers.lambdaQuery();
        wrapper.and(condition -> condition
                        .eq(Reservation::getStatus, PENDING_AUDIT)
                        .lt(Reservation::getCreateTime, auditCutoff)
                        .or(next -> next
                                .eq(Reservation::getStatus, APPROVED)
                                .lt(Reservation::getStartTime, checkinCutoff)))
                .orderByAsc(Reservation::getId)
                .last("LIMIT 200");

        List<Reservation> expiredReservations = reservationMapper.selectList(wrapper);
        int cancelledCount = 0;
        for (Reservation reservation : expiredReservations) {
            try {
                updateStatusWithVenueRelease(reservation, CANCELLED);
                cancelledCount++;
            } catch (Exception exception) {
                log.error("自动取消过期预约失败 id={}, reservationNo={}",
                        reservation.getId(), reservation.getReservationNo(), exception);
            }
        }
        return cancelledCount;
    }

    private void acquireVenueLock(Long venueId, String reservationNo) {
        Result<Boolean> lockResult;
        try {
            lockResult = venueClient.lockVenue(venueId, reservationNo);
            if (lockResult != null && lockResult.getCode() == 200) {
                if (Boolean.TRUE.equals(lockResult.getData())) {
                    return;
                }
                throw new BusinessException(409, "场馆不可预约或已被其他预约锁定");
            }
            if (isVenueLockedBy(venueId, reservationNo)) {
                return;
            }
            bestEffortUnlock(venueId, reservationNo);
            throw new BusinessException(503, "场馆锁定结果不确定，已尝试补偿解锁，请稍后重试");
        } catch (BusinessException exception) {
            throw exception;
        } catch (Exception exception) {
            log.warn("锁定场馆调用异常，先查询锁定状态 venueId={}, reservationNo={}",
                    venueId, reservationNo, exception);
            if (isVenueLockedBy(venueId, reservationNo)) {
                return;
            }
            bestEffortUnlock(venueId, reservationNo);
            throw new BusinessException(503, "锁定场馆超时或结果不确定，已尝试补偿解锁，请稍后重试");
        }
    }

    private boolean isVenueLockedBy(Long venueId, String reservationNo) {
        try {
            Result<VenueDTO> response = venueClient.getVenue(venueId);
            if (response == null || response.getCode() != 200 || response.getData() == null) {
                return false;
            }
            VenueDTO venue = response.getData();
            return LOCKED.equals(venue.getStatus())
                    && Objects.equals(reservationNo, venue.getLockedReservationNo());
        } catch (Exception exception) {
            log.warn("查询场馆锁定状态失败 venueId={}, reservationNo={}",
                    venueId, reservationNo, exception);
            return false;
        }
    }

    private void bestEffortUnlock(Long venueId, String reservationNo) {
        try {
            venueClient.unlockVenue(venueId, reservationNo);
        } catch (Exception exception) {
            log.error("补偿解锁调用失败 venueId={}, reservationNo={}", venueId, reservationNo, exception);
        }
    }

    private void updateStatusWithVenueRelease(Reservation reservation, String targetStatus) {
        String originalStatus = reservation.getStatus();
        updateReservationStatus(reservation, targetStatus);
        try {
            releaseVenueOrThrow(reservation.getVenueId(), reservation.getReservationNo());
        } catch (RuntimeException exception) {
            reservation.setStatus(originalStatus);
            try {
                reservationMapper.updateById(reservation);
            } catch (Exception rollbackException) {
                log.error("预约状态回滚失败 id={}, originalStatus={}",
                        reservation.getId(), originalStatus, rollbackException);
            }
            throw exception;
        }
    }

    private void updateStatusWithVenueFinish(Reservation reservation, String targetStatus) {
        String originalStatus = reservation.getStatus();
        updateReservationStatus(reservation, targetStatus);
        try {
            finishVenueOrThrow(reservation.getVenueId(), reservation.getReservationNo());
        } catch (RuntimeException exception) {
            reservation.setStatus(originalStatus);
            try {
                reservationMapper.updateById(reservation);
            } catch (Exception rollbackException) {
                log.error("预约状态回滚失败 id={}, originalStatus={}",
                        reservation.getId(), originalStatus, rollbackException);
            }
            throw exception;
        }
    }

    private void updateReservationStatus(Reservation reservation, String targetStatus) {
        reservation.setStatus(targetStatus);
        if (reservationMapper.updateById(reservation) != 1) {
            throw new BusinessException(500, "预约状态更新失败");
        }
    }

    private void releaseVenueOrThrow(Long venueId, String reservationNo) {
        try {
            Result<Boolean> response = venueClient.unlockVenue(venueId, reservationNo);
            if (response != null && response.getCode() == 200
                    && Boolean.TRUE.equals(response.getData())) {
                return;
            }
        } catch (Exception exception) {
            log.warn("解锁场馆调用异常，先查询场馆状态 venueId={}, reservationNo={}",
                    venueId, reservationNo, exception);
        }

        VenueDTO venue = findVenueQuietly(venueId);
        if (venue == null) {
            throw new BusinessException(503, "场馆解锁结果未知，请稍后重试");
        }
        if (!LOCKED.equals(venue.getStatus())) {
            return;
        }
        if (!Objects.equals(reservationNo, venue.getLockedReservationNo())) {
            return;
        }
        throw new BusinessException(503, "场馆解锁失败，锁定仍属于当前预约");
    }

    private void finishVenueOrThrow(Long venueId, String reservationNo) {
        try {
            Result<Boolean> response = venueClient.finishVenue(venueId, reservationNo);
            if (response != null && response.getCode() == 200
                    && Boolean.TRUE.equals(response.getData())) {
                return;
            }
        } catch (Exception exception) {
            log.warn("结束场馆调用异常，先查询场馆状态 venueId={}, reservationNo={}",
                    venueId, reservationNo, exception);
        }

        VenueDTO venue = findVenueQuietly(venueId);
        if (venue == null) {
            throw new BusinessException(503, "场馆结束状态未知，请稍后重试");
        }
        if (FINISHED.equals(venue.getStatus())
                && (venue.getLockedReservationNo() == null
                || Objects.equals(reservationNo, venue.getLockedReservationNo()))) {
            return;
        }
        if (LOCKED.equals(venue.getStatus())
                && Objects.equals(reservationNo, venue.getLockedReservationNo())) {
            throw new BusinessException(503, "场馆结束状态更新失败，请稍后重试");
        }
        throw new BusinessException(409, "场馆当前状态不允许结束预约");
    }

    private VenueDTO findVenueQuietly(Long venueId) {
        try {
            Result<VenueDTO> response = venueClient.getVenue(venueId);
            if (response != null && response.getCode() == 200) {
                return response.getData();
            }
        } catch (Exception exception) {
            log.warn("查询场馆状态失败 venueId={}", venueId, exception);
        }
        return null;
    }

    private Reservation requireReservation(Long id) {
        if (id == null) {
            throw new BusinessException("预约ID不能为空");
        }
        Reservation reservation = reservationMapper.selectById(id);
        if (reservation == null) {
            throw new BusinessException(404, "预约记录不存在");
        }
        return reservation;
    }

    private VenueDTO requireVenue(Long venueId) {
        if (venueId == null) {
            throw new BusinessException("场馆ID不能为空");
        }
        Result<VenueDTO> response;
        try {
            response = venueClient.getVenue(venueId);
        } catch (FeignException exception) {
            throw new BusinessException(503, "场馆服务暂不可用，请稍后重试");
        }
        if (response == null || response.getCode() != 200 || response.getData() == null) {
            throw new BusinessException(404, "场馆不存在或场馆服务调用失败");
        }
        return response.getData();
    }

    private UserStatusDTO requireActiveUser(Long userId, String displayName) {
        if (userId == null) {
            throw new BusinessException(403, displayName + "ID不能为空");
        }
        Result<UserStatusDTO> response;
        try {
            response = userClient.getUserStatus(userId);
        } catch (FeignException exception) {
            throw new BusinessException(503, "用户服务暂不可用，请稍后重试");
        }
        if (response == null || response.getCode() != 200 || response.getData() == null) {
            throw new BusinessException(403, displayName + "不存在或用户服务调用失败");
        }
        UserStatusDTO user = response.getData();
        if (!Integer.valueOf(1).equals(user.getStatus())) {
            throw new BusinessException(403, displayName + "已被禁用");
        }
        return user;
    }

    private UserStatusDTO requireOperator(Long operatorId) {
        if (operatorId == null) {
            throw new BusinessException(403, "缺少操作人ID");
        }
        return requireActiveUser(operatorId, "操作人");
    }

    private void assertOwnerOrAdmin(Reservation reservation, UserStatusDTO operator) {
        if (!"ADMIN".equals(operator.getRole())
                && !Objects.equals(reservation.getUserId(), operator.getId())) {
            throw new BusinessException(403, "仅预约人或管理员可以执行该操作");
        }
    }

    private void validateReservationTime(LocalDateTime startTime, LocalDateTime endTime) {
        if (startTime == null || endTime == null) {
            throw new BusinessException("预约开始时间和结束时间不能为空");
        }
        if (!startTime.isBefore(endTime)) {
            throw new BusinessException("预约开始时间必须早于结束时间");
        }
    }

    private String generateReservationNo() {
        String random = UUID.randomUUID().toString().replace("-", "")
                .substring(0, 8).toUpperCase(Locale.ROOT);
        return "RSV" + LocalDateTime.now().format(NUMBER_TIME_FORMAT) + random;
    }

    private ReservationVO toVO(Reservation reservation) {
        ReservationVO vo = new ReservationVO();
        vo.setId(reservation.getId());
        vo.setReservationNo(reservation.getReservationNo());
        vo.setUserId(reservation.getUserId());
        vo.setVenueId(reservation.getVenueId());
        vo.setVenueName(reservation.getVenueName());
        vo.setFeeSnapshot(reservation.getFeeSnapshot());
        vo.setStartTime(reservation.getStartTime());
        vo.setEndTime(reservation.getEndTime());
        vo.setParticipants(reservation.getParticipants());
        vo.setStatus(reservation.getStatus());
        vo.setCreateTime(reservation.getCreateTime());
        vo.setUpdateTime(reservation.getUpdateTime());
        return vo;
    }
}
