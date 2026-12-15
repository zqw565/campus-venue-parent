package com.campus.reservation.feign;

import com.campus.reservation.common.Result;
import com.campus.reservation.feign.dto.VenueDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "venue-service", contextId = "reservationVenueClient")
public interface VenueClient {

    @GetMapping("/api/venues/{id}")
    Result<VenueDTO> getVenue(@PathVariable("id") Long id);

    @PutMapping("/api/venues/{id}/lock")
    Result<Boolean> lockVenue(@PathVariable("id") Long id,
                              @RequestParam("reservationNo") String reservationNo);

    @PutMapping("/api/venues/{id}/unlock")
    Result<Boolean> unlockVenue(@PathVariable("id") Long id,
                                @RequestParam("reservationNo") String reservationNo);

    @PutMapping("/api/venues/{id}/finish")
    Result<Boolean> finishVenue(@PathVariable("id") Long id,
                                @RequestParam("reservationNo") String reservationNo);
}
