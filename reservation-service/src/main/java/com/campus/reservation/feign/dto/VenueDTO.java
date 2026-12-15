package com.campus.reservation.feign.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
public class VenueDTO {

    private Long id;
    private Long publisherId;
    private Long categoryId;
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
}
