# campus-venue-parent

校园活动与场馆预约平台，基于 JDK 17、Spring Boot 3.2.4、Spring Cloud 2023.0.1、Spring Cloud Alibaba 2023.0.1.0、MyBatis-Plus 3.5.5、MySQL 8.0 和 Nacos 2.x 的 Maven 多模块微服务课程设计项目。

本工程已完成全模块编译与单元测试验证：

- `mvn compile`：6 个 Reactor 工程全部成功。
- `mvn test`：18 个 JUnit 5 测试全部通过（覆盖 TC01～TC15，并额外覆盖预约保存失败补偿）。
- `mvn clean package`：5 个可执行 Spring Boot JAR 全部生成。
- 真实端到端联调：在 MySQL 8.0.34 + Nacos 2.3.2 环境完成 68/68 项检查；A/网关分组为 `zqw151`（user-service、venue-service、gateway-service），B 模块分组为 `yjx144`（reservation-service、feedback-service），并通过多分组发现保持跨分组 Feign 与 Gateway 路由正常。证据：`docs/test-evidence/public-integration-yjx144-20261216/`。
- JMeter 5.6.3 实测：50 线程、5 秒 Ramp-Up、每线程 2 次循环，共 100 次请求；吞吐量 20.59 请求/s，平均响应 71.52 ms，P95 605.90 ms，错误率 0%。
- 禅道 22.7 实测：建立“校园活动与场馆预约平台”产品、测试项目与 V1.0 迭代，维护 5 个用例模块、24 条测试用例和 1 个系统测试单；24/24 条通过、0 条失败，登记并修复回归 2 个真实缺陷（BUG-3、BUG-4）。
- 运行态冒烟测试：关闭 Nacos 注册并将数据库指向不可达端口（Hikari `initializationFailTimeout=-1`）后，5 个 JAR 仍成功启动，4 个业务服务的 Swagger UI 与 `/v3/api-docs` 均返回 200；证据：`runtime-logs/resilience-smoke-results.json`。
- Nacos 分组更新实测（2026-12-16）：`zqw151` 中 user-service、venue-service、gateway-service 各有 1 个健康实例，`yjx144` 中 reservation-service、feedback-service 各有 1 个健康实例；跨分组发现与 68 项联调全部通过，真实截图与分组验证见 `docs/test-evidence/public-integration-yjx144-20261216/nacos-services-yjx144-20261216.png` 与 `nacos-group-verification.json`。
- B 模块补充实机截图（2026-12-16）：在隔离环境再次执行 68/68 联调期间抓取 reservation-service Swagger、feedback-service Swagger、Gateway 预约详情响应与统计概览响应；截图、原始响应和 68 项结果见 `docs/test-evidence/b-runtime-screenshots-20261216/`。
- A 模块补充实机截图（2026-12-16）：在隔离环境再次执行 68/68 联调期间抓取 user-service Swagger UI 与 Gateway 用户状态接口真实响应，并修正 A 附录图号；截图、原始响应和 68 项结果见 `docs/test-evidence/a-runtime-screenshots-20261216/`。
- 初始化密码 `123456` 的 BCrypt 哈希已使用 `BCryptPasswordEncoder(10)` 生成并验证匹配。

## IntelliJ IDEA 模块识别

工程已包含 `.idea/modules.xml`、5 个子模块 `.iml`、Java 17 编译级别、Lombok 注解处理与 UTF-8 编码配置。

如果修改配置时 IntelliJ IDEA 正打开着项目：

1. 执行 `File -> Close Project` 后重新打开 `campus-venue-parent`。
2. 如出现 `Load Maven Project` 提示，点击加载。
3. 在右侧 Maven 工具窗口点击 `Reload All Maven Projects`，让 IDE 附加完整依赖库。
4. 确认 `Project Structure -> Project SDK` 为 JDK 17。

正常的工程视图应满足：

- 5 个服务显示为 Maven 模块。
- `src/main/java` 为蓝色 Sources Root，`src/test/java` 为绿色 Test Sources Root。
- Java 文件显示蓝色圆形 `C` 图标，而不是橙色咖啡杯。
- `com.campus.user`、`com.campus.venue` 等包名自动折叠。

---

## 1. 项目目录树

