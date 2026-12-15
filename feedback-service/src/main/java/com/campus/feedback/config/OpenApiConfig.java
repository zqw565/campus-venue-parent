package com.campus.feedback.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI feedbackServiceOpenApi() {
        return new OpenAPI().info(new Info()
                .title("校园活动与场馆预约平台 - 评价与统计服务 API")
                .description("场馆评价、平均分、ECharts 统计数据与每日快照接口")
                .version("1.0.0")
                .contact(new Contact().name("Campus Venue Team")));
    }
}
