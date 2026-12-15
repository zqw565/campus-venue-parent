package com.campus.venue.vo;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class VenueVO {

    private Long id;
    private Long publisherId;
    private Long categoryId;
    private String categoryName;
    private String name;
    private String venueType;
    private String location;
    private String description;
    private Integer capacity;
    private BigDecimal fee;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private String status;
    private String lockedReservationNo;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
