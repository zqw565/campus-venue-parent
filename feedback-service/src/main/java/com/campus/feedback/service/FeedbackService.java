package com.campus.feedback.service;

import com.campus.feedback.common.PageResult;
import com.campus.feedback.dto.FeedbackCreateDTO;
import com.campus.feedback.vo.FeedbackVO;
import com.campus.feedback.vo.VenueAverageVO;

public interface FeedbackService {

    FeedbackVO create(FeedbackCreateDTO dto);

    PageResult<FeedbackVO> page(int page, int size, Long venueId, Long userId, Long reservationId);

    VenueAverageVO venueAverage(Long venueId);
}
