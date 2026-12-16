package com.campus.reservation;

import com.alibaba.cloud.nacos.discovery.NacosDiscoveryClientConfiguration;
import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication(exclude = NacosDiscoveryClientConfiguration.class)
@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.campus.reservation.feign")
@EnableScheduling
@MapperScan("com.campus.reservation.mapper")
public class ReservationServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(ReservationServiceApplication.class, args);
    }
}
