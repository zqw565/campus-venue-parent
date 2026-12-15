package com.campus.reservation.task;

import com.campus.reservation.service.ReservationService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Slf4j
@Component
@RequiredArgsConstructor
public class ReservationExpireTask {

    private final ReservationService reservationService;

    @Scheduled(
            fixedDelayString = "${reservation.expire-scan.fixed-delay-ms:60000}",
            initialDelayString = "${reservation.expire-scan.initial-delay-ms:30000}"
    )
    public void scanExpiredReservations() {
        int cancelledCount = reservationService.expireScan();
        if (cancelledCount > 0) {
            log.info("过期预约扫描完成，自动取消并释放场馆数量={}", cancelledCount);
        }
    }
}
