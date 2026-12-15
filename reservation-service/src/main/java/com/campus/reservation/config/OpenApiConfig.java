package com.campus.reservation.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI reservationServiceOpenApi() {
        return new OpenAPI().info(new Info()
                .title("校园活动与场馆预约平台 - 预约服务 API")
                .description("预约创建、审核、签到、完成、取消以及过期扫描接口")
                .version("1.0.0")
                .contact(new Contact().name("Campus Venue Team")));
    }
}
