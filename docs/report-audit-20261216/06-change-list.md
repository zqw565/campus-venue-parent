# 模板对齐修改与验收变更清单

## 1. 备份与输出

- 修改前备份：`docs/backup-20261216/`
  - `微服务架构系统开发综合实训_学生项目设计报告_A_用户与场馆模块.docx`
  - `微服务架构系统开发综合实训_学生项目设计报告_B_预约与评价统计模块.docx`
- 修改后输出：
  - `docs/微服务架构系统开发综合实训_学生项目设计报告_A_用户与场馆模块.docx`
  - `docs/微服务架构系统开发综合实训_学生项目设计报告_B_预约与评价统计模块.docx`
- 模板文件未修改。

## 2. A/B 模板补齐项

两份报告均以模板为基底重建，保留模板封面、填写与提交说明、考核表、标题样式3/4、表格样式36和原页眉页脚；补齐模板全部39个必需标题，无缺失。

### A 报告

- 4.1 按模板严格改写，补齐 user-service、venue-service、gateway-service 三个模块的流程图与 UML 时序图，共6张。
- 4.2 补齐全部实际 REST 接口，核心接口示例为 `POST /api/users/register`。
- 4.3 补齐分层表与 `VenueMapper.lockVenue`、`SysUserMapper.deductCredit` 实际代码片段。
- 4.4 如实说明无 Vue 前端，补齐 Swagger/Gateway JSON 表现层。
- 4.5 如实说明未引入 Quartz，补齐实际 `@Scheduled` 与 ECharts JSON 统计。
- 5.2 补齐 A 8项单元测试、2项接口记录和6项公共集成场景。
- 5.3/5.4 补齐 JMeter、禅道 BUG-3/BUG-4/DEV-01 与图5-1。
- 7.3/8.2 按 A 的真实职责重写工作量与个人思想。
- 增加附录A扩展真实截图7张。

### B 报告

- 4.1 按模板严格改写，补齐 reservation-service、feedback-service、gateway-service 三个模块的流程图与 UML 时序图，共6张。
- 4.2 补齐全部实际 REST 接口，核心接口示例为 `POST /api/reservations`。
- 4.3 补齐分层表与 `ReservationExpireTask`、`StatSnapshotMapper.upsert` 实际代码片段。
- 4.4 如实说明无 Vue 前端，补齐预约/评价 Swagger、Gateway JSON 与 ECharts JSON。
- 4.5 补齐实际 `@Scheduled` 过期任务和 ECharts 统计/快照说明。
- 5.2 补齐 B 10项单元测试、2项接口记录和6项公共集成场景。
- 5.3/5.4 保留公共 JMeter、禅道 BUG-3/BUG-4/DEV-01 与图5-1，突出 BUG-3 回归。
- 7.3/8.2 按 B 的真实职责重写工作量与个人思想。
- 增加附录B扩展真实截图6张。

## 3. 标黄项处理

模板13个标黄项在 A、B 中全部保留并标黄：

1. 2.3 服务治理设计与验证
2. 3.2 数据表结构与约束
3. 4 详细设计与系统实现
4. 4.1 核心业务流程与 UML 设计
5. 4.2 REST 接口设计
6. 4.3 后端分层设计与关键实现
7. 4.4 表现层设计与实现
8. 4.5 Quartz 定时任务与 ECharts 数据统计
9. 5.3 JMeter 压力测试
10. 5.4 禅道缺陷跟踪与回归测试
11. 7.2 Git 版本管理与协作记录
12. 7.3 本人工作量及成果核验
13. 8.2 技术感悟与职业思想

## 4. 公共内容保留方式

- 6张核心表的完整数据字典、4个逻辑库归属在 A、B 中全部出现；主责表先列并详细解析，协作表完整保留。
- 36个实际 REST 接口在 A、B 中全部出现，按各自模块优先排序并标注服务/主责。
- Gateway 公共流程图和 UML 图在 A、B 中均出现，均标注“A主责，B协作”。
- 公共 68项联调、JMeter、禅道缺陷与回归在 A、B 中均保留。
- 7.1 分工表同时列出 A、B、公共模块，写明主责/协作和证据边界。

## 5. 数据库/测试/代码差异化

- 数据库：
  - A：重点解析 `campus_user`、`campus_venue`，包含 `sys_user`、`venue` 实际DDL；完整保留 B 表数据字典。
  - B：重点解析 `campus_reservation`、`campus_feedback`，包含 `reservation`、`feedback`、`stat_snapshot` 实际DDL；完整保留 A 表数据字典。
