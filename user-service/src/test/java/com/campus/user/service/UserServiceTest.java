package com.campus.user.service;

import com.campus.user.dto.UserLoginDTO;
import com.campus.user.dto.UserRegisterDTO;
import com.campus.user.entity.SysUser;
import com.campus.user.exception.BusinessException;
import com.campus.user.mapper.SysUserMapper;
import com.campus.user.service.impl.UserServiceImpl;
import com.campus.user.vo.UserVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class UserServiceTest {

    @Mock
    private SysUserMapper userMapper;

    private PasswordEncoder passwordEncoder;
    private UserServiceImpl userService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder(4);
        userService = new UserServiceImpl(userMapper, passwordEncoder);
    }

    @Test
    @DisplayName("TC01 合法注册：密码以 BCrypt 存储且返回脱敏 VO")
    void tc01_registerSuccess() {
        UserRegisterDTO dto = registerDto("student2", "2021002");
        when(userMapper.selectCount(any())).thenReturn(0L, 0L);
        when(userMapper.insert(any(SysUser.class))).thenAnswer(invocation -> {
            SysUser user = invocation.getArgument(0);
            user.setId(1L);
            return 1;
        });

        UserVO result = userService.register(dto);

        assertThat(result.getId()).isEqualTo(1L);
        assertThat(result.getUsername()).isEqualTo("student2");
        assertThat(result.getCreditScore()).isEqualTo(100);
        assertThat(result.getStatus()).isEqualTo(1);

        ArgumentCaptor<SysUser> captor = ArgumentCaptor.forClass(SysUser.class);
        verify(userMapper).insert(captor.capture());
        assertThat(captor.getValue().getPassword()).isNotEqualTo("123456");
        assertThat(passwordEncoder.matches("123456", captor.getValue().getPassword())).isTrue();
    }

    @Test
    @DisplayName("TC02 重复用户名注册失败")
    void tc02_duplicateUsernameFails() {
        when(userMapper.selectCount(any())).thenReturn(1L);

        assertThatThrownBy(() -> userService.register(registerDto("student1", "2021999")))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("用户名已存在");
        verify(userMapper, never()).insert(any(SysUser.class));
    }

    @Test
    @DisplayName("TC02 重复学号注册失败")
    void tc02_duplicateStudentNoFails() {
        when(userMapper.selectCount(any())).thenReturn(0L, 1L);

        assertThatThrownBy(() -> userService.register(registerDto("student9", "2021001")))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("学号/工号已存在");
        verify(userMapper, never()).insert(any(SysUser.class));
    }

    @Test
    @DisplayName("TC03 错误密码登录失败")
    void tc03_wrongPasswordLoginFails() {
        SysUser existing = new SysUser();
        existing.setId(1L);
        existing.setUsername("student1");
        existing.setPassword(passwordEncoder.encode("correct-password"));
        existing.setStatus(1);
        existing.setRole("STUDENT");
        when(userMapper.selectOne(any())).thenReturn(existing);

        UserLoginDTO dto = new UserLoginDTO();
        dto.setUsername("student1");
        dto.setPassword("123456");

        assertThatThrownBy(() -> userService.login(dto))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("密码错误");
    }

    private UserRegisterDTO registerDto(String username, String studentNo) {
        UserRegisterDTO dto = new UserRegisterDTO();
        dto.setUsername(username);
        dto.setPassword("123456");
        dto.setRealName("测试用户");
        dto.setStudentNo(studentNo);
        dto.setCollege("计算机学院");
        dto.setPhone("13800138000");
        dto.setRole("STUDENT");
        return dto;
    }
}
