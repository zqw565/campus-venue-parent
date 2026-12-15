package com.campus.venue.feign;

import com.campus.venue.common.Result;
import com.campus.venue.feign.dto.UserStatusDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;

@FeignClient(name = "user-service", contextId = "venueUserClient")
public interface UserClient {

    @GetMapping("/api/users/{id}/status")
    Result<UserStatusDTO> getUserStatus(@PathVariable("id") Long id);
}
