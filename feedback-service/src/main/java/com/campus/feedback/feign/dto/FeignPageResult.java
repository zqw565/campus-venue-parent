package com.campus.feedback.feign.dto;

import lombok.Data;

import java.util.List;

@Data
public class FeignPageResult<T> {

    private List<T> records;
    private long total;
    private long page;
    private long size;
    private long pages;
}
