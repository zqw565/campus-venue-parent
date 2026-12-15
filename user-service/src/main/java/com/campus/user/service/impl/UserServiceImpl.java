package com.campus.user.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.campus.user.common.PageResult;
import com.campus.user.dto.UserLoginDTO;
import com.campus.user.dto.UserRegisterDTO;
import com.campus.user.dto.UserUpdateDTO;
import com.campus.user.entity.SysUser;
import com.campus.user.exception.BusinessException;
import com.campus.user.mapper.SysUserMapper;
import com.campus.user.service.UserService;
import com.campus.user.vo.InternalUserStatusVO;
import com.campus.user.vo.UserVO;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class UserServiceImpl implements UserService {

    private static final Set<String> ALLOWED_ROLES = Set.of("STUDENT", "TEACHER", "ORGANIZER", "ADMIN");

    private final SysUserMapper userMapper;
    private final PasswordEncoder passwordEncoder;

    @Override
    public UserVO register(UserRegisterDTO dto) {
        String username = dto.getUsername().trim();
        String studentNo = normalizeBlankToNull(dto.getStudentNo());
        String role = StringUtils.hasText(dto.getRole())
                ? dto.getRole().trim().toUpperCase(Locale.ROOT)
                : "STUDENT";
        if (!ALLOWED_ROLES.contains(role)) {
            throw new BusinessException("角色不合法");
        }
        ensureUnique(username, studentNo);

        SysUser user = new SysUser();
        user.setUsername(username);
        user.setPassword(passwordEncoder.encode(dto.getPassword()));
        user.setRealName(normalizeBlankToNull(dto.getRealName()));
        user.setStudentNo(studentNo);
        user.setCollege(normalizeBlankToNull(dto.getCollege()));
        user.setPhone(normalizeBlankToNull(dto.getPhone()));
        user.setRole(role);
        user.setCreditScore(100);
        user.setStatus(1);

        try {
            if (userMapper.insert(user) != 1) {
                throw new BusinessException(500, "用户注册失败");
            }
        } catch (DuplicateKeyException exception) {
            throw new BusinessException(409, "用户名或学号已存在");
        }
        LocalDateTime now = LocalDateTime.now();
        user.setCreateTime(now);
        user.setUpdateTime(now);
        return toVO(user);
    }

    @Override
    public UserVO login(UserLoginDTO dto) {
        SysUser user = userMapper.selectOne(Wrappers.<SysUser>lambdaQuery()
                .eq(SysUser::getUsername, dto.getUsername().trim())
                .last("LIMIT 1"));
        if (user == null) {
            throw new BusinessException(404, "用户不存在");
        }
        if (!passwordEncoder.matches(dto.getPassword(), user.getPassword())) {
            throw new BusinessException(401, "密码错误");
        }
        if (!Integer.valueOf(1).equals(user.getStatus())) {
            throw new BusinessException(403, "账号已被禁用，请联系管理员");
        }
        return toVO(user);
    }

    @Override
    public UserVO getById(Long id) {
        return toVO(requireUser(id));
    }

    @Override
    public UserVO update(Long id, UserUpdateDTO dto) {
        SysUser user = requireUser(id);
        if (dto.getRealName() != null) {
            user.setRealName(normalizeBlankToNull(dto.getRealName()));
        }
        if (dto.getCollege() != null) {
            user.setCollege(normalizeBlankToNull(dto.getCollege()));
        }
        if (dto.getPhone() != null) {
            user.setPhone(normalizeBlankToNull(dto.getPhone()));
        }
        if (userMapper.updateById(user) != 1) {
            throw new BusinessException(500, "用户资料修改失败");
        }
        return toVO(requireUser(id));
    }

    @Override
    public UserVO updateStatus(Long id, Integer status, Long operatorId) {
        if (status == null || (status != 0 && status != 1)) {
            throw new BusinessException("状态只能为0或1");
        }
        requireAdmin(operatorId);
        SysUser user = requireUser(id);
        user.setStatus(status);
        if (userMapper.updateById(user) != 1) {
            throw new BusinessException(500, "用户状态修改失败");
        }
        return toVO(requireUser(id));
    }

    @Override
    public InternalUserStatusVO getStatus(Long id) {
        SysUser user = requireUser(id);
        return new InternalUserStatusVO(user.getId(), user.getStatus(), user.getRole(), user.getCreditScore());
    }

    @Override
    public UserVO deductCredit(Long id, int points) {
        if (points <= 0) {
            throw new BusinessException("扣减积分必须大于0");
        }
        requireUser(id);
        if (userMapper.deductCredit(id, points) != 1) {
            throw new BusinessException(500, "信用分扣减失败");
        }
        return toVO(requireUser(id));
    }

    @Override
    public PageResult<UserVO> page(int page, int size, String username, String role, Integer status) {
        int pageNo = Math.max(page, 1);
        int pageSize = Math.min(Math.max(size, 1), 100);
        LambdaQueryWrapper<SysUser> wrapper = Wrappers.lambdaQuery();
        wrapper.like(StringUtils.hasText(username), SysUser::getUsername,
                        username == null ? null : username.trim())
                .eq(StringUtils.hasText(role), SysUser::getRole,
                        role == null ? null : role.trim().toUpperCase(Locale.ROOT))
                .eq(status != null, SysUser::getStatus, status)
                .orderByDesc(SysUser::getCreateTime)
                .orderByDesc(SysUser::getId);

        Page<SysUser> result = userMapper.selectPage(new Page<>(pageNo, pageSize), wrapper);
        List<UserVO> records = result.getRecords().stream().map(this::toVO).toList();
        return PageResult.of(result, records);
    }

    private void ensureUnique(String username, String studentNo) {
        Long usernameCount = userMapper.selectCount(Wrappers.<SysUser>lambdaQuery()
                .eq(SysUser::getUsername, username));
        if (usernameCount != null && usernameCount > 0) {
            throw new BusinessException(409, "用户名已存在");
        }
        if (StringUtils.hasText(studentNo)) {
            Long studentNoCount = userMapper.selectCount(Wrappers.<SysUser>lambdaQuery()
                    .eq(SysUser::getStudentNo, studentNo));
            if (studentNoCount != null && studentNoCount > 0) {
                throw new BusinessException(409, "学号/工号已存在");
            }
        }
    }

    private void requireAdmin(Long operatorId) {
        if (operatorId == null) {
            throw new BusinessException(403, "缺少操作人ID");
        }
        SysUser operator = userMapper.selectById(operatorId);
        if (operator == null || !Integer.valueOf(1).equals(operator.getStatus())
                || !"ADMIN".equals(operator.getRole())) {
            throw new BusinessException(403, "仅启用状态的管理员可执行该操作");
        }
    }

    private SysUser requireUser(Long id) {
        if (id == null) {
            throw new BusinessException("用户ID不能为空");
        }
        SysUser user = userMapper.selectById(id);
        if (user == null) {
            throw new BusinessException(404, "用户不存在");
        }
        return user;
    }

    private String normalizeBlankToNull(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    private UserVO toVO(SysUser user) {
        UserVO vo = new UserVO();
        vo.setId(user.getId());
        vo.setUsername(user.getUsername());
        vo.setRealName(user.getRealName());
        vo.setStudentNo(user.getStudentNo());
        vo.setCollege(user.getCollege());
        vo.setPhone(user.getPhone());
        vo.setRole(user.getRole());
        vo.setCreditScore(user.getCreditScore());
        vo.setStatus(user.getStatus());
        vo.setCreateTime(user.getCreateTime());
        vo.setUpdateTime(user.getUpdateTime());
        return vo;
    }
}
