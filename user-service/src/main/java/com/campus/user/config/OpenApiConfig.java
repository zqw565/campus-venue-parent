package com.campus.user.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI userServiceOpenApi() {
        return new OpenAPI().info(new Info()
                .title("校园活动与场馆预约平台 - 用户服务 API")
                .description("用户注册、登录、资料维护、信用分与状态管理接口")
                .version("1.0.0")
                .contact(new Contact().name("Campus Venue Team")));
    }
}
