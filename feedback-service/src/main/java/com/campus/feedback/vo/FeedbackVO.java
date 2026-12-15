package com.campus.feedback.vo;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class FeedbackVO {

    private Long id;
    private Long reservationId;
    private Long userId;
    private Long venueId;
    private Integer score;
    private String content;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
