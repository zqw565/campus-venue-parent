# 项目事实清单（2026-12-16）

## 1. 扫描范围

- 项目说明：`README.md`
- 父工程与模块：`pom.xml`、五个子模块的 `pom.xml`
- 源码与配置：`*/src/main/java/**`、`*/src/main/resources/application.yml`
- 数据库脚本：`sql/campus_venue_init.sql`
- 测试代码：`*/src/test/java/**`
- 测试记录：`docs/test-evidence/**`
- 历史报告与分工说明：`docs/课程设计报告.md`、原 Word 报告及本次 A/B 分工要求
- 模板：`docs/微服务架构系统开发综合实训_学生项目设计报告模板.docx`

## 2. 项目与模块事实

- 项目名称：校园活动与场馆预约平台。
- Maven 子模块：`user-service`、`venue-service`、`reservation-service`、`feedback-service`、`gateway-service`。
- 分工（依据本次任务要求及账号确认）：
  - A（GitHub 账号 `zqw565`，姓名/学号待确认）：主责 `user-service`、`venue-service`，主执行公共联调；协作复核 B 模块。
  - B（GitHub 账号 `yjx144`，姓名/学号待确认）：主责 `reservation-service`、`feedback-service`，辅助公共联调；协作复核 A 模块。
  - 公共：`gateway-service`、Nacos 服务发现与多分组适配、公共联调与部署验证，已确认按 A 主责、B 协作记录。
- 项目未开发 Vue/Element Plus 页面；表现层证据为 Springdoc Swagger UI、Gateway HTTP 响应和自动化脚本。
- 项目未引入 Quartz；实际使用 Spring `@Scheduled`，实现类为 `ReservationExpireTask`。

## 3. 技术版本事实

- JDK 17（本次重跑使用 Oracle OpenJDK 17.0.12）
- Spring Boot 3.2.4
- Spring Cloud 2023.0.1
- Spring Cloud Alibaba 2023.0.1.0
- MyBatis-Plus 3.5.5
- MySQL 8.0.34，Connector/J 8.0.33
- Nacos 2.3.2
- Spring Cloud Gateway 4.1.2
- OpenFeign 4.1.1、LoadBalancer 4.1.2
- Springdoc OpenAPI 2.3.0
- Maven Wrapper 3.9.9；本次本机重跑使用 Maven 3.9.5，父工程要求 Maven 3.8+
- 测试工具：JUnit 5、Mockito、PowerShell HttpClient、JMeter 5.6.3、禅道 22.7

## 4. 接口事实（由 Controller 映射实际扫描）

### user-service

- `POST /api/users/register`
- `POST /api/users/login`
- `GET /api/users/{id}`
- `PUT /api/users/{id}`
- `PUT /api/users/{id}/status`
- `GET /api/users/{id}/status`
- `PUT /api/users/{id}/credit/deduct`
- `GET /api/users`

### venue-service

- `POST /api/venues`
- `GET /api/venues`
- `GET /api/venues/{id}`
- `PUT /api/venues/{id}`
- `DELETE /api/venues/{id}`
- `PUT /api/venues/{id}/audit`
- `PUT /api/venues/{id}/offline`
- `PUT /api/venues/{id}/lock`
- `PUT /api/venues/{id}/unlock`
- `PUT /api/venues/{id}/finish`
- `GET /api/categories`
- `POST /api/categories`

### reservation-service

- `POST /api/reservations`
- `GET /api/reservations`
- `GET /api/reservations/{id}`
- `PUT /api/reservations/{id}/audit`
- `PUT /api/reservations/{id}/checkin`
- `PUT /api/reservations/{id}/complete`
- `PUT /api/reservations/{id}/cancel`
- `POST /api/reservations/expire-scan`

### feedback-service

- `POST /api/feedback`
- `GET /api/feedback`
- `GET /api/feedback/venue/{venueId}/average`
- `GET /api/stats/overview`
- `GET /api/stats/reservation-trend`
- `GET /api/stats/venue-usage`
- `GET /api/stats/score-distribution`
- `POST /api/stats/snapshot`

## 5. 数据库事实

- 4 个逻辑库、6 张核心表，不建立跨库外键：
  - `campus_user.sys_user`（A 主责）
  - `campus_venue.venue_category`、`campus_venue.venue`（A 主责）
  - `campus_reservation.reservation`（B 主责）
  - `campus_feedback.feedback`、`campus_feedback.stat_snapshot`（B 主责）
- 关键唯一约束：`sys_user.uk_username`、`sys_user.uk_student_no`、`venue_category.uk_category_name`、`reservation.uk_reservation_no`、`feedback.uk_reservation_user(reservation_id,user_id)`、`stat_snapshot.uk_date_venue(stat_date,venue_id)`。
- `feedback` 有 `CHECK(score BETWEEN 1 AND 5)`。
- `venue` 关键索引：`idx_publisher`、`idx_status`、`idx_category`、`idx_start_time`。
- `reservation` 关键索引：`idx_user`、`idx_venue`、`idx_status`、`idx_reservation_no`、`idx_create_time`、`idx_start_time`。
- 场馆原子更新由 `VenueMapper.lockVenue/unlockVenue/finishVenue` 单条条件 UPDATE 实现。
- 信用分扣减由 `SysUserMapper.deductCredit` 使用 `GREATEST(credit_score - points, 0)` 实现。
- 快照写入由 `StatSnapshotMapper.upsert` 使用 `ON DUPLICATE KEY UPDATE` 实现。

