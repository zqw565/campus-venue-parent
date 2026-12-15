package com.campus.user.service;

import com.campus.user.common.PageResult;
import com.campus.user.dto.UserLoginDTO;
import com.campus.user.dto.UserRegisterDTO;
import com.campus.user.dto.UserUpdateDTO;
import com.campus.user.vo.InternalUserStatusVO;
import com.campus.user.vo.UserVO;

public interface UserService {

    UserVO register(UserRegisterDTO dto);

    UserVO login(UserLoginDTO dto);

    UserVO getById(Long id);

    UserVO update(Long id, UserUpdateDTO dto);

    UserVO updateStatus(Long id, Integer status, Long operatorId);

    InternalUserStatusVO getStatus(Long id);

    UserVO deductCredit(Long id, int points);

    PageResult<UserVO> page(int page, int size, String username, String role, Integer status);
}