- 测试：
  - A（`zqw565`）：2026-12-16 独立重跑8项用户/场馆 JUnit + 用户/场馆接口检查 + 公共测试主执行；场馆 JMeter 为既有历史记录。
  - B（`yjx144`）：2026-12-16 独立重跑10项预约/评价/统计 JUnit + 独立执行 reservation 与 feedback JMeter（各100请求、0错误）+ 复核公共68项联调。
- 代码：
  - A：VenueMapper 条件 UPDATE、SysUserMapper 原子扣分、Gateway 多分组响应式发现。
  - B：预约状态机/补偿、ReservationExpireTask、StatSnapshotMapper 幂等 upsert、B服务多分组发现。
- 两份报告第3章后长段落大量为公共治理/测试/部署事实，其余个人模块内容分别撰写，未用简单同义词替换。

## 6. 4.1 模块-UML 图对照

详见 `docs/report-audit-20261216/05-4.1-module-uml-crosswalk.md`。核验结果：

| 模块 | 流程图 | UML时序图 | 关键内容覆盖 | A报告 | B报告 |
|---|---|---|---|---|---|
| user-service | 图4-1-1 | 图4-2-1 | 状态1↔0、条件、409/401/403、Feign入站 | 有 | 无（数据/接口协作说明保留） |
| venue-service | 图4-1-2 | 图4-2-2 | PENDING/AVAILABLE/LOCKED/FINISHED/OFFLINE、403/409、Feign | 有 | 无（数据/接口协作说明保留） |
| reservation-service | 图4-1-1 | 图4-2-1 | 状态机、条件锁定、400/403/409、补偿/回滚、@Scheduled | 无（数据/接口协作说明保留） | 有 |
| feedback-service | 图4-1-2 | 图4-2-2 | 409/403/400、分页503、Feign聚合、快照幂等 | 无（数据/接口协作说明保留） | 有 |
| gateway-service（公共） | 图4-1-3 | 图4-2-3 | CORS200、404/503、lb://、多分组发现 | 有 | 有 |

## 7. 事实依据文件

- `README.md`
- `pom.xml` 与五个子模块 `pom.xml`
- `*/src/main/java/**`、`*/src/main/resources/application.yml`
- `*/src/test/java/**`
- `sql/campus_venue_init.sql`
- `docs/test-evidence/rerun-unit-yjx144-20261216.log`
- `docs/test-evidence/account-rerun-20261216/**`（A=zqw565、B=yjx144）
- `docs/test-evidence/public-integration-yjx144-20261216/**`
- `docs/test-evidence/jmeter-b-20261216/**`
- `docs/jmeter/reservation-load-test.jmx`、`docs/jmeter/stats-overview-load-test.jmx`
- `docs/test-evidence/a-runtime-screenshots-20261216/**`
- `docs/test-evidence/b-runtime-screenshots-20261216/**`
- `docs/test-evidence/screenshots/**`
- `docs/test-tools/RunIntegrationTests.ps1`、`RunPublicIntegrationRerun.ps1`
- 历史报告与既有证据仅用于已发生事实；历史日期均保留。

## 8. 验收结果

- 模板必需标题覆盖：A 39/39，B 39/39。
- 标黄项覆盖：A 13/13，B 13/13。
- 模板占位符/填写提示残留：0。
- 4.1 图组：A 6张、B 6张，均含流程图+UML图。
- 数据库表：A/B 均完整保留6张核心表。
- 图片关系：A 18张、B 17张，全部关系有效。
- ZIP/XML：A/B 均可解包读取，压缩包读取错误0，重复 `paraId` 0。
- 模板样式：`styles.xml` 与模板一致，未破坏标题样式。
- Word 属性：A=制作者 A，B=制作者 B，修改时间为2026-12-16。
- 账号测试：A（zqw565）8/8，B（yjx144）10/10；B复核公共68/68；B预约JMeter平均12.77ms/P95 17ms/0错误，统计概览JMeter平均27.09ms/P95 34ms/0错误。
- GitHub真实提交：B（yjx144）分支 `feature/yjx144-b-tests` 提交 `2af5b6037e78eb917a48928c2627121cdcc9798f`，作者/提交者均为 yjx144；提交内容111个文件，不含令牌和备份。

## 9. 仍需人工确认

1. A、B 真实姓名、学号、专业班级、指导教师。
2. B 分支 `feature/yjx144-b-tests` 的 PR 创建与合并决定；B提交ID已确认为 `2af5b60`，A历史提交已按用户确认归 `zqw565`。
3. 公共 `gateway-service` 已确认按“A主责、B协作”记录。
4. reservation-service、feedback-service 的 JMeter 性能测试已完成，证据见 `docs/test-evidence/jmeter-b-20261216/`。
5. 暂不补充真实前端页面；当前项目实际无 Vue/Element Plus 前端。
