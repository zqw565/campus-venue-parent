package com.campus.reservation.aop;

import jakarta.servlet.http.HttpServletRequest;
import lombok.extern.slf4j.Slf4j;
import org.aspectj.lang.ProceedingJoinPoint;
import org.aspectj.lang.annotation.Around;
import org.aspectj.lang.annotation.Aspect;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

@Slf4j
@Aspect
@Component
public class WebLogAspect {

    @Around("execution(public * com.campus.reservation.controller..*(..))")
    public Object logWebRequest(ProceedingJoinPoint joinPoint) throws Throwable {
        long start = System.currentTimeMillis();
        HttpServletRequest request = currentRequest();
        String method = request == null ? "UNKNOWN" : request.getMethod();
        String uri = request == null ? joinPoint.getSignature().toShortString() : request.getRequestURI();
        try {
            return joinPoint.proceed();
        } catch (Throwable exception) {
            log.error("请求异常 method={}, uri={}, cost={}ms, exception={}",
                    method, uri, System.currentTimeMillis() - start, exception.getMessage(), exception);
            throw exception;
        } finally {
            log.info("请求完成 method={}, uri={}, cost={}ms", method, uri, System.currentTimeMillis() - start);
        }
    }

    private HttpServletRequest currentRequest() {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attributes) {
            return attributes.getRequest();
        }
        return null;
    }
}
