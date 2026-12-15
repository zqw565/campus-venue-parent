package com.campus.venue.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.campus.venue.entity.Venue;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

public interface VenueMapper extends BaseMapper<Venue> {

    @Update("""
            UPDATE venue
            SET status = 'LOCKED',
                locked_reservation_no = #{reservationNo},
                update_time = NOW()
            WHERE id = #{id}
              AND status = 'AVAILABLE'
            """)
    int lockVenue(@Param("id") Long id, @Param("reservationNo") String reservationNo);

    @Update("""
            UPDATE venue
            SET status = 'AVAILABLE',
                locked_reservation_no = NULL,
                update_time = NOW()
            WHERE id = #{id}
              AND status = 'LOCKED'
              AND locked_reservation_no = #{reservationNo}
            """)
    int unlockVenue(@Param("id") Long id, @Param("reservationNo") String reservationNo);

    @Update("""
            UPDATE venue
            SET status = 'FINISHED',
                update_time = NOW()
            WHERE id = #{id}
              AND status = 'LOCKED'
              AND locked_reservation_no = #{reservationNo}
            """)
    int finishVenue(@Param("id") Long id, @Param("reservationNo") String reservationNo);
}
