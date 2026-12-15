package com.campus.venue.controller;

import com.campus.venue.common.Result;
import com.campus.venue.dto.CategoryCreateDTO;
import com.campus.venue.service.VenueService;
import com.campus.venue.vo.VenueCategoryVO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/categories")
@RequiredArgsConstructor
@Tag(name = "场馆分类", description = "场馆分类查询与新增")
public class CategoryController {

    private final VenueService venueService;

    @Operation(summary = "查询全部场馆分类")
    @GetMapping
    public Result<List<VenueCategoryVO>> list() {
        return Result.success(venueService.listCategories());
    }

    @Operation(summary = "新增场馆分类")
    @PostMapping
    public Result<VenueCategoryVO> create(@Valid @RequestBody CategoryCreateDTO dto) {
        return Result.success(venueService.createCategory(dto));
    }
}
