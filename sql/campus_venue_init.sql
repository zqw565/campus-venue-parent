-- =====================================================================
-- 校园活动与场馆预约平台 初始化脚本
-- 适用：MySQL 8.0+ / Navicat
-- 说明：4 个独立逻辑库，不建立跨库外键，跨服务仅通过业务 ID 逻辑关联。
-- 初始化账号明文密码统一为：123456
-- 下方存储的是 Spring Security BCryptPasswordEncoder(10) 生成并校验通过的哈希。
-- =====================================================================

SET NAMES utf8mb4;

-- =====================================================================
-- 1. 用户库 campus_user
-- =====================================================================
CREATE DATABASE IF NOT EXISTS `campus_user`
    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE `campus_user`;

DROP TABLE IF EXISTS `sys_user`;
CREATE TABLE `sys_user` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '用户ID',
    `username` VARCHAR(50) NOT NULL COMMENT '用户名',
    `password` VARCHAR(255) NOT NULL COMMENT 'BCrypt密码哈希',
    `real_name` VARCHAR(50) DEFAULT NULL COMMENT '真实姓名',
    `student_no` VARCHAR(30) DEFAULT NULL COMMENT '学号/工号',
    `college` VARCHAR(100) DEFAULT NULL COMMENT '学院',
    `phone` VARCHAR(20) DEFAULT NULL COMMENT '手机号',
    `role` VARCHAR(20) NOT NULL DEFAULT 'STUDENT' COMMENT 'STUDENT/TEACHER/ORGANIZER/ADMIN',
    `credit_score` INT NOT NULL DEFAULT 100 COMMENT '信用分',
    `status` TINYINT NOT NULL DEFAULT 1 COMMENT '1启用 0禁用',
    `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_username` (`username`),
    UNIQUE KEY `uk_student_no` (`student_no`),
    KEY `idx_role` (`role`),
    KEY `idx_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='平台用户表';

-- 初始化密码明文均为 123456
INSERT INTO `sys_user`
    (`id`, `username`, `password`, `real_name`, `student_no`, `college`, `phone`, `role`, `credit_score`, `status`)
VALUES
    (1, 'student1', '$2a$10$t1XLGf0W9WiQR7hxm9VkqOoq7WKNzrX.Wx.NXxUfkPoSTkQiSHjky',
     '张三', '2021001', '计算机学院', '13800138001', 'STUDENT', 100, 1),
    (2, 'teacher1', '$2a$10$t1XLGf0W9WiQR7hxm9VkqOoq7WKNzrX.Wx.NXxUfkPoSTkQiSHjky',
     '李老师', 'T001', '计算机学院', '13800138002', 'TEACHER', 100, 1),
    (3, 'admin', '$2a$10$t1XLGf0W9WiQR7hxm9VkqOoq7WKNzrX.Wx.NXxUfkPoSTkQiSHjky',
     '系统管理员', 'A001', '教务处', '13800138003', 'ADMIN', 100, 1);

-- =====================================================================
-- 2. 场馆库 campus_venue
-- =====================================================================
CREATE DATABASE IF NOT EXISTS `campus_venue`
    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE `campus_venue`;

DROP TABLE IF EXISTS `venue`;
DROP TABLE IF EXISTS `venue_category`;

CREATE TABLE `venue_category` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '分类ID',
    `name` VARCHAR(50) NOT NULL COMMENT '分类名称',
    `description` VARCHAR(200) DEFAULT NULL COMMENT '分类描述',
    `status` TINYINT NOT NULL DEFAULT 1 COMMENT '1启用 0停用',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_category_name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='场馆分类表';

CREATE TABLE `venue` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '场馆ID',
    `publisher_id` BIGINT NOT NULL COMMENT '发布者用户ID（逻辑关联campus_user.sys_user.id）',
    `category_id` BIGINT NOT NULL COMMENT '分类ID',
    `name` VARCHAR(200) NOT NULL COMMENT '场馆/活动名称',
    `venue_type` VARCHAR(50) DEFAULT NULL COMMENT '报告厅/体育馆/活动室等',
    `location` VARCHAR(200) DEFAULT NULL COMMENT '位置',
    `description` TEXT COMMENT '描述',
    `capacity` INT NOT NULL DEFAULT 1 COMMENT '容量',
    `fee` DECIMAL(10,2) NOT NULL DEFAULT 0.00 COMMENT '费用',
    `start_time` DATETIME DEFAULT NULL COMMENT '开放开始时间',
    `end_time` DATETIME DEFAULT NULL COMMENT '开放结束时间',
    `status` VARCHAR(30) NOT NULL DEFAULT 'PENDING_AUDIT'
        COMMENT 'PENDING_AUDIT/AVAILABLE/LOCKED/FINISHED/OFFLINE',
    `locked_reservation_no` VARCHAR(64) DEFAULT NULL COMMENT '当前锁定预约单号',
    `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (`id`),
    KEY `idx_publisher` (`publisher_id`),
    KEY `idx_status` (`status`),
    KEY `idx_category` (`category_id`),
    KEY `idx_start_time` (`start_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='场馆表';

INSERT INTO `venue_category` (`id`, `name`, `description`, `status`) VALUES
    (1, '报告厅', '适合举办讲座、报告、会议和文艺演出', 1),
    (2, '体育馆', '适合举办体育比赛、训练和大型校园活动', 1),
    (3, '活动室', '适合社团活动、小型研讨和排练', 1),
    (4, '教室', '适合课程、培训和小组讨论', 1);

INSERT INTO `venue`
    (`id`, `publisher_id`, `category_id`, `name`, `venue_type`, `location`, `description`,
     `capacity`, `fee`, `start_time`, `end_time`, `status`, `locked_reservation_no`)
VALUES
    (1, 2, 1, '大学生活动中心报告厅', '报告厅', '东区大学生活动中心1层',
     '配备舞台、灯光、音响和投影设备，可承接讲座与文艺活动。',
     300, 300.00, '2026-01-01 08:00:00', '2028-12-31 22:00:00', 'AVAILABLE', NULL),
    (2, 3, 2, '校体育馆', '体育馆', '西区体育中心',
     '室内综合体育馆，可用于篮球、羽毛球比赛及大型校园活动。',
     1200, 800.00, '2026-01-01 08:00:00', '2028-12-31 22:00:00', 'AVAILABLE', NULL);

-- =====================================================================
-- 3. 预约库 campus_reservation
-- =====================================================================
CREATE DATABASE IF NOT EXISTS `campus_reservation`
    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE `campus_reservation`;

DROP TABLE IF EXISTS `reservation`;
CREATE TABLE `reservation` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '预约ID',
    `reservation_no` VARCHAR(64) NOT NULL COMMENT '预约单号',
    `user_id` BIGINT NOT NULL COMMENT '预约人用户ID（逻辑关联用户库）',
    `venue_id` BIGINT NOT NULL COMMENT '场馆ID（逻辑关联场馆库）',
    `venue_name` VARCHAR(200) DEFAULT NULL COMMENT '场馆名称快照',
    `fee_snapshot` DECIMAL(10,2) DEFAULT NULL COMMENT '费用快照（来源于场馆服务）',
    `start_time` DATETIME DEFAULT NULL COMMENT '预约开始时间',
    `end_time` DATETIME DEFAULT NULL COMMENT '预约结束时间',
    `participants` INT NOT NULL DEFAULT 1 COMMENT '参与人数',
    `status` VARCHAR(30) NOT NULL DEFAULT 'PENDING_AUDIT'
        COMMENT 'PENDING_AUDIT/APPROVED/CANCELLED/CHECKED_IN/COMPLETED',
    `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_reservation_no` (`reservation_no`),
    KEY `idx_user` (`user_id`),
    KEY `idx_venue` (`venue_id`),
    KEY `idx_status` (`status`),
    KEY `idx_reservation_no` (`reservation_no`),
    KEY `idx_create_time` (`create_time`),
    KEY `idx_start_time` (`start_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='场馆预约表';

-- =====================================================================
-- 4. 评价与统计库 campus_feedback
-- =====================================================================
CREATE DATABASE IF NOT EXISTS `campus_feedback`
    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE `campus_feedback`;

DROP TABLE IF EXISTS `feedback`;
DROP TABLE IF EXISTS `stat_snapshot`;

CREATE TABLE `feedback` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '评价ID',
    `reservation_id` BIGINT NOT NULL COMMENT '预约ID（逻辑关联预约库）',
    `user_id` BIGINT NOT NULL COMMENT '评价用户ID（逻辑关联用户库）',
    `venue_id` BIGINT NOT NULL COMMENT '场馆ID（逻辑关联场馆库）',
    `score` TINYINT NOT NULL COMMENT '评分 1~5',
    `content` VARCHAR(500) DEFAULT NULL COMMENT '评价内容',
    `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_reservation_user` (`reservation_id`, `user_id`),
    KEY `idx_venue` (`venue_id`),
    KEY `idx_user` (`user_id`),
    KEY `idx_reservation` (`reservation_id`),
    CONSTRAINT `chk_feedback_score` CHECK (`score` BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='场馆评价表';

CREATE TABLE `stat_snapshot` (
    `id` BIGINT NOT NULL AUTO_INCREMENT COMMENT '快照ID',
    `stat_date` DATE NOT NULL COMMENT '统计日期',
    `venue_id` BIGINT DEFAULT NULL COMMENT '场馆ID',
    `reservation_count` INT NOT NULL DEFAULT 0 COMMENT '预约数',
    `checkin_count` INT NOT NULL DEFAULT 0 COMMENT '签到数',
    `avg_score` DECIMAL(5,2) DEFAULT NULL COMMENT '平均评分',
    `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uk_date_venue` (`stat_date`, `venue_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='每日统计快照表';

-- =====================================================================
-- 初始化完成
-- 可登录账号（明文密码均为 123456）：
--   student1 / 123456  -> STUDENT 张三
--   teacher1 / 123456  -> TEACHER 李老师
--   admin    / 123456  -> ADMIN 系统管理员
-- =====================================================================
