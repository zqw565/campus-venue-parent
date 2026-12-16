package com.campus.feedback;

import com.alibaba.cloud.nacos.discovery.NacosDiscoveryClientConfiguration;
import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;

@SpringBootApplication(exclude = NacosDiscoveryClientConfiguration.class)
@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.campus.feedback.feign")
@MapperScan("com.campus.feedback.mapper")
public class FeedbackServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(FeedbackServiceApplication.class, args);
    }
}