```text
campus-venue-parent
├── pom.xml                          # 父工程：只做模块聚合、依赖版本与构建插件管理，无 src 目录
├── README.md
├── docs
│   └── 课程设计报告.md
├── sql
│   └── campus_venue_init.sql        # Navicat 可直接执行的 4 库完整初始化脚本
├── user-service                     # 端口 8081，服务名 user-service
│   ├── pom.xml
│   └── src
│       ├── main
│       │   ├── java/com/campus/user
│       │   │   ├── UserServiceApplication.java
│       │   │   ├── aop/WebLogAspect.java
│       │   │   ├── common/{Result,PageResult}.java
│       │   │   ├── config/{MybatisPlusConfig,OpenApiConfig,PasswordConfig}.java
│       │   │   ├── controller/UserController.java
│       │   │   ├── dto/{UserRegisterDTO,UserLoginDTO,UserUpdateDTO}.java
│       │   │   ├── entity/SysUser.java
│       │   │   ├── exception/{BusinessException,GlobalExceptionHandler}.java
│       │   │   ├── feign/package-info.java
│       │   │   ├── mapper/SysUserMapper.java
│       │   │   ├── service/UserService.java
│       │   │   ├── service/impl/UserServiceImpl.java
│       │   │   └── vo/{UserVO,InternalUserStatusVO}.java
│       │   └── resources/application.yml
│       └── test/java/com/campus/user/service/UserServiceTest.java
├── venue-service                    # 端口 8082，服务名 venue-service
│   ├── pom.xml
│   └── src
│       ├── main
│       │   ├── java/com/campus/venue
│       │   │   ├── VenueServiceApplication.java
│       │   │   ├── aop/WebLogAspect.java
│       │   │   ├── common/{Result,PageResult}.java
│       │   │   ├── config/{MybatisPlusConfig,OpenApiConfig}.java
│       │   │   ├── controller/{VenueController,CategoryController}.java
│       │   │   ├── dto/{VenueCreateDTO,VenueUpdateDTO,CategoryCreateDTO}.java
│       │   │   ├── entity/{Venue,VenueCategory}.java
│       │   │   ├── exception/{BusinessException,GlobalExceptionHandler}.java
│       │   │   ├── feign/UserClient.java
│       │   │   ├── feign/dto/UserStatusDTO.java
│       │   │   ├── mapper/{VenueMapper,VenueCategoryMapper}.java
│       │   │   ├── service/VenueService.java
│       │   │   ├── service/impl/VenueServiceImpl.java
│       │   │   └── vo/{VenueVO,VenueCategoryVO}.java
│       │   └── resources/application.yml
│       └── test/java/com/campus/venue/service/VenueServiceTest.java
├── reservation-service              # 端口 8083，服务名 reservation-service
│   ├── pom.xml
│   └── src
│       ├── main
│       │   ├── java/com/campus/reservation
│       │   │   ├── ReservationServiceApplication.java
│       │   │   ├── aop/WebLogAspect.java
│       │   │   ├── common/{Result,PageResult}.java
│       │   │   ├── config/{MybatisPlusConfig,OpenApiConfig}.java
│       │   │   ├── controller/ReservationController.java
│       │   │   ├── dto/ReservationCreateDTO.java
│       │   │   ├── entity/Reservation.java
│       │   │   ├── exception/{BusinessException,GlobalExceptionHandler}.java
│       │   │   ├── feign/{UserClient,VenueClient}.java
│       │   │   ├── feign/dto/{UserStatusDTO,VenueDTO}.java
│       │   │   ├── mapper/ReservationMapper.java
│       │   │   ├── service/ReservationService.java
│       │   │   ├── service/impl/ReservationServiceImpl.java
│       │   │   ├── task/ReservationExpireTask.java
│       │   │   └── vo/ReservationVO.java
│       │   └── resources/application.yml
│       └── test/java/com/campus/reservation/service/ReservationServiceTest.java
├── feedback-service                 # 端口 8084，服务名 feedback-service
│   ├── pom.xml
│   └── src
│       ├── main
│       │   ├── java/com/campus/feedback
│       │   │   ├── FeedbackServiceApplication.java
│       │   │   ├── aop/WebLogAspect.java
│       │   │   ├── common/{Result,PageResult}.java
│       │   │   ├── config/{MybatisPlusConfig,OpenApiConfig}.java
│       │   │   ├── controller/{FeedbackController,StatsController}.java
│       │   │   ├── dto/FeedbackCreateDTO.java
│       │   │   ├── entity/{Feedback,StatSnapshot}.java
│       │   │   ├── exception/{BusinessException,GlobalExceptionHandler}.java
│       │   │   ├── feign/{ReservationClient,VenueClient}.java
│       │   │   ├── feign/dto/{FeignPageResult,ReservationDTO,VenueDTO}.java
│       │   │   ├── mapper/{FeedbackMapper,StatSnapshotMapper}.java
│       │   │   ├── service/{FeedbackService,StatsService}.java
│       │   │   ├── service/impl/{FeedbackServiceImpl,StatsServiceImpl}.java
│       │   │   └── vo/{FeedbackVO,VenueAverageVO,ScoreCountVO,StatsOverviewVO,ChartDataVO}.java
│       │   └── resources/application.yml
│       └── test/java/com/campus/feedback/service
│           ├── FeedbackServiceTest.java
│           └── StatsServiceTest.java
└── gateway-service                  # 端口 8080，服务名 gateway-service
    ├── pom.xml                      # 只有 spring-cloud-starter-gateway，无 spring-boot-starter-web
    └── src/main
        ├── java/com/campus/gateway
        │   ├── GatewayServiceApplication.java
        │   └── filter/RequestLogGlobalFilter.java
        └── resources/application.yml
```

---

## 2. 父工程 pom.xml

文件：[pom.xml](pom.xml)

版本矩阵：

| 组件 | 版本 |
| --- | --- |
| JDK | 17（`maven.compiler.release=17`） |
| Spring Boot | 3.2.4 |
| Spring Cloud | 2023.0.1 |
| Spring Cloud Alibaba | 2023.0.1.0 |
| MyBatis-Plus | 3.5.5 |
| MySQL Connector/J | 8.0.33 |
| Springdoc OpenAPI | 2.3.0 |
| Nacos Client | 2.3.2（由 Spring Cloud Alibaba BOM 管理） |

父工程继承 `spring-boot-starter-parent:3.2.4`，只声明 `modules`、`properties`、`dependencyManagement` 与 `pluginManagement`，不包含任何业务依赖或源码，原有 `src` 目录已删除。

