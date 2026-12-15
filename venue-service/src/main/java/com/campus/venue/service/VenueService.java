package com.campus.venue.service;

import com.campus.venue.common.PageResult;
import com.campus.venue.dto.CategoryCreateDTO;
import com.campus.venue.dto.VenueCreateDTO;
import com.campus.venue.dto.VenueUpdateDTO;
import com.campus.venue.vo.VenueCategoryVO;
import com.campus.venue.vo.VenueVO;

import java.math.BigDecimal;
import java.util.List;

public interface VenueService {

    VenueVO createVenue(VenueCreateDTO dto);

    PageResult<VenueVO> page(int page, int size, String name, Long categoryId, String status,
                             BigDecimal minFee, BigDecimal maxFee);

    VenueVO getById(Long id);

    VenueVO updateVenue(Long id, VenueUpdateDTO dto, Long operatorId);

    void deleteVenue(Long id, Long operatorId);

    VenueVO auditVenue(Long id, boolean pass, Long operatorId);

    VenueVO offlineVenue(Long id, Long operatorId);

    List<VenueCategoryVO> listCategories();

    VenueCategoryVO createCategory(CategoryCreateDTO dto);

    boolean lockVenue(Long id, String reservationNo);

    boolean unlockVenue(Long id, String reservationNo);

    boolean finishVenue(Long id, String reservationNo);
}
