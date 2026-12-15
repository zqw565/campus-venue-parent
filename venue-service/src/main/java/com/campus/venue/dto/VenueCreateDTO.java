package com.campus.venue.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@Schema(description = "发布场馆请求")
public class VenueCreateDTO {

    @NotNull(message = "发布者ID不能为空")
    @Positive(message = "发布者ID必须大于0")
    @Schema(description = "发布者用户ID", example = "2")
    private Long publisherId;

    @NotNull(message = "分类ID不能为空")
    @Positive(message = "分类ID必须大于0")
    private Long categoryId;

    @NotBlank(message = "场馆名称不能为空")
    @Size(max = 200, message = "场馆名称长度不能超过200")
    private String name;

    @Size(max = 50, message = "场馆类型长度不能超过50")
    @Schema(description = "报告厅/体育馆/活动室等", example = "报告厅")
    private String venueType;

    @Size(max = 200, message = "位置长度不能超过200")
    private String location;

    private String description;

    @NotNull(message = "容量不能为空")
    @Min(value = 1, message = "容量必须大于等于1")
    private Integer capacity;

    @DecimalMin(value = "0.00", message = "费用不能为负数")
    @Schema(description = "费用，未传默认0.00")
    private BigDecimal fee;

    @NotNull(message = "开放开始时间不能为空")
    private LocalDateTime startTime;

    @NotNull(message = "开放结束时间不能为空")
    private LocalDateTime endTime;
}
