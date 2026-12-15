package com.campus.reservation.feign;

import com.campus.reservation.common.Result;
import com.campus.reservation.feign.dto.UserStatusDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;

@FeignClient(name = "user-service", contextId = "reservationUserClient")
public interface UserClient {

    @GetMapping("/api/users/{id}/status")
    Result<UserStatusDTO> getUserStatus(@PathVariable("id") Long id);
}
