# 4.1 UML 图绘图依据

本目录 PNG 由 `docs/test-tools/GenerateTemplateUmlDiagrams.ps1` 基于实际源码、配置和接口绘制，不是占位图。每张图均由程序生成，包含状态转换、条件分支、异常路径和跨服务调用。

| 文件 | 模块与角色 | 依据 |
|---|---|---|
| `user-flow.png` | user-service，A主责/B协作 | `UserController`、`UserServiceImpl`、`SysUserMapper`、`UserVO`、`InternalUserStatusVO` |
| `user-sequence.png` | user-service，A主责/B协作 | 用户注册/登录/状态接口、Feign 入站调用、`Result<T>` 与业务异常码 |
| `venue-flow.png` | venue-service，A主责/B协作 | `VenueController`、`CategoryController`、`VenueServiceImpl`、`VenueMapper`、`UserClient` |
| `venue-sequence.png` | venue-service，A主责/B协作 | `VenueMapper.lockVenue/unlockVenue/finishVenue` 条件 UPDATE、`UserClient` 状态/角色校验 |
| `reservation-flow.png` | reservation-service，B主责/A协作 | `ReservationController`、`ReservationServiceImpl`、`ReservationExpireTask`、`ReservationMapper`、Feign 补偿 |
| `reservation-sequence.png` | reservation-service，B主责/A协作 | 创建预约链路、`UserClient`/`VenueClient` 跨服务调用、INSERT 异常补偿与状态回滚 |
| `feedback-flow.png` | feedback-service，B主责/A协作 | `FeedbackController`、`StatsController`、`StatsServiceImpl`、`FeedbackMapper`、`StatSnapshotMapper` |
| `feedback-sequence.png` | feedback-service，B主责/A协作 | 评价校验、`ReservationClient`/`VenueClient` 分页聚合、BUG-3 分页上限与快照 upsert |
| `gateway-flow.png` | gateway-service（公共），A主责/B协作 | `application.yml` 6条路由、CORS、`RequestLogGlobalFilter`、`MultiGroupReactiveDiscoveryConfiguration` |
| `gateway-sequence.png` | gateway-service（公共），A主责/B协作 | Gateway 路由、负载均衡、多分组查询 `zqw151/yjx144`、404/503异常 |

说明：项目没有 Mermaid CLI、PlantUML 或 Graphviz 渲染环境，因此使用 PowerShell GDI+ 直接渲染 PNG；图内类型、模块、负责人和异常/分支说明与报告图注一致。
