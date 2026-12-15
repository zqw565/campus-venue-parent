package com.campus.feedback.feign;

import com.campus.feedback.common.Result;
import com.campus.feedback.feign.dto.FeignPageResult;
import com.campus.feedback.feign.dto.ReservationDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "reservation-service", contextId = "feedbackReservationClient")
public interface ReservationClient {

    @GetMapping("/api/reservations/{id}")
    Result<ReservationDTO> getReservation(@PathVariable("id") Long id);

    @GetMapping("/api/reservations")
    Result<FeignPageResult<ReservationDTO>> listReservations(
            @RequestParam("page") int page,
            @RequestParam("size") int size);
}