## 6. 服务治理与 Nacos 分组事实

- `user-service`、`venue-service`、`gateway-service`：默认注册分组 `zqw151`。
- `reservation-service`、`feedback-service`：默认注册分组 `yjx144`。
- B 的两个模块通过 `MultiGroupNacosDiscoveryConfiguration` 按 `yjx144,zqw151` 查询实例。
- Gateway 通过 `MultiGroupReactiveDiscoveryConfiguration` 按 `zqw151,yjx144` 查询实例。
- Gateway 配置 6 条 `lb://` 路由：user、venue、venue-category、reservation、feedback、stats。
- 2026-12-16 真实 Nacos 验证：5 个服务分别注册在指定分组，每个健康实例数为 1。

## 7. 测试事实

- A 单元测试：`UserServiceTest` 4 项、`VenueServiceTest` 4 项，共 8 项。
- B 单元测试：`ReservationServiceTest` 7 项、`FeedbackServiceTest` 2 项、`StatsServiceTest` 1 项，共 10 项。
- 按账号分工重跑：A（`zqw565`）于 2026-12-16 19:08:17—19:08:37 执行 A 模块 8 项全部通过，日志 `docs/test-evidence/account-rerun-20261216/rerun-A-unit-zqw565.log`；B（`yjx144`）于 20:27:23—20:27:30 执行 B 模块 10 项全部通过，日志 `docs/test-evidence/account-rerun-20261216/rerun-B-unit-yjx144.log`。
- 全量单元测试共 18 项，分组调整后历史重跑日志：`docs/test-evidence/rerun-unit-yjx144-20261216.log`。
- 公共端到端联调 68/68 通过，runId `20261216124740`，证据：`docs/test-evidence/public-integration-yjx144-20261216/`。
- B（`yjx144`）复核公共 68 项结果全部通过，记录：`docs/test-evidence/account-rerun-20261216/public-integration-b-review-yjx144.json`。
- 补充截图联调：A 批次 `20261216130945`、B 批次 `20261216125654`，均为 68/68 通过。
- 既有 JMeter 真实记录：50 线程、5 秒 Ramp-Up、2 次循环、100 请求，错误率 0%，平均 71.52 ms，P95 605.90 ms，吞吐量 20.59 请求/s；证据为历史 2026-12-15 记录。
- B 新增 JMeter 真实记录（账号 `yjx144`，2026-12-16）：
  - reservation-service `GET /api/reservations?page=1&size=10`：100 样本、0 错误、平均 12.77 ms、P95 17 ms、吞吐 20.57 请求/s。
  - feedback-service `GET /api/stats/overview`：100 样本、0 错误、平均 27.09 ms、P95 34 ms、吞吐 20.49 请求/s。
  - JTL、HTML、summary：`docs/test-evidence/jmeter-b-20261216/`。
- 既有禅道真实记录：5 个模块、24 条用例（18 项 JUnit + 6 个集成场景），24/24 通过；BUG-3（统计分页 500 超过 @Max(100)，修复为 100）和 BUG-4（Gateway actuator 默认关闭，显式启用）已解决；另记录 DEV-01 IDE 配置问题。

## 8. Git 与协作事实

- 仓库地址（既有文档记录）：`https://github.com/zqw565/campus-venue-parent`。
- 既有报告记录的 main 分支提交：`24d428f`、`a9f5aa5`、`f61af1c`、`19c2aad`、`3df989c`。按用户确认，A 账号 `zqw565` 是此前提交与测试使用的账号，以上历史提交归 A。
- B 账号为 `yjx144`；2026-12-16 B 模块单元测试、B JMeter 压测和公共联调复核证据已独立生成。
- B 账号 `yjx144` 已在分支 `feature/yjx144-b-tests` 实际提交：`2af5b6037e78eb917a48928c2627121cdcc9798f`（作者/提交者 GitHub 登录名均为 yjx144，父提交 `ff1400c19d80306aeadf8026b66427e7ca269119`）。
- 提交 URL：`https://github.com/zqw565/campus-venue-parent/commit/2af5b6037e78eb917a48928c2627121cdcc9798f`；结构化记录：`docs/report-audit-20261216/github-b-commit-c1.json`。
- PR 与合并操作尚未创建，待 A 审核。

## 9. 缺失或待人工确认

- A/B 的真实姓名、学号、专业班级、指导教师（Git 账号已确认：A=`zqw565`，B=`yjx144`）。
- B 分支 `feature/yjx144-b-tests` 的 PR 创建与合并决定（commit ID 已确认为 `2af5b60`）。
- 公共 `gateway-service` 已确认按 A 主责、B 协作记录。
- reservation/feedback 的 JMeter 已完成；无需再列为待补项。
- 是否提交真实前端页面；当前项目未包含 Vue/Element Plus 前端。
