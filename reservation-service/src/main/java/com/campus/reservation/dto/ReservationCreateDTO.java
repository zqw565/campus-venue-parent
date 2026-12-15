package com.campus.reservation.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@Schema(description = "创建预约请求")
public class ReservationCreateDTO {

    @NotNull(message = "预约人ID不能为空")
    @Positive(message = "预约人ID必须大于0")
    private Long userId;

    @NotNull(message = "场馆ID不能为空")
    @Positive(message = "场馆ID必须大于0")
    private Long venueId;

    @NotNull(message = "预约开始时间不能为空")
    private LocalDateTime startTime;

    @NotNull(message = "预约结束时间不能为空")
    private LocalDateTime endTime;

    @NotNull(message = "参与人数不能为空")
    @Min(value = 1, message = "参与人数必须大于等于1")
    private Integer participants;
}
