package com.campus.venue.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI venueServiceOpenApi() {
        return new OpenAPI().info(new Info()
                .title("校园活动与场馆预约平台 - 场馆服务 API")
                .description("场馆发布、审核、下架、分类管理及并发锁定接口")
                .version("1.0.0")
                .contact(new Contact().name("Campus Venue Team")));
    }
}
