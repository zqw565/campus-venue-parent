package com.campus.feedback.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
@Schema(description = "提交评价请求")
public class FeedbackCreateDTO {

    @NotNull(message = "预约ID不能为空")
    @Positive(message = "预约ID必须大于0")
    private Long reservationId;

    @NotNull(message = "用户ID不能为空")
    @Positive(message = "用户ID必须大于0")
    private Long userId;

    @NotNull(message = "评分不能为空")
    @Min(value = 1, message = "评分必须在1~5之间")
    @Max(value = 5, message = "评分必须在1~5之间")
    private Integer score;

    @Size(max = 500, message = "评价内容长度不能超过500")
    private String content;
}
