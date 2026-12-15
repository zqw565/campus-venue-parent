package com.campus.venue.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.campus.venue.common.PageResult;
import com.campus.venue.common.Result;
import com.campus.venue.dto.CategoryCreateDTO;
import com.campus.venue.dto.VenueCreateDTO;
import com.campus.venue.dto.VenueUpdateDTO;
import com.campus.venue.entity.Venue;
import com.campus.venue.entity.VenueCategory;
import com.campus.venue.exception.BusinessException;
import com.campus.venue.feign.UserClient;
import com.campus.venue.feign.dto.UserStatusDTO;
import com.campus.venue.mapper.VenueCategoryMapper;
import com.campus.venue.mapper.VenueMapper;
import com.campus.venue.service.VenueService;
import com.campus.venue.vo.VenueCategoryVO;
import com.campus.venue.vo.VenueVO;
import feign.FeignException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class VenueServiceImpl implements VenueService {

    private static final String PENDING_AUDIT = "PENDING_AUDIT";
    private static final String AVAILABLE = "AVAILABLE";
    private static final String LOCKED = "LOCKED";
    private static final String FINISHED = "FINISHED";
    private static final String OFFLINE = "OFFLINE";

    private final VenueMapper venueMapper;
    private final VenueCategoryMapper categoryMapper;
    private final UserClient userClient;

    @Override
    public VenueVO createVenue(VenueCreateDTO dto) {
        validateFields(dto.getCapacity(), dto.getFee(), dto.getStartTime(), dto.getEndTime());
        requireActiveUser(dto.getPublisherId(), "发布者");
        VenueCategory category = requireActiveCategory(dto.getCategoryId());

        Venue venue = new Venue();
        venue.setPublisherId(dto.getPublisherId());
        venue.setCategoryId(dto.getCategoryId());
        venue.setName(dto.getName().trim());
        venue.setVenueType(normalize(dto.getVenueType()));
        venue.setLocation(normalize(dto.getLocation()));
        venue.setDescription(normalize(dto.getDescription()));
        venue.setCapacity(dto.getCapacity());
        venue.setFee(dto.getFee() == null ? BigDecimal.ZERO : dto.getFee());
        venue.setStartTime(dto.getStartTime());
        venue.setEndTime(dto.getEndTime());
        venue.setStatus(PENDING_AUDIT);
        venue.setLockedReservationNo(null);

        if (venueMapper.insert(venue) != 1) {
            throw new BusinessException(500, "场馆发布失败");
        }
        LocalDateTime now = LocalDateTime.now();
        venue.setCreateTime(now);
        venue.setUpdateTime(now);
        return toVO(venue, category.getName());
    }

    @Override
    public PageResult<VenueVO> page(int page, int size, String name, Long categoryId, String status,
                                    BigDecimal minFee, BigDecimal maxFee) {
        if (minFee != null && maxFee != null && minFee.compareTo(maxFee) > 0) {
            throw new BusinessException("最低费用不能大于最高费用");
        }
        int pageNo = Math.max(page, 1);
        int pageSize = Math.min(Math.max(size, 1), 100);
        LambdaQueryWrapper<Venue> wrapper = Wrappers.lambdaQuery();
        wrapper.like(StringUtils.hasText(name), Venue::getName, name == null ? null : name.trim())
                .eq(categoryId != null, Venue::getCategoryId, categoryId)
                .eq(StringUtils.hasText(status), Venue::getStatus,
                        status == null ? null : status.trim().toUpperCase())
                .ge(minFee != null, Venue::getFee, minFee)
                .le(maxFee != null, Venue::getFee, maxFee)
                .orderByDesc(Venue::getCreateTime)
                .orderByDesc(Venue::getId);

        Page<Venue> result = venueMapper.selectPage(new Page<>(pageNo, pageSize), wrapper);
        List<Long> categoryIds = result.getRecords().stream()
                .map(Venue::getCategoryId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        Map<Long, String> categoryNames = categoryIds.isEmpty()
                ? Map.of()
                : categoryMapper.selectBatchIds(categoryIds).stream()
                .collect(Collectors.toMap(VenueCategory::getId, VenueCategory::getName, (a, b) -> a));
        List<VenueVO> records = result.getRecords().stream()
                .map(venue -> toVO(venue, categoryNames.get(venue.getCategoryId())))
                .toList();
        return PageResult.of(result, records);
    }

    @Override
    public VenueVO getById(Long id) {
        Venue venue = requireVenue(id);
        VenueCategory category = categoryMapper.selectById(venue.getCategoryId());
        return toVO(venue, category == null ? null : category.getName());
    }

    @Override
    public VenueVO updateVenue(Long id, VenueUpdateDTO dto, Long operatorId) {
        validateFields(dto.getCapacity(), dto.getFee(), dto.getStartTime(), dto.getEndTime());
        Venue venue = requireVenue(id);
        UserStatusDTO operator = requireActiveUser(operatorId, "操作人");
        boolean admin = isAdmin(operator);
        assertOwnerOrAdmin(venue, operator, admin);

        if (LOCKED.equals(venue.getStatus()) || FINISHED.equals(venue.getStatus())) {
            throw new BusinessException(409, "场馆当前状态不允许修改");
        }
        if (!admin && !PENDING_AUDIT.equals(venue.getStatus()) && !OFFLINE.equals(venue.getStatus())) {
            throw new BusinessException(403, "普通用户只能修改待审核或已下架的自建场馆");
        }

        VenueCategory category = requireActiveCategory(dto.getCategoryId());
        venue.setCategoryId(dto.getCategoryId());
        venue.setName(dto.getName().trim());
        venue.setVenueType(normalize(dto.getVenueType()));
        venue.setLocation(normalize(dto.getLocation()));
        venue.setDescription(normalize(dto.getDescription()));
        venue.setCapacity(dto.getCapacity());
        venue.setFee(dto.getFee() == null ? venue.getFee() : dto.getFee());
        venue.setStartTime(dto.getStartTime());
        venue.setEndTime(dto.getEndTime());
        if (!(admin && AVAILABLE.equals(venue.getStatus()))) {
            venue.setStatus(PENDING_AUDIT);
            venue.setLockedReservationNo(null);
        }
        if (venueMapper.updateById(venue) != 1) {
            throw new BusinessException(500, "场馆修改失败");
        }
        return toVO(requireVenue(id), category.getName());
    }

    @Override
    public void deleteVenue(Long id, Long operatorId) {
        Venue venue = requireVenue(id);
        UserStatusDTO operator = requireActiveUser(operatorId, "操作人");
        boolean admin = isAdmin(operator);
        assertOwnerOrAdmin(venue, operator, admin);

        if (LOCKED.equals(venue.getStatus())) {
            throw new BusinessException(409, "场馆已被预约锁定，不能删除或下架");
        }
        if (AVAILABLE.equals(venue.getStatus()) || FINISHED.equals(venue.getStatus())) {
            venue.setStatus(OFFLINE);
            venue.setLockedReservationNo(null);
            if (venueMapper.updateById(venue) != 1) {
                throw new BusinessException(500, "场馆下架失败");
            }
            return;
        }
        if (PENDING_AUDIT.equals(venue.getStatus()) || OFFLINE.equals(venue.getStatus())) {
            if (venueMapper.deleteById(id) != 1) {
                throw new BusinessException(500, "场馆删除失败");
            }
            return;
        }
        throw new BusinessException(409, "场馆当前状态不允许删除");
    }

    @Override
    public VenueVO auditVenue(Long id, boolean pass, Long operatorId) {
        UserStatusDTO operator = requireActiveUser(operatorId, "审核人");
        if (!isAdmin(operator)) {
            throw new BusinessException(403, "仅管理员可以审核场馆");
        }
        Venue venue = requireVenue(id);
        if (!PENDING_AUDIT.equals(venue.getStatus())) {
            throw new BusinessException(409, "仅待审核场馆可以执行审核");
        }
        venue.setStatus(pass ? AVAILABLE : OFFLINE);
        venue.setLockedReservationNo(null);
        if (venueMapper.updateById(venue) != 1) {
            throw new BusinessException(500, "场馆审核失败");
        }
        VenueCategory category = categoryMapper.selectById(venue.getCategoryId());
        return toVO(requireVenue(id), category == null ? null : category.getName());
    }

    @Override
    public VenueVO offlineVenue(Long id, Long operatorId) {
        Venue venue = requireVenue(id);
        UserStatusDTO operator = requireActiveUser(operatorId, "操作人");
        boolean admin = isAdmin(operator);
        assertOwnerOrAdmin(venue, operator, admin);
        if (!AVAILABLE.equals(venue.getStatus())) {
            throw new BusinessException(409, "仅 AVAILABLE 状态场馆可以下架");
        }
        venue.setStatus(OFFLINE);
        venue.setLockedReservationNo(null);
        if (venueMapper.updateById(venue) != 1) {
            throw new BusinessException(500, "场馆下架失败");
        }
        VenueCategory category = categoryMapper.selectById(venue.getCategoryId());
        return toVO(requireVenue(id), category == null ? null : category.getName());
    }

    @Override
    public List<VenueCategoryVO> listCategories() {
        return categoryMapper.selectList(Wrappers.<VenueCategory>lambdaQuery()
                        .orderByAsc(VenueCategory::getId))
                .stream()
                .map(this::toCategoryVO)
                .toList();
    }

    @Override
    public VenueCategoryVO createCategory(CategoryCreateDTO dto) {
        String name = dto.getName().trim();
        Long count = categoryMapper.selectCount(Wrappers.<VenueCategory>lambdaQuery()
                .eq(VenueCategory::getName, name));
        if (count != null && count > 0) {
            throw new BusinessException(409, "分类名称已存在");
        }
        VenueCategory category = new VenueCategory();
        category.setName(name);
        category.setDescription(normalize(dto.getDescription()));
        category.setStatus(1);
        if (categoryMapper.insert(category) != 1) {
            throw new BusinessException(500, "分类创建失败");
        }
        return toCategoryVO(category);
    }

    @Override
    public boolean lockVenue(Long id, String reservationNo) {
        validateReservationNo(reservationNo);
        return venueMapper.lockVenue(id, reservationNo) == 1;
    }

    @Override
    public boolean unlockVenue(Long id, String reservationNo) {
        validateReservationNo(reservationNo);
        return venueMapper.unlockVenue(id, reservationNo) == 1;
    }

    @Override
    public boolean finishVenue(Long id, String reservationNo) {
        validateReservationNo(reservationNo);
        return venueMapper.finishVenue(id, reservationNo) == 1;
    }

    private void validateFields(Integer capacity, BigDecimal fee, LocalDateTime startTime, LocalDateTime endTime) {
        if (capacity == null || capacity < 1) {
            throw new BusinessException("容量必须大于等于1");
        }
        if (fee != null && fee.compareTo(BigDecimal.ZERO) < 0) {
            throw new BusinessException("费用不能为负数");
        }
        if (startTime == null || endTime == null) {
            throw new BusinessException("开放开始时间和结束时间不能为空");
        }
        if (!startTime.isBefore(endTime)) {
            throw new BusinessException("开放开始时间必须早于结束时间");
        }
    }

    private VenueCategory requireActiveCategory(Long categoryId) {
        VenueCategory category = categoryMapper.selectById(categoryId);
        if (category == null || !Integer.valueOf(1).equals(category.getStatus())) {
            throw new BusinessException(404, "场馆分类不存在或已停用");
        }
        return category;
    }

    private Venue requireVenue(Long id) {
        if (id == null) {
            throw new BusinessException("场馆ID不能为空");
        }
        Venue venue = venueMapper.selectById(id);
        if (venue == null) {
            throw new BusinessException(404, "场馆不存在");
        }
        return venue;
    }

    private UserStatusDTO requireActiveUser(Long userId, String displayName) {
        if (userId == null) {
            throw new BusinessException(403, displayName + "ID不能为空");
        }
        Result<UserStatusDTO> response;
        try {
            response = userClient.getUserStatus(userId);
        } catch (FeignException exception) {
            throw new BusinessException(503, "用户服务调用失败，请稍后重试");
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

    private void assertOwnerOrAdmin(Venue venue, UserStatusDTO operator, boolean admin) {
        if (!admin && !Objects.equals(venue.getPublisherId(), operator.getId())) {
            throw new BusinessException(403, "仅场馆发布者或管理员可以执行该操作");
        }
    }

    private boolean isAdmin(UserStatusDTO user) {
        return "ADMIN".equals(user.getRole());
    }

    private void validateReservationNo(String reservationNo) {
        if (!StringUtils.hasText(reservationNo)) {
            throw new BusinessException("预约单号不能为空");
        }
    }

    private String normalize(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    private VenueVO toVO(Venue venue, String categoryName) {
        VenueVO vo = new VenueVO();
        vo.setId(venue.getId());
        vo.setPublisherId(venue.getPublisherId());
        vo.setCategoryId(venue.getCategoryId());
        vo.setCategoryName(categoryName);
        vo.setName(venue.getName());
        vo.setVenueType(venue.getVenueType());
        vo.setLocation(venue.getLocation());
        vo.setDescription(venue.getDescription());
        vo.setCapacity(venue.getCapacity());
        vo.setFee(venue.getFee());
        vo.setStartTime(venue.getStartTime());
        vo.setEndTime(venue.getEndTime());
        vo.setStatus(venue.getStatus());
        vo.setLockedReservationNo(venue.getLockedReservationNo());
        vo.setCreateTime(venue.getCreateTime());
        vo.setUpdateTime(venue.getUpdateTime());
        return vo;
    }

    private VenueCategoryVO toCategoryVO(VenueCategory category) {
        VenueCategoryVO vo = new VenueCategoryVO();
        vo.setId(category.getId());
        vo.setName(category.getName());
        vo.setDescription(category.getDescription());
        vo.setStatus(category.getStatus());
        return vo;
    }
}
