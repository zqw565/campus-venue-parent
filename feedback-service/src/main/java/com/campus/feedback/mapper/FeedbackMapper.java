package com.campus.feedback.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.campus.feedback.entity.Feedback;
import com.campus.feedback.vo.ScoreCountVO;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.math.BigDecimal;
import java.util.List;

public interface FeedbackMapper extends BaseMapper<Feedback> {

    @Select("SELECT COALESCE(AVG(score), 0) FROM feedback")
    BigDecimal selectAverageScore();

    @Select("SELECT AVG(score) FROM feedback WHERE venue_id = #{venueId}")
    BigDecimal selectAverageScoreByVenue(@Param("venueId") Long venueId);

    @Select("SELECT COUNT(*) FROM feedback WHERE venue_id = #{venueId}")
    long countByVenueId(@Param("venueId") Long venueId);

    @Select("SELECT score, COUNT(*) AS total FROM feedback GROUP BY score ORDER BY score")
    List<ScoreCountVO> countByScore();
}