---

## 3. 模块 pom.xml

- [user-service/pom.xml](user-service/pom.xml)
- [venue-service/pom.xml](venue-service/pom.xml)
- [reservation-service/pom.xml](reservation-service/pom.xml)
- [feedback-service/pom.xml](feedback-service/pom.xml)
- [gateway-service/pom.xml](gateway-service/pom.xml)

关键依赖约束：

- 4 个业务服务使用 `spring-boot-starter-web`、`spring-boot-starter-validation`、`spring-boot-starter-aop`、Nacos Discovery、MyBatis-Plus、MySQL Driver、Springdoc，并添加 Lombok 与测试依赖。
- `user-service` 使用 `spring-security-crypto` 的 `BCryptPasswordEncoder`，不引入完整 Spring Security 过滤器链。
- `venue-service`、`reservation-service`、`feedback-service` 额外引入 OpenFeign 与 Spring Cloud LoadBalancer。
- `gateway-service` 严禁引入 `spring-boot-starter-web`，只使用 `spring-cloud-starter-gateway`（WebFlux）、Nacos Discovery、LoadBalancer 与 Actuator。

---

## 4. Navicat 完整 SQL

脚本：[sql/campus_venue_init.sql](sql/campus_venue_init.sql)

包含：

- 4 个独立逻辑库：`campus_user`、`campus_venue`、`campus_reservation`、`campus_feedback`。
- 所有表、字段、默认值、索引、唯一约束与评分 CHECK 约束。
- 不创建跨库外键，跨服务仅保存业务 ID。
- 初始化账号、4 个场馆分类和 2 条 `AVAILABLE` 测试场馆。

初始化账号（明文密码均为 `123456`）：

| 用户名 | 明文密码 | 角色 | 姓名 |
| --- | --- | --- | --- |
| `student1` | `123456` | STUDENT | 张三 |
| `teacher1` | `123456` | TEACHER | 李老师 |
| `admin` | `123456` | ADMIN | 系统管理员 |

初始化 SQL 存储的 BCrypt 哈希为：

```text
$2a$10$t1XLGf0W9WiQR7hxm9VkqOoq7WKNzrX.Wx.NXxUfkPoSTkQiSHjky
```

该哈希由 `BCryptPasswordEncoder(10)` 生成，并用 `matches("123456", hash)` 验证通过。登录时 Service 只使用 BCrypt 校验，不在数据库保存明文。

---

## 5. 各服务 application.yml

- [user-service/src/main/resources/application.yml](user-service/src/main/resources/application.yml)
- [venue-service/src/main/resources/application.yml](venue-service/src/main/resources/application.yml)
- [reservation-service/src/main/resources/application.yml](reservation-service/src/main/resources/application.yml)
- [feedback-service/src/main/resources/application.yml](feedback-service/src/main/resources/application.yml)
- [gateway-service/src/main/resources/application.yml](gateway-service/src/main/resources/application.yml)

支持的环境变量：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `MYSQL_HOST` | `127.0.0.1` | MySQL 地址 |
| `MYSQL_PORT` | `3306` | MySQL 端口 |
| `MYSQL_USERNAME` | `root` | MySQL 用户名 |
| `MYSQL_PASSWORD` | 无，必须设置 | MySQL 密码，禁止写回源码或配置文件 |
| `NACOS_SERVER_ADDR` | `127.0.0.1:8848` | Nacos 地址 |
| `NACOS_NAMESPACE` | 空 | Nacos 命名空间 |
| `NACOS_GROUP` | A/网关 `zqw151`；B `yjx144` | Nacos 服务注册分组 |
| `NACOS_DISCOVERY_GROUPS` | B `yjx144,zqw151`；网关 `zqw151,yjx144` | 多分组服务发现查询顺序，用于混合分组下跨服务发现 |
| `SERVICE_IP` | `127.0.0.1` | 注册到 Nacos 的实例 IP |

三个调用方服务的 Feign 默认配置为：

```yaml
spring:
  cloud:
    openfeign:
      client:
        config:
          default:
            connect-timeout: 3000
            read-timeout: 5000
            logger-level: basic
```

---

## 6. 公共分层类

由于父工程要求只做依赖管理且只允许 5 个子模块，每个业务服务在自己的包下保留同构公共类，不额外增加 common 子模块：

| 类型 | user-service | venue-service | reservation-service | feedback-service |
| --- | --- | --- | --- | --- |
| `Result<T>` | `com.campus.user.common.Result` | `com.campus.venue.common.Result` | `com.campus.reservation.common.Result` | `com.campus.feedback.common.Result` |
| `BusinessException` | `com.campus.user.exception` | `com.campus.venue.exception` | `com.campus.reservation.exception` | `com.campus.feedback.exception` |
| `GlobalExceptionHandler` | `com.campus.user.exception` | `com.campus.venue.exception` | `com.campus.reservation.exception` | `com.campus.feedback.exception` |
| `MybatisPlusConfig` | `com.campus.user.config` | `com.campus.venue.config` | `com.campus.reservation.config` | `com.campus.feedback.config` |
| `OpenApiConfig` | `com.campus.user.config` | `com.campus.venue.config` | `com.campus.reservation.config` | `com.campus.feedback.config` |
| `WebLogAspect` | `com.campus.user.aop` | `com.campus.venue.aop` | `com.campus.reservation.aop` | `com.campus.feedback.aop` |

