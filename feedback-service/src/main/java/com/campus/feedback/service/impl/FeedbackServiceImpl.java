package com.campus.feedback.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.campus.feedback.common.PageResult;
import com.campus.feedback.common.Result;
import com.campus.feedback.dto.FeedbackCreateDTO;
import com.campus.feedback.entity.Feedback;
import com.campus.feedback.exception.BusinessException;
import com.campus.feedback.feign.ReservationClient;
import com.campus.feedback.feign.VenueClient;
import com.campus.feedback.feign.dto.ReservationDTO;
import com.campus.feedback.feign.dto.VenueDTO;
import com.campus.feedback.mapper.FeedbackMapper;
import com.campus.feedback.service.FeedbackService;
import com.campus.feedback.vo.FeedbackVO;
import com.campus.feedback.vo.VenueAverageVO;
import feign.FeignException;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Objects;

@Service
@RequiredArgsConstructor
public class FeedbackServiceImpl implements FeedbackService {

    private static final String COMPLETED = "COMPLETED";

    private final FeedbackMapper feedbackMapper;
    private final ReservationClient reservationClient;
    private final VenueClient venueClient;

    @Override
    public FeedbackVO create(FeedbackCreateDTO dto) {
        if (dto.getScore() == null || dto.getScore() < 1 || dto.getScore() > 5) {
            throw new BusinessException("评分必须在1~5之间");
        }
        String content = normalize(dto.getContent());
        if (content != null && content.length() > 500) {
            throw new BusinessException("评价内容长度不能超过500");
        }

        ReservationDTO reservation = requireReservation(dto.getReservationId());
        if (!COMPLETED.equals(reservation.getStatus())) {
            throw new BusinessException(409, "仅已完成的预约可以评价");
        }
        if (!Objects.equals(reservation.getUserId(), dto.getUserId())) {
            throw new BusinessException(403, "只能评价自己的预约");
        }

        requireVenue(reservation.getVenueId());
        Long existingCount = feedbackMapper.selectCount(Wrappers.<Feedback>lambdaQuery()
                .eq(Feedback::getReservationId, dto.getReservationId())
                .eq(Feedback::getUserId, dto.getUserId()));
        if (existingCount != null && existingCount > 0) {
            throw new BusinessException(409, "该预约已评价，不能重复评价");
        }

        Feedback feedback = new Feedback();
        feedback.setReservationId(dto.getReservationId());
        feedback.setUserId(dto.getUserId());
        feedback.setVenueId(reservation.getVenueId());
        feedback.setScore(dto.getScore());
        feedback.setContent(content);
        try {
            if (feedbackMapper.insert(feedback) != 1) {
                throw new BusinessException(500, "评价保存失败");
            }
        } catch (DuplicateKeyException exception) {
            throw new BusinessException(409, "该预约已评价，不能重复评价");
        }

        LocalDateTime now = LocalDateTime.now();
        feedback.setCreateTime(now);
        feedback.setUpdateTime(now);
        return toVO(feedback);
    }

    @Override
    public PageResult<FeedbackVO> page(int page, int size, Long venueId, Long userId, Long reservationId) {
        int pageNo = Math.max(page, 1);
        int pageSize = Math.min(Math.max(size, 1), 100);
        LambdaQueryWrapper<Feedback> wrapper = Wrappers.lambdaQuery();
        wrapper.eq(venueId != null, Feedback::getVenueId, venueId)
                .eq(userId != null, Feedback::getUserId, userId)
                .eq(reservationId != null, Feedback::getReservationId, reservationId)
                .orderByDesc(Feedback::getCreateTime)
                .orderByDesc(Feedback::getId);
        Page<Feedback> result = feedbackMapper.selectPage(new Page<>(pageNo, pageSize), wrapper);
        List<FeedbackVO> records = result.getRecords().stream().map(this::toVO).toList();
        return PageResult.of(result, records);
    }

    @Override
    public VenueAverageVO venueAverage(Long venueId) {
        if (venueId == null) {
            throw new BusinessException("场馆ID不能为空");
        }
        long count = feedbackMapper.countByVenueId(venueId);
        BigDecimal average = feedbackMapper.selectAverageScoreByVenue(venueId);
        if (average == null) {
            average = BigDecimal.ZERO;
        }
        average = average.setScale(2, RoundingMode.HALF_UP);
        return new VenueAverageVO(venueId, average, count);
    }

    private ReservationDTO requireReservation(Long reservationId) {
        Result<ReservationDTO> response;
        try {
            response = reservationClient.getReservation(reservationId);
        } catch (FeignException exception) {
            throw new BusinessException(503, "预约服务暂不可用，请稍后重试");
        }
        if (response == null || response.getCode() != 200 || response.getData() == null) {
            throw new BusinessException(404, "预约记录不存在");
        }
        return response.getData();
    }

    private VenueDTO requireVenue(Long venueId) {
        Result<VenueDTO> response;
        try {
            response = venueClient.getVenue(venueId);
        } catch (FeignException exception) {
            throw new BusinessException(503, "场馆服务暂不可用，请稍后重试");
        }
        if (response == null || response.getCode() != 200 || response.getData() == null) {
            throw new BusinessException(404, "场馆不存在");
        }
        return response.getData();
    }

    private String normalize(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    private FeedbackVO toVO(Feedback feedback) {
        FeedbackVO vo = new FeedbackVO();
        vo.setId(feedback.getId());
        vo.setReservationId(feedback.getReservationId());
        vo.setUserId(feedback.getUserId());
        vo.setVenueId(feedback.getVenueId());
        vo.setScore(feedback.getScore());
        vo.setContent(feedback.getContent());
        vo.setCreateTime(feedback.getCreateTime());
        vo.setUpdateTime(feedback.getUpdateTime());
        return vo;
    }
}
