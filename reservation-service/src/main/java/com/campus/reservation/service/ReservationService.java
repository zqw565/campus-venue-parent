package com.campus.reservation.service;

import com.campus.reservation.common.PageResult;
import com.campus.reservation.dto.ReservationCreateDTO;
import com.campus.reservation.vo.ReservationVO;

public interface ReservationService {

    ReservationVO create(ReservationCreateDTO dto);

    PageResult<ReservationVO> page(int page, int size, String reservationNo,
                                   Long userId, Long venueId, String status);

    ReservationVO getById(Long id);

    ReservationVO audit(Long id, boolean pass, Long operatorId);

    ReservationVO checkin(Long id, Long operatorId);

    ReservationVO complete(Long id, Long operatorId);

    ReservationVO cancel(Long id, Long operatorId);

    int expireScan();
}
