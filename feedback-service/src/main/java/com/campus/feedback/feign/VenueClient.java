package com.campus.feedback.feign;

import com.campus.feedback.common.Result;
import com.campus.feedback.feign.dto.FeignPageResult;
import com.campus.feedback.feign.dto.VenueDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "venue-service", contextId = "feedbackVenueClient")
public interface VenueClient {

    @GetMapping("/api/venues/{id}")
    Result<VenueDTO> getVenue(@PathVariable("id") Long id);

    @GetMapping("/api/venues")
    Result<FeignPageResult<VenueDTO>> listVenues(
            @RequestParam("page") int page,
            @RequestParam("size") int size);
}
