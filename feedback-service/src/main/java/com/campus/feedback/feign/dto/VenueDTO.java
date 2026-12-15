package com.campus.feedback.feign.dto;

import lombok.Data;

import java.math.BigDecimal;

@Data
public class VenueDTO {

    private Long id;
    private Long publisherId;
    private Long categoryId;
    private String categoryName;
    private String name;
    private String venueType;
    private String location;
    private Integer capacity;
    private BigDecimal fee;
    private String status;
}
