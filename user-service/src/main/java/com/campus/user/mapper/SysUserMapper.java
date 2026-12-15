package com.campus.user.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.campus.user.entity.SysUser;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

public interface SysUserMapper extends BaseMapper<SysUser> {

    @Update("""
            UPDATE sys_user
            SET credit_score = GREATEST(credit_score - #{points}, 0),
                update_time = NOW()
            WHERE id = #{id}
            """)
    int deductCredit(@Param("id") Long id, @Param("points") int points);
}
