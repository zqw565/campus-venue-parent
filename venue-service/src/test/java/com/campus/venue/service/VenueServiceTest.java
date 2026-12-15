package com.campus.venue.service;

import com.campus.venue.common.Result;
import com.campus.venue.dto.VenueCreateDTO;
import com.campus.venue.entity.Venue;
import com.campus.venue.entity.VenueCategory;
import com.campus.venue.exception.BusinessException;
import com.campus.venue.feign.UserClient;
import com.campus.venue.feign.dto.UserStatusDTO;
import com.campus.venue.mapper.VenueCategoryMapper;
import com.campus.venue.mapper.VenueMapper;
import com.campus.venue.service.impl.VenueServiceImpl;
import com.campus.venue.vo.VenueVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.LocalDateTime;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class VenueServiceTest {

    @Mock
    private VenueMapper venueMapper;
    @Mock
    private VenueCategoryMapper categoryMapper;
    @Mock
    private UserClient userClient;

    private VenueServiceImpl venueService;

    @BeforeEach
    void setUp() {
        venueService = new VenueServiceImpl(venueMapper, categoryMapper, userClient);
    }

    @Test
    @DisplayName("TC04 有效用户发布场馆成功，初始状态为 PENDING_AUDIT")
    void tc04_createVenueSuccess() {
        VenueCreateDTO dto = validCreateDto(100, new BigDecimal("200.00"));
        when(userClient.getUserStatus(2L)).thenReturn(Result.success(user(2L, 1, "TEACHER")));
        when(categoryMapper.selectById(1L)).thenReturn(category());
        when(venueMapper.insert(any(Venue.class))).thenAnswer(invocation -> {
            Venue venue = invocation.getArgument(0);
            venue.setId(10L);
            return 1;
        });

        VenueVO result = venueService.createVenue(dto);

        assertThat(result.getId()).isEqualTo(10L);
        assertThat(result.getStatus()).isEqualTo("PENDING_AUDIT");
        assertThat(result.getFee()).isEqualByComparingTo("200.00");
        assertThat(result.getCategoryName()).isEqualTo("报告厅");
    }

    @Test
    @DisplayName("TC05 非法容量参数校验失败")
    void tc05_invalidCapacityFails() {
        VenueCreateDTO dto = validCreateDto(0, BigDecimal.ZERO);

        assertThatThrownBy(() -> venueService.createVenue(dto))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("容量");
        verify(userClient, never()).getUserStatus(any());
    }

    @Test
    @DisplayName("TC05 负费用参数校验失败")
    void tc05_negativeFeeFails() {
        VenueCreateDTO dto = validCreateDto(100, new BigDecimal("-0.01"));

        assertThatThrownBy(() -> venueService.createVenue(dto))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("费用不能为负数");
        verify(userClient, never()).getUserStatus(any());
    }

    @Test
    @DisplayName("TC06 管理员审核通过，场馆状态变为 AVAILABLE")
    void tc06_adminAuditPass() {
        Venue venue = new Venue();
        venue.setId(10L);
        venue.setPublisherId(2L);
        venue.setCategoryId(1L);
        venue.setName("大学生活动中心报告厅");
        venue.setCapacity(300);
        venue.setFee(new BigDecimal("300.00"));
        venue.setStatus("PENDING_AUDIT");
        when(userClient.getUserStatus(3L)).thenReturn(Result.success(user(3L, 1, "ADMIN")));
        when(venueMapper.selectById(10L)).thenReturn(venue);
        when(categoryMapper.selectById(1L)).thenReturn(category());
        when(venueMapper.updateById(any(Venue.class))).thenReturn(1);

        VenueVO result = venueService.auditVenue(10L, true, 3L);

        assertThat(result.getStatus()).isEqualTo("AVAILABLE");
        verify(venueMapper).updateById(venue);
    }

    private VenueCreateDTO validCreateDto(int capacity, BigDecimal fee) {
        VenueCreateDTO dto = new VenueCreateDTO();
        dto.setPublisherId(2L);
        dto.setCategoryId(1L);
        dto.setName("大学生活动中心报告厅");
        dto.setVenueType("报告厅");
        dto.setLocation("校园东路1号");
        dto.setDescription("适合举办讲座和文艺活动");
        dto.setCapacity(capacity);
        dto.setFee(fee);
        dto.setStartTime(LocalDateTime.now().plusDays(1));
        dto.setEndTime(LocalDateTime.now().plusDays(30));
        return dto;
    }

    private UserStatusDTO user(Long id, int status, String role) {
        UserStatusDTO dto = new UserStatusDTO();
        dto.setId(id);
        dto.setStatus(status);
        dto.setRole(role);
        dto.setCreditScore(100);
        return dto;
    }

    private VenueCategory category() {
        VenueCategory category = new VenueCategory();
        category.setId(1L);
        category.setName("报告厅");
        category.setStatus(1);
        return category;
    }
}
