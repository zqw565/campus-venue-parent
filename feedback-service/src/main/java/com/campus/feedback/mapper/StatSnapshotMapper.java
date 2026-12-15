package com.campus.feedback.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.campus.feedback.entity.StatSnapshot;
import org.apache.ibatis.annotations.Insert;
import org.apache.ibatis.annotations.Param;

public interface StatSnapshotMapper extends BaseMapper<StatSnapshot> {

    @Insert("""
            INSERT INTO stat_snapshot
                (stat_date, venue_id, reservation_count, checkin_count, avg_score, create_time)
            VALUES
                (#{snapshot.statDate}, #{snapshot.venueId}, #{snapshot.reservationCount},
                 #{snapshot.checkinCount}, #{snapshot.avgScore}, NOW())
            ON DUPLICATE KEY UPDATE
                reservation_count = #{snapshot.reservationCount},
                checkin_count = #{snapshot.checkinCount},
                avg_score = #{snapshot.avgScore},
                create_time = NOW()
            """)
    int upsert(@Param("snapshot") StatSnapshot snapshot);
}
