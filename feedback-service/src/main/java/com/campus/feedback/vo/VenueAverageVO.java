package com.campus.feedback.vo;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class VenueAverageVO {

    private Long venueId;
    private BigDecimal averageScore;
    private long feedbackCount;
}