统一响应格式为：

```json
{
  "code": 200,
  "message": "success",
  "data": {}
}
```

`MybatisPlusConfig` 注册 `MybatisPlusInterceptor` 和 `PaginationInnerInterceptor(DbType.MYSQL)`；`WebLogAspect` 记录 Controller 的 HTTP 方法、URI、耗时与异常；`GlobalExceptionHandler` 处理业务异常、Jakarta 参数校验异常、唯一键冲突和 Feign 调用异常。

---

## 7. user-service

源码目录：`user-service/src/main/java/com/campus/user`

接口：

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/users/register` | 注册，BCrypt 加密，默认 `creditScore=100`、`status=1` |
| POST | `/api/users/login` | 校验用户名、BCrypt 密码和启用状态 |
| GET | `/api/users/{id}` | 脱敏用户详情 |
| PUT | `/api/users/{id}` | 修改 `realName`、`college`、`phone` |
| PUT | `/api/users/{id}/status?status=0\|1` | 管理员修改状态 |
| GET | `/api/users/{id}/status` | 内部接口：`id/status/role/creditScore` |
| PUT | `/api/users/{id}/credit/deduct?points=5` | 内部接口：原子扣分，最低 0 |
| GET | `/api/users` | 分页及 `username/role/status` 筛选 |

关键点：

- `UserVO` 不包含 `password` 字段，任何查询接口都不会泄露密码哈希。
- 用户名与学号/工号唯一，Service 前置校验并由数据库唯一索引兜底，捕获 `DuplicateKeyException`。
- 信用分使用单条 SQL `GREATEST(credit_score - #{points}, 0)` 原子扣减。
- 状态修改接口要求管理员身份，见下方“操作人身份约定”。

---

## 8. venue-service

源码目录：`venue-service/src/main/java/com/campus/venue`

接口：

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/venues` | 发布场馆，Feign 校验发布者启用，初始 `PENDING_AUDIT` |
| GET | `/api/venues` | 分页，支持 `name/categoryId/status/minFee/maxFee` |
| GET | `/api/venues/{id}` | 详情，供预约/评价服务 Feign 调用 |
| PUT | `/api/venues/{id}` | 发布者或管理员修改，校验状态 |
| DELETE | `/api/venues/{id}` | 删除待审核/下架场馆，或下架可用/已结束场馆 |
| PUT | `/api/venues/{id}/audit?pass=true\|false` | 管理员审核：`PENDING_AUDIT -> AVAILABLE/OFFLINE` |
| PUT | `/api/venues/{id}/offline` | 发布者或管理员下架，仅 `AVAILABLE -> OFFLINE` |
| GET | `/api/categories` | 查询分类 |
| POST | `/api/categories` | 新增分类 |
| PUT | `/api/venues/{id}/lock?reservationNo=xxx` | 原子锁定，仅 `AVAILABLE` |
| PUT | `/api/venues/{id}/unlock?reservationNo=xxx` | 原子解锁，仅匹配单号的 `LOCKED` |
| PUT | `/api/venues/{id}/finish?reservationNo=xxx` | 原子结束，仅匹配单号的 `LOCKED` |

并发控制 SQL 位于 `VenueMapper`：

```sql
UPDATE venue
SET status = 'LOCKED', locked_reservation_no = #{reservationNo}, update_time = NOW()
WHERE id = #{id} AND status = 'AVAILABLE';

UPDATE venue
SET status = 'AVAILABLE', locked_reservation_no = NULL, update_time = NOW()
WHERE id = #{id} AND status = 'LOCKED' AND locked_reservation_no = #{reservationNo};

UPDATE venue
SET status = 'FINISHED', update_time = NOW()
WHERE id = #{id} AND status = 'LOCKED' AND locked_reservation_no = #{reservationNo};
```

锁定、解锁、结束均是单条条件更新，没有“先查询再修改”的竞态窗口。

---

## 9. reservation-service

源码目录：`reservation-service/src/main/java/com/campus/reservation`

接口：

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/reservations` | 创建预约 |
| GET | `/api/reservations` | 分页，支持 `reservationNo/userId/venueId/status` |
| GET | `/api/reservations/{id}` | 预约详情 |
| PUT | `/api/reservations/{id}/audit?pass=true\|false` | 管理员审核 |
| PUT | `/api/reservations/{id}/checkin` | `APPROVED -> CHECKED_IN` |
| PUT | `/api/reservations/{id}/complete` | `CHECKED_IN/APPROVED -> COMPLETED`，调用场馆 `finish` |
| PUT | `/api/reservations/{id}/cancel` | `PENDING_AUDIT/APPROVED -> CANCELLED`，调用场馆 `unlock` |
| POST | `/api/reservations/expire-scan` | 手动触发过期扫描 |

创建预约核心流程：

1. Feign 调用用户服务，校验用户存在、启用且 `creditScore >= 60`。
2. Feign 查询场馆，校验存在且状态为 `AVAILABLE`。
3. 校验 `venue.publisherId != userId`，不能预约自己发布的场馆。
4. 校验开始时间早于结束时间、参与人数合法且不超过容量。
5. 生成 `RSV + 时间 + 随机串` 唯一预约单号。
6. Feign 调用场馆条件锁定。
7. 锁定成功后保存 `PENDING_AUDIT` 预约，`feeSnapshot` 与 `venueName` 均来自场馆服务，不接收客户端金额。
8. 本地保存失败时调用 `unlock`，且解锁 SQL 要求锁定单号匹配，不会误释放其他预约。
9. 锁定超时/结果不确定时，先查询场馆状态：若已被当前单号锁定则继续；否则调用带单号条件的补偿解锁并返回业务错误，不盲目重复锁定。

状态机：

```text
PENDING_AUDIT --审核通过--> APPROVED --签到--> CHECKED_IN --完成--> COMPLETED
      |                         |
      +--审核拒绝/取消/超时-------+--取消/过期未签到--> CANCELLED
```

完成或取消后的终态不可再次变更。

`ReservationExpireTask` 使用 `@Scheduled`：

- 默认每 60 秒扫描一次，启动 30 秒后首次执行。
- `PENDING_AUDIT` 超过 `reservation.audit-timeout-minutes=30` 自动取消并解锁。
- `APPROVED` 在预约开始时间超过 `reservation.checkin-timeout-minutes=30` 后自动取消并解锁。
- 每次最多处理 200 条，避免单次任务占用过多连接。
- 配置位于 [reservation-service/src/main/resources/application.yml](reservation-service/src/main/resources/application.yml)。

---

## 10. feedback-service

源码目录：`feedback-service/src/main/java/com/campus/feedback`

接口：

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/feedback` | 对已完成预约评价 |
| GET | `/api/feedback` | 分页，支持 `venueId/userId/reservationId` |
| GET | `/api/feedback/venue/{venueId}/average` | 场馆平均分与评价数 |
| GET | `/api/stats/overview` | 总预约数、总场馆数、签到率、平均分 |
| GET | `/api/stats/reservation-trend?days=7` | ECharts `categories/values` 预约趋势 |
| GET | `/api/stats/venue-usage` | ECharts 各场馆预约量 |
| GET | `/api/stats/score-distribution` | ECharts 1～5 分评价数量 |
| POST | `/api/stats/snapshot` | 生成当日统计快照 |

关键点：

- 评价前通过 Feign 查询预约，要求 `COMPLETED`，且预约 `userId` 等于请求 `userId`。
- `venueId` 从预约详情获取，不接受客户端伪造。
- 先业务校验，再由 `uk_reservation_user(reservation_id, user_id)` 唯一约束兜底重复评价。
- 统计服务不直连预约库和场馆库，通过 Feign 分页拉取聚合；评价与快照只访问本地 `campus_feedback` 库。
- `POST /api/stats/snapshot` 使用 `INSERT ... ON DUPLICATE KEY UPDATE` 按 `(stat_date, venue_id)` 幂等写入快照。

---

## 11. gateway-service

源码目录：`gateway-service/src/main/java/com/campus/gateway`

- `GatewayServiceApplication`：`@SpringBootApplication` + `@EnableDiscoveryClient`。
- `RequestLogGlobalFilter`：全局记录请求方法、路径、耗时、响应状态码与完成信号。
- 路由配置：[gateway-service/src/main/resources/application.yml](gateway-service/src/main/resources/application.yml)。

所有路由均使用 `lb://服务名`：

| 路径前缀 | 目标服务 |
| --- | --- |
| `/api/users/**` | `lb://user-service` |
| `/api/venues/**` | `lb://venue-service` |
| `/api/categories/**` | `lb://venue-service` |
| `/api/reservations/**` | `lb://reservation-service` |
| `/api/feedback/**` | `lb://feedback-service` |
| `/api/stats/**` | `lb://feedback-service` |

跨域通过 `spring.cloud.gateway.globalcors` 配置，允许常见 HTTP 方法、请求头和预检请求。

---

## 12. JUnit 测试

测试类：

- [UserServiceTest.java](user-service/src/test/java/com/campus/user/service/UserServiceTest.java)
- [VenueServiceTest.java](venue-service/src/test/java/com/campus/venue/service/VenueServiceTest.java)
- [ReservationServiceTest.java](reservation-service/src/test/java/com/campus/reservation/service/ReservationServiceTest.java)
- [FeedbackServiceTest.java](feedback-service/src/test/java/com/campus/feedback/service/FeedbackServiceTest.java)
- [StatsServiceTest.java](feedback-service/src/test/java/com/campus/feedback/service/StatsServiceTest.java)

用例映射：

| 编号 | 覆盖场景 | 测试类 |
| --- | --- | --- |
| TC01 | 合法注册，密码 BCrypt 存储，VO 脱敏 | `UserServiceTest` |
| TC02 | 重复用户名、重复学号注册失败 | `UserServiceTest` |
| TC03 | 错误密码登录失败 | `UserServiceTest` |
| TC04 | 有效用户发布场馆，初始 `PENDING_AUDIT` | `VenueServiceTest` |
| TC05 | 容量小于 1、负费用参数失败 | `VenueServiceTest` |
| TC06 | 管理员审核通过，`AVAILABLE` | `VenueServiceTest` |
| TC07 | 预约成功，锁定场馆，`PENDING_AUDIT`，金额取场馆服务 | `ReservationServiceTest` |
| TC08 | 预约自己发布的场馆失败 | `ReservationServiceTest` |
| TC09 | 信用分不足 60 预约失败 | `ReservationServiceTest` |
| TC10 | 审核通过并签到，`CHECKED_IN` | `ReservationServiceTest` |
| TC11 | 完成预约，调用场馆 `finish` | `ReservationServiceTest` |
| TC12 | 取消预约，调用场馆 `unlock` | `ReservationServiceTest` |
| TC13 | 对未完成预约评价失败 | `FeedbackServiceTest` |
| TC14 | 对已完成预约评价成功 | `FeedbackServiceTest` |
| TC15 | 统计概览返回 ECharts 可用 JSON 字段 | `StatsServiceTest` |
| 附加 | 预约保存失败触发带单号补偿解锁 | `ReservationServiceTest` |

执行命令：

```bash
mvn clean test
```

---

## 13. 启动顺序与命令

严格按以下顺序启动：

1. Nacos
2. MySQL 并执行 SQL
3. `user-service`
4. `venue-service`
5. `reservation-service`
6. `feedback-service`
7. `gateway-service`

### 13.1 启动 Nacos 2.x

下载 Nacos 2.x，进入其 `bin` 目录执行单机模式：

```bat
startup.cmd -m standalone
```

访问 `http://127.0.0.1:8848/nacos` 确认 Nacos 正常。

### 13.2 初始化数据库

在 Navicat 中新建 MySQL 8.0 连接，打开并执行 [sql/campus_venue_init.sql](sql/campus_venue_init.sql)。

如本机 MySQL 密码不是 `123456`，在启动各服务前设置环境变量：

```powershell
$env:MYSQL_USERNAME = "root"
$env:MYSQL_PASSWORD = "你的密码"
```

### 13.3 编译打包

```bash
mvn clean package
```

也可使用 Wrapper：

```bat
mvnw.cmd clean package
```

### 13.4 启动 5 个服务

在 5 个终端分别执行：

```bash
java -jar user-service/target/user-service-1.0.0.jar
java -jar venue-service/target/venue-service-1.0.0.jar
java -jar reservation-service/target/reservation-service-1.0.0.jar
java -jar feedback-service/target/feedback-service-1.0.0.jar
java -jar gateway-service/target/gateway-service-1.0.0.jar
```

也可在 IntelliJ IDEA 中按上述顺序运行各启动类。Nacos 服务列表中，`zqw151` 分组应出现 user-service、venue-service、gateway-service，`yjx144` 分组应出现 reservation-service、feedback-service，各为 1 个健康实例。

---

## 14. Swagger 与网关验证地址

- user-service：http://localhost:8081/swagger-ui/index.html
- venue-service：http://localhost:8082/swagger-ui/index.html
- reservation-service：http://localhost:8083/swagger-ui/index.html
- feedback-service：http://localhost:8084/swagger-ui/index.html
- 网关验证基地址：http://localhost:8080

网关示例：

```text
GET http://localhost:8080/api/venues?page=1&size=10
GET http://localhost:8080/api/categories
POST http://localhost:8080/api/users/login
```

### 操作人身份约定

本项目按课程设计要求聚焦微服务业务与角色校验，未实现 JWT 登录态。需要角色/归属校验的接口通过以下任一方式传入当前操作人 ID：

- 请求头：`X-User-Id: 3`
- 查询参数：`operatorId=3`

服务端不信任客户端传入的角色，而是根据 `operatorId` 通过 `user-service` 查询真实角色与启用状态。初始化数据中：

- 学生张三：`1`
- 教师李老师：`2`
- 管理员：`3`

涉及接口：

- 修改用户状态：必须为管理员。
- 修改/删除/下架场馆：场馆发布者或管理员。
- 审核场馆：管理员。
- 审核预约：管理员。
- 签到/完成/取消预约：预约人或管理员。

---

## Postman 联调验证顺序

以下示例通过网关 `http://localhost:8080` 调用。Postman 中设置 `Content-Type: application/json`。这些步骤可用于手工复现；本次自动化真实联调已通过 Gateway 执行 68 项检查，结果保存在 `runtime-logs/integration-results.json`。

### 第 1 步：验证默认账号登录

```http
POST http://localhost:8080/api/users/login
```

```json
{
  "username": "student1",
  "password": "123456"
}
```

分别将用户名替换为 `teacher1`、`admin` 验证三个初始账号。

### 第 2 步：注册新用户（TC01/TC02）

```http
POST http://localhost:8080/api/users/register
```

```json
{
  "username": "student2",
  "password": "123456",
  "realName": "王五",
  "studentNo": "2021002",
  "college": "计算机学院",
  "phone": "13800138004",
  "role": "STUDENT"
}
```

再次提交相同用户名或相同学号，应返回 `code=409`。

### 第 3 步：查询分类和初始场馆

```http
GET http://localhost:8080/api/categories
GET http://localhost:8080/api/venues?page=1&size=10&status=AVAILABLE
```

### 第 4 步：教师发布新场馆（TC04/TC05）

```http
POST http://localhost:8080/api/venues
```

```json
{
  "publisherId": 2,
  "categoryId": 1,
  "name": "创新讲堂",
  "venueType": "报告厅",
  "location": "东区教学楼A101",
  "description": "用于课程设计答辩与创新讲座",
  "capacity": 150,
  "fee": 180.00,
  "startTime": "2027-01-01T08:00:00",
  "endTime": "2027-12-31T22:00:00"
}
```

记录返回的场馆 `id`（例如 `3`）。将 `capacity` 改为 `0` 或 `fee` 改为 `-1` 验证参数校验。

### 第 5 步：管理员审核场馆（TC06）

```http
PUT http://localhost:8080/api/venues/3/audit?pass=true
X-User-Id: 3
```

场馆状态应变为 `AVAILABLE`。

### 第 6 步：学生创建预约（TC07～TC09）

```http
POST http://localhost:8080/api/reservations
```

```json
{
  "userId": 1,
  "venueId": 3,
  "startTime": "2027-05-01T09:00:00",
  "endTime": "2027-05-01T11:30:00",
  "participants": 50
}
```

应在预约服务生成 `PENDING_AUDIT` 记录，同时场馆服务中该场馆变为 `LOCKED`。

验证失败场景：

- `userId=2` 预约自己发布的场馆，应返回“不能预约自己发布的场馆”。
- 将场地改为已被锁定的 `venueId`，应返回“场馆不可预约或已被其他预约锁定”。
- 调用内部扣分接口后再创建预约，可验证信用分低于 60 被拒绝。

```http
PUT http://localhost:8080/api/users/1/credit/deduct?points=5
```

### 第 7 步：管理员审核预约（TC10）

```http
PUT http://localhost:8080/api/reservations/{reservationId}/audit?pass=true
X-User-Id: 3
```

预约状态变为 `APPROVED`。

### 第 8 步：预约人签到

```http
PUT http://localhost:8080/api/reservations/{reservationId}/checkin
X-User-Id: 1
```

预约状态变为 `CHECKED_IN`。

### 第 9 步：完成预约（TC11）

```http
PUT http://localhost:8080/api/reservations/{reservationId}/complete
X-User-Id: 1
```

预约状态变为 `COMPLETED`，场馆状态变为 `FINISHED`。

### 第 10 步：提交评价（TC13/TC14）

```http
POST http://localhost:8080/api/feedback
```

```json
{
  "reservationId": 1,
  "userId": 1,
  "score": 5,
  "content": "场馆设施完善，预约和签到流程顺畅。"
}
```

重复提交应返回 `code=409`；对未完成预约提交应返回“仅已完成的预约可以评价”。

### 第 11 步：验证取消与解锁（TC12）

使用另一个 `AVAILABLE` 场馆创建新预约，然后执行：

```http
PUT http://localhost:8080/api/reservations/{newReservationId}/cancel
X-User-Id: 1
```

预约应变为 `CANCELLED`，场馆应恢复为 `AVAILABLE`。

### 第 12 步：验证统计接口（TC15）

```http
GET http://localhost:8080/api/stats/overview
GET http://localhost:8080/api/stats/reservation-trend?days=7
GET http://localhost:8080/api/stats/venue-usage
GET http://localhost:8080/api/stats/score-distribution
GET http://localhost:8080/api/feedback/venue/3/average
POST http://localhost:8080/api/stats/snapshot
```

### 第 13 步：手动验证过期扫描

```http
POST http://localhost:8080/api/reservations/expire-scan
```

返回值表示本次自动取消并释放场馆的预约数量。

---

## JMeter 压测脚本与实测结果

目标接口：`GET http://localhost:8080/api/venues?page=1&size=10`

测试脚本：[docs/jmeter/venue-load-test.jmx](docs/jmeter/venue-load-test.jmx)

实测参数：

- Thread Group：Number of Threads = `50`
- Ramp-up period = `5` 秒
- Loop Count = `2`（50 × 2 = 100 次总请求）
- HTTP Request Method = `GET`
- HTTP Header Manager：`Accept: application/json`
- Response Assertion：响应码 `200`，响应体包含 `"code":200`
- Duration Assertion：`3000ms`

实测结果：

| 指标 | 结果 |
| --- | --- |
| 请求总数 | 100 |
| 成功/失败 | 100 / 0 |
| 错误率 | 0.00% |
| 吞吐量 | 20.59 请求/s |
| 平均响应时间 | 71.52 ms |
| P95 响应时间 | 605.90 ms |
| 最小/最大响应时间 | 10 ms / 944 ms |

实测证据：

- 原始 JTL：`runtime-logs/jmeter-results.jtl`
- HTML Dashboard：`runtime-logs/jmeter-report/index.html`
- 汇总 JSON：`runtime-logs/jmeter-summary.json`
- 端到端结果：`runtime-logs/integration-results.json`

50 并发场馆锁定验证：使用 50 个并发请求调用 `PUT /api/venues/{id}/lock`，仅 1 个请求成功，49 个按业务规则冲突，获胜预约单号可正常解锁恢复 `AVAILABLE`。

预约创建压测建议使用多个测试用户与多个 `AVAILABLE` 场馆，避免“单场馆只能有一个有效预约”的规则导致大量预期失败。

---

## 禅道 22.7 测试与缺陷跟踪

测试环境：本机禅道 22.7（`http://127.0.0.1/zentao`）+ Chrome 158 + Windows 11。

禅道中实际建立的测试资产：

| 对象 | 实际记录 |
| --- | --- |
| 产品 | 校园活动与场馆预约平台（ID 1） |
| 项目/迭代 | 校园活动与场馆预约平台微服务实训（项目 ID 2）/ V1.0核心功能测试迭代（执行 ID 3） |
| 提测构建 | V1.0.0（构建 ID 1），SCM 地址为 GitHub 仓库 |
| 测试用例 | 5 个模块（用户管理、场馆管理、预约管理、评价统计、集成部署），共 24 条 |
| 系统测试单 | V1.0.0 系统测试单（真实环境）（ID 1），24 条全部执行并通过，最终状态为已完成/已关闭 |
| 缺陷 | BUG-3 统计分页 500 超限导致 503；BUG-4 Gateway actuator 路由端点默认关闭导致 404；均状态为已解决（fixed）并完成回归 |

测试结果与证据：

- 结构化结果：本地工作区 `runtime-logs/zentao-results.json`；GitHub 归档 `docs/test-evidence/zentao-results.json`
- 截图清单：本地工作区 `report-assets/screenshots/zentao-manifest.json`；GitHub 归档 `docs/test-evidence/zentao-manifest.json`
- 真实界面截图 6 张：项目视图、24 条用例库、测试单详情、24/24 执行结果、缺陷列表、BUG-3 修复详情，归档于 `docs/test-evidence/screenshots/zentao-*.png`
- 报告已写入第 5.4 节、第 9 章测试结论、附录自查清单和附录 C；报告中不保存禅道账号、密码或临时 Token

可复现脚本位于工作区 `report-tools/` 并同步归档到本仓库 `docs/test-tools/`：`RunZenTaoTest.ps1`、`CaptureZenTaoScreenshots.ps1`、`UpdateReportWithZenTao.ps1`。脚本通过环境变量 `ZENTAO_PASSWORD` 获取临时密码，不在源码中硬编码凭据。

如需从模板重新生成完整报告，顺序为：`FillReport.ps1` → `AppendScreenshotsToReport.ps1` → `UpdateReportWithZenTao.ps1`；最后一步负责写入禅道结果表、正文结论和附录 C，因此不要跳过。

---

## 15. 常见启动错误排查

### 15.1 Gateway 与 Spring MVC 冲突

症状：网关启动时报 `Spring MVC found on classpath, which is incompatible with Spring Cloud Gateway`。

排查：

```bash
mvn -pl gateway-service dependency:tree
```

确认 `gateway-service` 没有直接或间接引入 `spring-boot-starter-web` / `spring-webmvc`。本工程只使用 `spring-cloud-starter-gateway` 和 WebFlux。

### 15.2 Feign 503 / Load balancer does not have available server

排查顺序：

1. 被调用服务是否已启动。
2. Nacos 控制台服务列表中是否有健康实例。
3. `spring.application.name` 是否与 `@FeignClient(name=...)` 完全一致。
4. 调用方是否有 `spring-cloud-starter-loadbalancer`。
5. 是否误写死 IP，而不是通过 Nacos 服务名调用。
6. 多网卡环境下可设置 `SERVICE_IP=127.0.0.1` 后重启服务。

### 15.3 Nacos 未注册

检查：

- Nacos 是否以单机模式运行：`startup.cmd -m standalone`。
- `NACOS_SERVER_ADDR` 是否为 `127.0.0.1:8848`。
- Nacos 2.x 需要客户端可访问 gRPC 端口，除 8848 外还需保证 9848/9849 端口未被防火墙拦截。
- 服务启动日志是否有 `nacos registry ... register finished`。

### 15.4 MySQL 密码或时区错误

典型报错：`Access denied for user 'root'@'localhost'`、`Public Key Retrieval is not allowed`、`Unknown database 'campus_user'`。

处理：

- 确认 4 个数据库已通过 SQL 脚本创建。
- 设置 `MYSQL_USERNAME`、`MYSQL_PASSWORD` 为 Navicat 中实际可用凭据。
- 本工程 JDBC URL 已包含 `allowPublicKeyRetrieval=true&useSSL=false&serverTimezone=Asia/Shanghai`。
- MySQL 8.0 用户认证插件建议使用 `caching_sha2_password` 或 `mysql_native_password`，不要使用过旧驱动。

### 15.5 分页插件未生效

症状：`GET /api/users` 等接口返回全部记录且 `total=0`。

处理：

- 确认使用 MyBatis-Plus 3.5.5 的 `MybatisPlusInterceptor`。
- 确认添加的是 `PaginationInnerInterceptor(DbType.MYSQL)`。
- 确认分页配置类位于各服务启动类所在包及其子包内。
- 确认 `paginationInterceptor.setMaxLimit(500L)` 未将正常页大小意外限制。

### 15.6 修改、审核或取消接口返回缺少操作人

受保护接口需要传入 `X-User-Id` 请求头或 `operatorId` 查询参数，并保证该用户在数据库中存在、状态为 1。审核接口要求 `ADMIN`，修改/下架场馆要求发布者或 `ADMIN`，预约操作要求预约人或 `ADMIN`。

### 15.7 审核场馆时报“场馆不可预约或已被锁定”

同一场馆同一时刻只允许存在一个有效预约。取消、审核拒绝、完成或过期扫描后，场馆状态才会释放或结束。联调时可重新执行 SQL 或通过取消流程恢复 `AVAILABLE`。

### 15.8 中文乱码

- 确保 MySQL 数据库与表字符集为 `utf8mb4`。
- Navicat 执行 SQL 前确认连接编码为 UTF-8。
- IDEA 的 Maven Runner、File Encodings 设置为 UTF-8。
- 命令行启动 JAR 时使用 `-Dfile.encoding=UTF-8`。

---

## 课程设计报告

已提供可直接扩展、排版后用于提交的报告稿：[docs/课程设计报告.md](docs/课程设计报告.md)。最终 Word 报告（含真实运行截图、禅道 22.7 测试截图及缺陷回归记录）归档在 `docs/` 下。
