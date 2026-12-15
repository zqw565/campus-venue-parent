param(
    [string]$TemplatePath = "D:\SpringBoot\实训\微服务架构系统开发综合实训_学生项目设计报告模板.docx",
    [string]$OutputPath = "D:\SpringBoot\实训\微服务架构系统开发综合实训_学生项目设计报告_校园活动与场馆预约平台.docx",
    [string]$AssetsDir = "D:\SpringBoot\实训\report-assets"
)

$ErrorActionPreference = "Stop"

function Convert-ToWordText([string]$text) {
    if ($null -eq $text) { return "" }
    return $text.Replace("`r`n", "`r").Replace("`n", "`r")
}

function Format-Range($range, [string]$kind = "body") {
    if ($kind -eq "plain") { return }
    $range.Font.Color = 0
    $range.Font.Bold = 0
    $range.Font.Italic = 0
    $range.ParagraphFormat.SpaceBefore = 0
    $range.ParagraphFormat.SpaceAfter = 0

    if ($kind -eq "code") {
        $range.Font.Name = "Consolas"
        $range.Font.NameAscii = "Consolas"
        $range.Font.NameFarEast = "宋体"
        $range.Font.NameOther = "Consolas"
        $range.Font.Size = 9.5
        $range.ParagraphFormat.Alignment = 0
        $range.ParagraphFormat.LineSpacingRule = 0
        $range.ParagraphFormat.FirstLineIndent = 0
        $range.ParagraphFormat.LeftIndent = 12
    } else {
        $range.Font.Name = "Times New Roman"
        $range.Font.NameAscii = "Times New Roman"
        $range.Font.NameFarEast = "宋体"
        $range.Font.NameOther = "Times New Roman"
        $range.Font.Size = 10.5
        $range.ParagraphFormat.Alignment = 3
        $range.ParagraphFormat.LineSpacingRule = 1
        $range.ParagraphFormat.FirstLineIndent = 21
        $range.ParagraphFormat.LeftIndent = 0
        $range.ParagraphFormat.RightIndent = 0
    }
}

function Replace-Once($doc, [string]$oldText, [string]$newText, [string]$kind = "body") {
    $rng = $doc.Content
    $find = $rng.Find
    $find.ClearFormatting()
    $find.Text = $oldText
    $find.Forward = $true
    $find.Wrap = 0
    $find.Format = $false
    $find.MatchCase = $true
    if (-not $find.Execute()) {
        throw "未找到待替换文本：$oldText"
    }
    $start = $rng.Start
    $rng.Text = Convert-ToWordText $newText
    $end = $rng.End
    $result = $doc.Range($start, $end)
    Format-Range $result $kind
}

function Replace-ParagraphContaining($doc, [string]$needle, [string]$newText, [string]$kind = "plain") {
    foreach ($p in $doc.Paragraphs) {
        $text = $p.Range.Text
        if ($text.Contains($needle)) {
            $r = $p.Range.Duplicate
            $r.End = $r.End - 1
            $start = $r.Start
            $r.Text = Convert-ToWordText $newText
            $end = $r.End
            $result = $doc.Range($start, $end)
            Format-Range $result $kind
            return
        }
    }
    throw "未找到包含文本的段落：$needle"
}

function Remove-FillTips($doc) {
    for ($i = $doc.Paragraphs.Count; $i -ge 1; $i--) {
        $p = $doc.Paragraphs.Item($i)
        $text = $p.Range.Text
        if ($text.TrimStart().StartsWith("【填写提示】")) {
            $p.Range.Delete() | Out-Null
        }
    }
}

function Set-CellData($table, [int]$row, [int]$col, [string]$text, [double]$fontSize = 9.0, [bool]$bold = $false, [int]$align = 0) {
    $cell = $table.Cell($row, $col)
    $cell.Range.Text = Convert-ToWordText $text
    $r = $cell.Range
    $r.Font.Name = "Times New Roman"
    $r.Font.NameAscii = "Times New Roman"
    $r.Font.NameFarEast = "宋体"
    $r.Font.NameOther = "Times New Roman"
    $r.Font.Size = $fontSize
    $r.Font.Color = 0
    $r.Font.Bold = if ($bold) { 1 } else { 0 }
    $r.Font.Italic = 0
    $r.ParagraphFormat.Alignment = $align
    $r.ParagraphFormat.SpaceBefore = 0
    $r.ParagraphFormat.SpaceAfter = 0
    $r.ParagraphFormat.LineSpacingRule = 0
    $r.ParagraphFormat.FirstLineIndent = 0
    $table.Rows.Item($row).HeightRule = 0
}

function Ensure-TableRows($table, [int]$totalRows) {
    while ($table.Rows.Count -lt $totalRows) {
        $table.Rows.Add() | Out-Null
    }
    while ($table.Rows.Count -gt $totalRows -and $table.Rows.Count -gt 1) {
        $table.Rows.Item($table.Rows.Count).Delete()
    }
}

function Fill-DataRows($table, $rows, [double]$fontSize = 9.0, [int[]]$centerCols = @()) {
    $totalRows = 1 + $rows.Count
    Ensure-TableRows $table $totalRows
    for ($r = 0; $r -lt $rows.Count; $r++) {
        $values = $rows[$r]
        for ($c = 0; $c -lt $values.Count; $c++) {
            $align = if ($centerCols -contains ($c + 1)) { 1 } else { 0 }
            Set-CellData $table ($r + 2) ($c + 1) ([string]$values[$c]) $fontSize $false $align
        }
    }
}

function Insert-TableImage(
    $doc,
    [int]$tableIndex,
    [string]$imageName,
    [string]$description,
    [double]$maxHeight = 330,
    [int]$imageRow = 1,
    [int]$descriptionRow = 2
) {
    $table = $doc.Tables.Item($tableIndex)
    $row = $table.Rows.Item($imageRow)
    $row.HeightRule = 0
    $cell = $table.Cell($imageRow, 1)
    $cell.Range.Text = ""
    $target = $cell.Range.Duplicate
    $target.Collapse(1)
    $imagePath = Join-Path $AssetsDir $imageName
    if (-not (Test-Path -LiteralPath $imagePath)) {
        throw "图片不存在：$imagePath"
    }
    $shape = $doc.InlineShapes.AddPicture($imagePath, $false, $true, $target)
    $maxWidth = 430
    try {
        if ($cell.Width -gt 120) { $maxWidth = [Math]::Min(450, $cell.Width - 14) }
    } catch {
        $maxWidth = 430
    }
    $ratio = $shape.Height / $shape.Width
    $width = $maxWidth
    $height = $width * $ratio
    if ($height -gt $maxHeight) {
        $height = $maxHeight
        $width = $height / $ratio
    }
    $shape.LockAspectRatio = 0
    $shape.Width = $width
    $shape.Height = $height
    $cell.Range.ParagraphFormat.Alignment = 1
    $table.Rows.Item($imageRow).HeightRule = 0
    Set-CellData $table $descriptionRow 1 $description 9.0 $false 1
}

if (-not (Test-Path -LiteralPath $TemplatePath)) {
    throw "Word 模板不存在：$TemplatePath"
}
if (-not (Test-Path -LiteralPath $AssetsDir)) {
    throw "配图目录不存在：$AssetsDir"
}

[System.IO.File]::Copy($TemplatePath, $OutputPath, $true)

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $null

try {
    $doc = $word.Documents.Open($OutputPath, $false, $false)
    $doc.TrackRevisions = $false

    # -------------------------------------------------------------------------
    # 封面与填写说明
    # -------------------------------------------------------------------------
    Replace-ParagraphContaining $doc "项目名称：" "项目名称：校园活动与场馆预约平台" "plain"
    Replace-ParagraphContaining $doc "完成日期：" "完成日期：2026年12月15日" "plain"
    Replace-Once $doc "以实际开发的企业级电商项目为对象" "以实际开发的校园活动与场馆预约平台微服务项目为对象" "plain"

    # -------------------------------------------------------------------------
    # 第1章 正文
    # -------------------------------------------------------------------------
    $p11 = (@'
本项目面向高校校园活动与场馆预约场景，围绕“用户—场馆—预约—评价统计”业务闭环设计并实现校园活动与场馆预约平台。传统人工登记方式存在场馆信息分散、审核流程不透明、同一场馆重复预约、取消后资源未及时释放、评价数据难汇总等问题。平台将业务划分为 user-service、venue-service、reservation-service、feedback-service 和 gateway-service 五个 Maven 子模块，分别承担用户管理、场馆管理、预约履约、评价统计和统一入口职责。
项目目标是：第一，实现用户注册、BCrypt 登录校验、角色与启用状态管理及信用分扣减；第二，支持场馆分类、发布、管理员审核、修改、下架与分页查询；第三，通过数据库条件更新实现场馆原子锁定，完成预约审核、签到、完成、取消和过期自动扫描；第四，仅允许对已完成预约评价并防止重复评价；第五，通过 Feign 聚合生成 ECharts 可直接使用的统计数据；第六，通过 Nacos、OpenFeign 和 Spring Cloud Gateway 体现服务注册发现、远程调用与统一网关能力。
项目边界为后端微服务系统、接口测试、单元测试与部署说明。本项目未开发 Vue 前端页面，使用 Swagger UI、自动化 HTTP 联调脚本和 Gateway 接口进行联调，Postman 验证顺序作为可复现接口用例保留；定时任务采用 Spring @Scheduled，未引入 Quartz；统计服务通过本地 stat_snapshot 表保存快照。本人独立完成 5 个模块的架构设计、数据库、业务代码、异常处理、测试与文档。
'@).Trim()
    Replace-Once $doc "［在此填写］" $p11 "body"

    $p13 = (@'
（1）安全性：密码使用 BCrypt 单向哈希存储，任何用户 VO 均不包含 password 字段；用户状态、信用分由 user-service 统一维护；场馆修改、审核、下架及预约审核、签到、完成、取消均通过用户服务校验真实角色与资源归属。
（2）可靠性与一致性：场馆锁定、解锁和结束采用单条条件 UPDATE，防止并发超订；预约创建保存失败时按预约单号补偿解锁；Feign 超时或结果不确定时先查询场馆状态再执行单号匹配的补偿；状态转换失败时回滚本地状态。
（3）性能与并发：分页页大小上限为 100，HikariCP 最大连接数 10；Feign 连接超时 3 秒、读取超时 5 秒；统计接口按 100 条分页通过 Feign 聚合；场馆抢占场景依靠数据库行锁而非 JVM 锁。
（4）易用性与可维护性：每个业务服务采用 entity、dto、vo、mapper、service、service.impl、controller、feign、config、aop 分层；所有控制器提供 @Tag、@Operation 与 Springdoc Swagger UI；统一使用 Result<T> 与 BusinessException/GlobalExceptionHandler 描述成功和失败语义。
（5）数据隔离：同一 MySQL 实例中建立 campus_user、campus_venue、campus_reservation、campus_feedback 四个独立逻辑库，不建立跨库外键，服务不得直连其他服务数据库。
'@).Trim()
    Replace-Once $doc "［在此填写］" $p13 "body"

    $p43 = (@'
服务拆分依据是业务能力与数据所有权一致。user-service 只维护账号、角色、状态与信用分；venue-service 维护场馆分类、生命周期与并发锁定状态；reservation-service 维护预约状态机与履约过程；feedback-service 维护评价、平均分、统计快照及聚合结果。gateway-service 不持有数据，只负责统一入口。
数据边界方面，预约表保存 venue_name 与 fee_snapshot 作为历史快照，避免场馆后续改名或改价影响历史订单；publisher_id、user_id、venue_id、reservation_id 均为逻辑业务 ID。跨服务一致性通过“本地状态校验 + 条件更新 + Feign 单号补偿 + 定时过期扫描”实现，而不是在数据库层建立外键或使用跨库事务。
治理策略方面，所有服务以相同包结构和 Result<T> 响应规范独立启动，Nacos 负责注册发现，Gateway 统一 lb:// 路由和跨域，Feign 客户端显式设置超时；内部接口与普通查询接口通过命名和职责区分，后续生产化可进一步引入 JWT、Seata/可靠消息与链路追踪。
'@).Trim()
    Replace-Once $doc "［服务拆分依据、数据边界及治理策略说明］" $p43 "body"

    # -------------------------------------------------------------------------
    # 第3章 正文
    # -------------------------------------------------------------------------
    Replace-ParagraphContaining $doc "所属服务：" "数据库核心表结构（4 个逻辑库、6 张核心业务表）" "body"

    $p53 = (@'
表结构设计遵循第三范式与业务可追溯原则。各表主键统一采用 BIGINT AUTO_INCREMENT；sys_user 对 username、student_no 建立唯一约束，feedback 对 (reservation_id, user_id) 建立唯一约束，从数据库层防止重复评价；stat_snapshot 对 (stat_date, venue_id) 建立唯一约束以支持 ON DUPLICATE KEY UPDATE 幂等写入。
索引方面，venue 按 publisher_id、status、category_id、start_time 建索引，reservation 按 user_id、venue_id、status、reservation_no 建索引，feedback 按 venue_id、user_id 建索引，覆盖列表筛选、归属校验和统计查询等高频路径。服务之间不建立跨库外键，但字段注释明确其逻辑关联对象，由应用层 Feign 校验保证有效性。
'@).Trim()
    Replace-Once $doc "［表结构规范性、索引及数据完整性设计说明］" $p53 "body"

    $p57 = (@'
每个业务服务仅访问自己的数据源。MyBatis-Plus 单条 CRUD、条件更新与分页查询由数据库自动提交或单条 SQL 原子完成；场馆 lock/unlock/finish 使用带状态与预约单号条件的单条 UPDATE，本身就是并发安全的最小事务单元。
跨服务操作不依赖跨库事务：预约创建先锁定场馆再保存预约，保存失败立即调用 unlock(venueId, reservationNo) 补偿；审核拒绝、取消和过期扫描先更新本地状态再调用解锁，若远端解锁失败则回滚本地状态；完成预约先更新本地 COMPLETED 再调用 finish，失败时回滚并记录日志。所有解锁/结束 SQL 都要求锁定单号匹配，因此补偿操作不会误释放其他预约。
'@).Trim()
    Replace-Once $doc "［事务边界、跨服务数据操作与一致性处理说明］" $p57 "body"

    # -------------------------------------------------------------------------
    # 第4章 正文
    # -------------------------------------------------------------------------
    $p68 = (@'
以创建预约为核心接口，请求与响应均使用 JSON。请求示例：POST /api/reservations
{
  "userId": 1,
  "venueId": 3,
  "startTime": "2027-05-01T09:00:00",
  "endTime": "2027-05-01T11:30:00",
  "participants": 50
}
成功响应示例：
{"code":200,"message":"success","data":{"id":1,"reservationNo":"RSV20261215...","userId":1,"venueId":3,"venueName":"创新讲堂","feeSnapshot":180.00,"status":"PENDING_AUDIT"}}
失败响应示例：
{"code":409,"message":"场馆不可预约或已被其他预约锁定","data":null}
Controller 使用 @Valid 与 jakarta.validation 注解校验入参；Service 再补充业务规则校验；GlobalExceptionHandler 将业务异常、字段校验错误、唯一键冲突及 Feign 异常统一转换为 Result<T>，不在 Controller 编写复杂业务或直接访问其他服务数据库。
'@).Trim()
    Replace-Once $doc "［选择一个核心接口，给出 JSON 请求/响应示例及错误响应说明］" $p68 "body"

    $p74 = (@'
本项目聚焦后端微服务能力，未包含 Vue/Element Plus 前端页面。当前表现层由三部分组成：Springdoc OpenAPI 2.3.0 提供的 Swagger UI 用于查看接口说明；自动化 HTTP 联调脚本（PowerShell HttpClient）通过 Gateway 按 README 顺序完成登录、发布、审核、预约、签到、完成、评价、统计等 68 项真实检查，Postman 验证顺序作为可复现接口用例保留；Spring Cloud Gateway 提供统一 /api/** 入口并配置跨域规则。
前后端数据交互统一使用 JSON 与 Result<T>。统计接口返回 ECharts 可直接消费的 categories/values 结构，后续前端只需通过 Ajax 请求 /api/stats/** 并绑定图表配置。异常信息由统一响应中的 code/message 返回，便于前端 toast 或表单提示。由于当前未开发前端，本报告不使用虚构的前端界面截图。
'@).Trim()
    Replace-Once $doc "［页面结构、关键交互及本人负责功能实现］" $p74 "body"

    # -------------------------------------------------------------------------
    # 第5章 正文
    # -------------------------------------------------------------------------
    Replace-Once $doc "［在此填写］" (@'
测试环境为 Windows 11、Oracle OpenJDK 17.0.12、Maven 3.9.9、Spring Boot 3.2.4、Spring Cloud 2023.0.1、Spring Cloud Alibaba 2023.0.1.0、MyBatis-Plus 3.5.5、MySQL 8.0.34、Nacos 2.3.2、Apache JMeter 5.6.3。
测试策略包括：① 使用 JUnit 5 + Mockito 对关键 Service 做单元测试，隔离 Mapper 与 Feign，覆盖 TC01~TC15 及保存失败补偿；② 使用 mvn package 验证全模块编译、测试和可执行 JAR 打包；③ 启动 MySQL 8.0.34 与 Nacos 2.3.2，执行初始化 SQL、启动 5 个服务，按真实业务链路完成 68 项端到端检查，覆盖权限、场馆生命周期、异常状态与真实定时过期扫描；④ 使用 JMeter 5.6.3 对网关场馆分页接口执行 50 线程、5 秒 Ramp-Up、每线程 2 次循环（共 100 次请求）压测，并配置 HTTP 200、业务 code=200 与 3000ms 响应时间断言。
'@).Trim() "body"

    $p89 = (@'
实际执行 mvn test，共运行 18 个 JUnit 5 用例，全部通过，0 失败、0 错误。测试代码位于各模块 src/test/java，Surefire 报告位于各模块 target/surefire-reports。TC01~TC15 覆盖注册、登录、场馆发布与审核、预约创建、外部信用校验、自预约校验、预约状态流转、取消、评价与统计等核心规则；附加用例验证本地预约保存异常时会使用同一 reservationNo 调用补偿解锁。
在真实 MySQL 8.0.34 + Nacos 2.3.2 环境中启动 5 个服务后，执行了 68 项端到端检查并全部通过：最小权限/角色校验、分类新增与查询、用户禁用/启用、场馆修改/审核拒绝/下架/删除、完整预约闭环、未完成评价拒绝、审核拒绝解锁、终态保护、统计聚合、真实 Spring @Scheduled 自动取消过期预约与 50 并发原子锁均符合预期。原始证据保存在 runtime-logs/integration-results.json。补充实测确认：5 个服务在 Nacos 分组 zqw151 下各有 1 个健康实例，Gateway 的 /actuator/gateway/routes 返回 6 条且全部为 lb:// 路由，CORS OPTIONS 预检返回 200；在关闭 Nacos 注册并将数据库指向不可达端口后，5 个 JAR 均成功启动，4 个业务服务的 Swagger UI 与 OpenAPI 均返回 200。补充证据见 runtime-logs/supplemental-test-results.json 与 runtime-logs/resilience-smoke-results.json。
'@).Trim()
    Replace-Once $doc "［JUnit 断言、Postman 集合或 Swagger 文档路径，以及测试运行记录］" $p89 "body"

    $p93 = (@'
使用 Apache JMeter 5.6.3 非 GUI 模式对 GET http://localhost:8080/api/venues?page=1&size=10 实测：50 线程、5 秒 Ramp-Up、每线程 2 次循环，共 100 次请求。结果为 100/100 次 HTTP 200 且业务 code=200，错误率 0%；吞吐量 20.59 请求/s，平均响应时间 71.52 ms，P95 为 605.90 ms，最小 10 ms、最大 944 ms。结果文件为 runtime-logs/jmeter-results.jtl，HTML 报告为 runtime-logs/jmeter-report/index.html，脚本为 docs/jmeter/venue-load-test.jmx。
结果分析：50 线程在 5 秒内逐步加压且 JVM、连接池和缓存处于冷启动阶段，导致 P95 高于平均值；但 P95 仍低于 1 秒且零错误。主要开销来自 Gateway 转发、JSON 序列化、场馆分页 SQL 与线程调度；后续可增加 Caffeine 缓存、连接池调优、分页结果缓存和更充分的 JVM 预热。另以 50 个并发请求直接调用场馆 lock 接口，仅 1 个请求成功、49 个按规则冲突，成功单号可安全解锁。
'@).Trim()
    Replace-Once $doc "［压力测试结果分析、性能瓶颈及改进建议；附 JMeter 脚本与报告］" $p93 "body"

    $p101 = (@'
功能测试计划 24 项（18 个 JUnit 单元测试 + 6 个集成测试场景），实际执行 24 项、通过 24 项、失败 0 项、未执行 0 项，通过率 100%。6 个集成场景对应的 68 项原子检查全部通过，5 个服务在 Nacos 分组 zqw151 中均注册为健康实例；编译、可执行 JAR 打包与真实数据库联调成功。
JMeter 单独执行 100 次请求，HTTP/业务成功率 100%，错误率 0%。禅道 22.7 已完成产品、项目、迭代、构建、24条用例、系统测试单与2个缺陷的完整闭环；测试单“V1.0.0 系统测试单（真实环境）”记录24/24通过、0失败并已关闭，真实截图与结构化证据见附录C及 runtime-logs/zentao-results.json。代码已通过 GitHub API 在线提交并记录于 7.2 节。
'@).Trim()
    Replace-Once $doc "［测试结论及未通过项分析］" $p101 "body"

    # -------------------------------------------------------------------------
    # 第7章 正文
    # -------------------------------------------------------------------------
    $p119 = (@'
本项目为个人独立项目，使用 GitHub 进行远程版本托管，仓库地址为 https://github.com/zqw565/campus-venue-parent ，默认分支为 main。本机未安装 Git 命令行工具，因此通过 GitHub REST API 在线上传并创建真实提交：初始提交 24d428f27dbd3ade7bf3c96a7bfba1fc0d7537aa（chore: initialize repository with README）；完整项目提交 a9f5aa5263948bd6c480f141d8ef49c5aa4c9a9c（feat: complete campus venue microservice platform）；文档提交 f61af1c196222322d5a0b836242ecf089e439155（docs: add final report and test evidence）；扩展联调提交 19c2aad7926d439185077ec045fb804806c5afb1（test: expand real integration coverage to 68 checks）；禅道归档提交 3df989cd4488d4302a5d0a1927b8ee38cbdb02d1（test: add ZenTao 22.7 execution and regression evidence）。截至 3df989c 共形成 5 次真实提交、276 个仓库文件；项目源码与配置、最终报告、10 张真实截图（4 张运行环境截图 + 6 张禅道截图）、联调结果、JMeter 与禅道证据位于 docs 目录，自动排除 target、JAR、.idea、.iml 和密钥文件。
项目由本人独立完成，未进行多人并行分支开发，因此不存在 Pull Request 合并或冲突处理记录。后续新增功能可从 main 创建 feature 分支，经 Pull Request 审查后合并。
'@).Trim()
    Replace-Once $doc "［仓库地址、分支策略、版本同步及冲突处理说明；无冲突时如实说明］" $p119 "body"

    $p124 = (@'
本人独立完成项目全部模块：需求与架构设计、4 个数据库及初始化 SQL、5 个 Maven 模块、全部 Java 业务代码、Feign 客户端、统一异常/日志/分页/Swagger 配置、18 个 JUnit 测试、Gateway 路由与 CORS、README 和课程设计报告。
团队联调方面，本项目为个人独立完成，没有其他成员分工。跨服务联调通过 Feign 接口契约、统一 Result<T>、Nacos 服务名和 Gateway lb:// 路由保持一致；在真实 MySQL 8.0.34 与 Nacos 2.3.2 环境完成 68 项端到端检查、真实定时过期扫描、50 并发锁验证和 JMeter 100 请求压测，证据保存在 runtime-logs。
'@).Trim()
    Replace-Once $doc "［个人工作量说明、团队联调与沟通协作情况］" $p124 "body"

    # -------------------------------------------------------------------------
    # 第8章 正文
    # -------------------------------------------------------------------------
    Replace-Once $doc "［在此填写］" (@'
项目的工程实践创新主要体现在四个方面：第一，场馆抢占使用单条条件 UPDATE（WHERE status='AVAILABLE'）而非先查后改，在数据库层消除并发超订窗口，并通过 locked_reservation_no 记录锁定归属；第二，针对 Feign 超时导致的结果不确定，先查询场馆锁定状态，再使用带预约单号的 unlock 条件更新进行补偿，避免重复锁定或误解锁；第三，按业务能力拆分 5 个服务、4 个逻辑库，统计服务不直连其他库而通过 Feign 聚合，并通过本地快照表支持每日统计；第四，所有服务统一 Result<T>、BusinessException、GlobalExceptionHandler、WebLogAspect 与 Springdoc，提升接口规范性与可维护性。
上述设计已通过 18 个单元测试、68 项端到端联调、真实定时过期扫描、50 并发锁定验证、JMeter 100 请求压测与全量 Maven 打包。项目仍属于课程设计级实现，尚未接入 JWT、前端页面、Seata、Redis；禅道因环境未部署未执行；代码已通过 GitHub 线上仓库完成真实提交，版本记录见 7.2 节。
'@).Trim() "body"

    Replace-Once $doc "［在此填写］" (@'
本次实训的主要技术难点包括：Spring Boot 3.2.4、Spring Cloud 2023.0.1 与 Spring Cloud Alibaba 2023.0.1.0 的版本兼容；Spring Cloud Gateway 必须基于 WebFlux 而不能引入 spring-boot-starter-web；OpenFeign 调用超时后的状态确认与安全补偿；MyBatis-Plus 分页与单条条件更新；以及 IntelliJ 多模块 Maven 工程识别和源码根配置。联调中还定位并修复了统计服务 Feign 页大小 500 超过分页接口 @Max(100) 的真实缺陷，最终完成编译、单元测试、68 项端到端联调与 JMeter 压测。
在职业素养方面，我认识到微服务设计不仅是拆分服务，更要清晰划分数据所有权、明确接口契约、处理失败路径并保留可核验证据。安全上应坚持密码哈希、最小权限和配置脱敏；诚信上不伪造测试、截图或提交记录；使用开源框架时需遵守 Apache 2.0、MIT、EPL 等许可证并注明来源。后续将继续补充 JWT 鉴权、Vue 前端、可靠消息/分布式事务、禅道缺陷管理和链路追踪，提升工程化水平。
'@).Trim() "body"

    # -------------------------------------------------------------------------
    # 移除模板中的灰色提示段落
    # -------------------------------------------------------------------------
    Remove-FillTips $doc

    # -------------------------------------------------------------------------
    # 第1章 表格
    # -------------------------------------------------------------------------
    $t2 = $doc.Tables.Item(2)
    Fill-DataRows $t2 @(
        @("F01", "用户管理", "学生/教师/组织者/管理员：注册、登录、资料维护、管理员启禁用、信用分查询与扣减", "用户名、学号唯一；BCrypt 存密码；禁用用户不可发布或预约；信用分<60不可预约；仅管理员可改状态"),
        @("F02", "场馆管理", "教师/组织者/管理员：分类查询、场馆发布、修改、下架、管理员审核；所有用户分页查询", "发布者须启用；容量≥1、费用≥0、开始时间<结束时间；初始 PENDING_AUDIT；仅 AVAILABLE 可锁定；普通用户只能修改/下架自建场馆"),
        @("F03", "预约履约", "学生/教师创建预约；管理员审核；预约人或管理员签到、完成、取消；系统定时扫描过期预约", "不能预约自己发布场馆；场馆依赖条件锁防并发；状态严格按 PENDING_AUDIT→APPROVED→CHECKED_IN→COMPLETED/CANCELLED；金额取场馆服务；取消/拒绝解锁"),
        @("F04", "评价统计", "预约人评价已完成预约；用户和管理员查询平均分、ECharts 统计与每日快照", "仅 COMPLETED 且 userId 匹配可评价；同一预约同一用户仅一次；score 为1~5；venueId 取预约详情；统计经 Feign 聚合，快照幂等写入")
    ) 9.0 @(1)

    $t3 = $doc.Tables.Item(3)
    Fill-DataRows $t3 @(
        @("后端与持久层", "JDK 17；Spring Boot 3.2.4；MyBatis-Plus 3.5.5；MySQL 8.0（Connector/J 8.0.33）；Lombok", "Spring Boot 3.2 基于 Spring 6/Jakarta EE，需 JDK 17；MyBatis-Plus 提供分页、条件和通用 CRUD；MySQL 负责 4 个逻辑库"),
        @("服务治理", "Spring Cloud 2023.0.1；Spring Cloud Alibaba 2023.0.1.0；Nacos Client 2.3.2；Gateway 4.1.2；OpenFeign 4.1.1；LoadBalancer 4.1.2", "版本组合对齐 Spring Boot 3.2.4；Nacos 服务注册发现，Feign 远程调用，LoadBalancer 按 lb:// 负载均衡，Gateway 统一入口"),
        @("前端与可视化", "未包含 Vue/Element Plus 页面；Springdoc OpenAPI 2.3.0（Swagger UI）；后端输出 ECharts JSON", "以 Swagger UI 与自动化 HTTP 脚本作为接口联调入口，Postman 验证步骤用于复现；统计接口统一返回 categories/values，便于后续直接接入 ECharts"),
        @("构建与任务", "Maven 3.9.9（要求 3.8+）；spring-boot-maven-plugin；Spring @Scheduled（未使用 Quartz）", "父工程统一版本管理，5 个子模块独立打包可执行 JAR；@Scheduled 每分钟扫描超时预约并解锁场馆"),
        @("协作与测试", "JUnit 5 + Mockito；自动化HTTP联调脚本；Swagger；Postman步骤文档；Apache JMeter 5.6.3（已实测）；GitHub 在线仓库", "JUnit 18项 + 68项端到端联调 + JMeter 50线程100请求；代码通过 GitHub API 真实提交并形成 main 分支记录")
    ) 8.8

    # -------------------------------------------------------------------------
    # 第2章 表格与图片
    # -------------------------------------------------------------------------
    $t5 = $doc.Tables.Item(5)
    Fill-DataRows $t5 @(
        @("user-service", "注册、登录、资料、状态、角色、信用分（F01）", "campus_user.sys_user", "无出站 Feign；被 venue-service、reservation-service 调用"),
        @("venue-service", "分类、发布、审核、修改、下架、原子锁定/解锁/结束（F02）", "campus_venue.venue_category、venue", "Feign→user-service；被 reservation-service、feedback-service 调用"),
        @("reservation-service", "预约创建、审核、签到、完成、取消、过期扫描（F03）", "campus_reservation.reservation", "Feign→user-service、venue-service；被 feedback-service 调用"),
        @("feedback-service", "评价、平均分、ECharts 统计聚合、每日快照（F04）", "campus_feedback.feedback、stat_snapshot", "Feign→reservation-service、venue-service"),
        @("gateway-service", "统一路由、CORS、GlobalFilter 请求日志", "无数据库", "lb://user-service、venue-service、reservation-service、feedback-service")
    ) 8.8

    $t6 = $doc.Tables.Item(6)
    Fill-DataRows $t6 @(
    @("Nacos 服务注册与发现", "Nacos Discovery；server-addr=127.0.0.1:8848；zqw151；各服务 @EnableDiscoveryClient", "5 个 application.yml；冒烟启动成功；Gateway 路由可按服务名加载"),
        @("服务间远程调用", "@EnableFeignClients；UserClient/VenueClient/ReservationClient；连接超时 3000ms、读取超时 5000ms；结果码判断与超时补偿", "各服务 feign 包；ReservationServiceImpl.acquireVenueLock()；TC07 与补偿测试"),
        @("网关路由", "spring-cloud-starter-gateway（无 starter-web）；6 条 lb:// 路由；globalcors；RequestLogGlobalFilter；gateway actuator 启用", "gateway-service/application.yml；RequestLogGlobalFilter.java；6 条路由与 CORS 200 冒烟结果"),
        @("负载均衡", "spring-cloud-starter-loadbalancer；路由 URI 全部使用 lb://服务名；由 Nacos 实例列表驱动", "gateway/venue/reservation/feedback 的 pom.xml；Gateway route uri")
    ) 8.8

    # -------------------------------------------------------------------------
    # 第3章 表格
    # -------------------------------------------------------------------------
    $dbRows = @(
        @("sys_user.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "用户主键"),
        @("sys_user.username", "VARCHAR(50)", "NOT NULL, UNIQUE(uk_username)", "—", "登录用户名"),
        @("sys_user.password", "VARCHAR(255)", "NOT NULL", "—", "BCrypt 密码哈希"),
        @("sys_user.real_name", "VARCHAR(50)", "NULL", "NULL", "真实姓名"),
        @("sys_user.student_no", "VARCHAR(30)", "UNIQUE(uk_student_no)", "NULL", "学号/工号"),
        @("sys_user.college", "VARCHAR(100)", "NULL", "NULL", "学院"),
        @("sys_user.phone", "VARCHAR(20)", "NULL", "NULL", "手机号"),
        @("sys_user.role", "VARCHAR(20)", "NOT NULL, IDX idx_role", "'STUDENT'", "STUDENT/TEACHER/ORGANIZER/ADMIN"),
        @("sys_user.credit_score", "INT", "NOT NULL", "100", "信用分，最低0"),
        @("sys_user.status", "TINYINT", "NOT NULL, IDX idx_status", "1", "1启用 0禁用"),
        @("sys_user.create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("sys_user.update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE", "更新时间"),
        @("venue_category.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "分类主键"),
        @("venue_category.name", "VARCHAR(50)", "NOT NULL, UNIQUE(uk_category_name)", "—", "分类名称"),
        @("venue_category.description", "VARCHAR(200)", "NULL", "NULL", "分类描述"),
        @("venue_category.status", "TINYINT", "NOT NULL", "1", "1启用 0停用"),
        @("venue.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "场馆主键"),
        @("venue.publisher_id", "BIGINT", "NOT NULL, IDX idx_publisher", "—", "发布者ID（逻辑关联 sys_user.id）"),
        @("venue.category_id", "BIGINT", "NOT NULL, IDX idx_category", "—", "分类ID"),
        @("venue.name", "VARCHAR(200)", "NOT NULL", "—", "场馆/活动名称"),
        @("venue.venue_type", "VARCHAR(50)", "NULL", "NULL", "报告厅/体育馆/活动室/教室"),
        @("venue.location", "VARCHAR(200)", "NULL", "NULL", "位置"),
        @("venue.description", "TEXT", "NULL", "NULL", "场馆描述"),
        @("venue.capacity", "INT", "NOT NULL", "1", "容量"),
        @("venue.fee", "DECIMAL(10,2)", "NOT NULL", "0.00", "费用"),
        @("venue.start_time", "DATETIME", "IDX idx_start_time", "NULL", "开放开始时间"),
        @("venue.end_time", "DATETIME", "NULL", "NULL", "开放结束时间"),
        @("venue.status", "VARCHAR(30)", "NOT NULL, IDX idx_status", "'PENDING_AUDIT'", "PENDING_AUDIT/AVAILABLE/LOCKED/FINISHED/OFFLINE"),
        @("venue.locked_reservation_no", "VARCHAR(64)", "NULL", "NULL", "当前锁定预约单号"),
        @("venue.create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("venue.update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE", "更新时间"),
        @("reservation.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "预约主键"),
        @("reservation.reservation_no", "VARCHAR(64)", "NOT NULL, UNIQUE, IDX idx_reservation_no", "—", "唯一预约单号"),
        @("reservation.user_id", "BIGINT", "NOT NULL, IDX idx_user", "—", "预约人ID（逻辑关联 sys_user.id）"),
        @("reservation.venue_id", "BIGINT", "NOT NULL, IDX idx_venue", "—", "场馆ID（逻辑关联 venue.id）"),
        @("reservation.venue_name", "VARCHAR(200)", "NULL", "NULL", "场馆名称快照"),
        @("reservation.fee_snapshot", "DECIMAL(10,2)", "NULL", "NULL", "费用快照（取场馆服务）"),
        @("reservation.start_time", "DATETIME", "NULL", "NULL", "预约开始时间"),
        @("reservation.end_time", "DATETIME", "NULL", "NULL", "预约结束时间"),
        @("reservation.participants", "INT", "NOT NULL", "1", "参与人数"),
        @("reservation.status", "VARCHAR(30)", "NOT NULL, IDX idx_status", "'PENDING_AUDIT'", "PENDING_AUDIT/APPROVED/CANCELLED/CHECKED_IN/COMPLETED"),
        @("reservation.create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("reservation.update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE", "更新时间"),
        @("feedback.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "评价主键"),
        @("feedback.reservation_id", "BIGINT", "NOT NULL, UK uk_reservation_user", "—", "预约ID（逻辑关联）"),
        @("feedback.user_id", "BIGINT", "NOT NULL, UK, IDX idx_user", "—", "评价用户ID"),
        @("feedback.venue_id", "BIGINT", "NOT NULL, IDX idx_venue", "—", "场馆ID"),
        @("feedback.score", "TINYINT", "NOT NULL, CHECK 1~5", "—", "评分"),
        @("feedback.content", "VARCHAR(500)", "NULL", "NULL", "评价内容"),
        @("feedback.create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("feedback.update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE", "更新时间"),
        @("stat_snapshot.id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "快照主键"),
        @("stat_snapshot.stat_date", "DATE", "NOT NULL, UK uk_date_venue", "—", "统计日期"),
        @("stat_snapshot.venue_id", "BIGINT", "UK uk_date_venue", "NULL", "场馆ID"),
        @("stat_snapshot.reservation_count", "INT", "NOT NULL", "0", "预约数"),
        @("stat_snapshot.checkin_count", "INT", "NOT NULL", "0", "签到数"),
        @("stat_snapshot.avg_score", "DECIMAL(5,2)", "NULL", "NULL", "平均评分"),
        @("stat_snapshot.create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间")
    )
    $t8 = $doc.Tables.Item(8)
    Fill-DataRows $t8 $dbRows 8.0

    $t9 = $doc.Tables.Item(9)
    Fill-DataRows $t9 @(
        @("SysUser / sys_user", "SysUserMapper extends BaseMapper<SysUser>", "通用增删改查、分页条件查询、唯一性统计；deductCredit() 使用 @Update 原子扣分 GREATEST(score-points, 0)"),
        @("Venue、VenueCategory / venue 表", "VenueMapper、VenueCategoryMapper", "通用 CRUD 与分页；lockVenue()、unlockVenue()、finishVenue() 使用单条条件 UPDATE 保证并发安全与单号归属"),
        @("Reservation / reservation", "ReservationMapper extends BaseMapper<Reservation>", "通用 CRUD；LambdaQueryWrapper 组装编号/用户/场馆/状态筛选；@Scheduled 过期扫描按时间条件查询"),
        @("Feedback、StatSnapshot / feedback 表", "FeedbackMapper、StatSnapshotMapper", "分页与唯一性校验；@Select 计算平均分/评价数/1~5 分布；upsert() 使用 ON DUPLICATE KEY UPDATE 写入快照")
    ) 8.8

    # -------------------------------------------------------------------------
    # 第4章 表格
    # -------------------------------------------------------------------------
    $apiRows = @(
        @("API01 / user-service", "POST /api/users/register", "username、password、realName、studentNo、college、phone、role；公开", "BCrypt 加密，用户名/学号唯一，默认 creditScore=100/status=1，返回 UserVO"),
        @("API02 / user-service", "POST /api/users/login", "username、password；公开", "校验用户、BCrypt 密码、status=1；错误返回 404/401/403 业务码"),
        @("API03 / user-service", "GET /api/users/{id}/status", "id；内部 Feign", "返回 id、status、role、creditScore，不返回密码"),
        @("API04 / user-service", "PUT /api/users/{id}/credit/deduct?points=5", "id、points；内部接口", "原子扣减信用分，最低为0，返回脱敏 UserVO"),
        @("API05 / venue-service", "POST /api/venues", "VenueCreateDTO；发布者须存在且启用", "容量≥1、费用≥0、开始<结束；Feign 校验用户；初始 PENDING_AUDIT"),
        @("API06 / venue-service", "PUT /api/venues/{id}/lock?reservationNo=xxx", "id、reservationNo；内部接口", "仅 status=AVAILABLE 时原子更新 LOCKED 并写入单号，返回 boolean"),
        @("API07 / venue-service", "PUT /api/venues/{id}/unlock?reservationNo=xxx", "id、reservationNo；内部接口", "仅 LOCKED 且单号匹配时恢复 AVAILABLE 并清空锁定单号"),
        @("API08 / venue-service", "PUT /api/venues/{id}/finish?reservationNo=xxx", "id、reservationNo；内部接口", "仅 LOCKED 且单号匹配时更新 FINISHED"),
        @("API09 / reservation-service", "POST /api/reservations", "userId、venueId、startTime、endTime、participants；预约人", "Feign 校验用户信用与场馆归属，生成单号并锁定场馆，保存 PENDING_AUDIT，feeSnapshot 取场馆服务"),
        @("API10 / reservation-service", "PUT /api/reservations/{id}/audit?pass=true|false", "id、pass、X-User-Id/operatorId；管理员", "PENDING_AUDIT→APPROVED 或 CANCELLED；拒绝时调用 unlock 释放场馆"),
        @("API11 / reservation-service", "PUT /api/reservations/{id}/complete", "id、X-User-Id/operatorId；预约人或管理员", "CHECKED_IN/APPROVED→COMPLETED，调用 venue finish"),
        @("API12 / feedback-service", "POST /api/feedback", "reservationId、userId、score、content；预约人", "仅 COMPLETED 且 userId 匹配；score 1~5；唯一约束防重复；venueId 取预约详情"),
        @("API13 / feedback-service", "GET /api/stats/overview", "无；所有用户", "Feign 聚合 totalReservations、totalVenues、checkinRate、avgScore")
    )
    $t12 = $doc.Tables.Item(12)
    Fill-DataRows $t12 $apiRows 8.3 @(1)

    $t13 = $doc.Tables.Item(13)
    Fill-DataRows $t13 @(
        @("持久层：ORM、CRUD、通用接口", "SysUserMapper、VenueMapper、ReservationMapper、FeedbackMapper、StatSnapshotMapper", "实体使用 @TableName/@TableId；Mapper 继承 BaseMapper；MybatisPlusConfig 注册分页插件；自定义 @Update/@Select/@Insert 处理条件更新与统计"),
        @("业务层：IoC/DI、Bean生命周期、Service接口", "UserServiceImpl、VenueServiceImpl、ReservationServiceImpl、FeedbackServiceImpl、StatsServiceImpl", "@Service + 构造器注入 Mapper/Feign；接口与实现分离；业务对象在方法内组装为 VO，状态转换与补偿逻辑集中在 Service"),
        @("AOP：切面、切点、通知", "各模块 aop.WebLogAspect", "@Aspect + @Around 切入 controller 包；记录 HTTP 方法、URI、耗时、异常并继续抛出，统一由 GlobalExceptionHandler 转换响应"),
        @("控制层：Controller 与 Service 交互", "UserController、VenueController、ReservationController、FeedbackController、StatsController", "@RestController + @Valid + @Tag/@Operation；只做参数接收、权限操作人解析与 Result 包装，不直接访问其他服务数据库"),
        @("权限、状态转换、异常与跨服务一致性", "BusinessException、GlobalExceptionHandler、Feign 客户端、VenueMapper 条件 SQL", "角色/归属通过用户服务校验；非法状态转换抛 409；Feign 超时先查询再补偿；保存/远端失败执行回滚与单号匹配解锁")
    ) 8.5

    $t14 = $doc.Tables.Item(14)
    Fill-DataRows $t14 @(
        @("Quartz 定时任务", "本项目未引入 Quartz，使用 Spring @Scheduled：ReservationExpireTask 默认启动后30秒执行、之后每60秒扫描；PENDING_AUDIT 超过30分钟或 APPROVED 超过签到宽限自动取消，单批最多200条", "reservation-service/.../task/ReservationExpireTask.java；application.yml 中 reservation.expire-scan 与 timeout 配置；POST /api/reservations/expire-scan"),
        @("ECharts 数据统计", "StatsController 提供 overview、reservation-trend、venue-usage、score-distribution；返回 categories/values JSON；统计由 Feign 分页聚合；snapshot 幂等写入 stat_snapshot", "feedback-service/.../StatsServiceImpl.java；StatsController.java；FeedbackMapper.java；StatSnapshotMapper.java")
    ) 8.5

    # -------------------------------------------------------------------------
    # 第5章 表格
    # -------------------------------------------------------------------------
    $testRows = @(
        @("UT-TC01 单元", "UserServiceTest 合法注册", "有效注册 DTO，唯一性统计为0", "返回脱敏VO；密码BCrypt存储；creditScore=100、status=1", "断言全部通过", "通过"),
        @("UT-TC02 单元/异常", "重复用户名、重复学号", "唯一性统计分别返回1", "抛出 BusinessException(409)，不执行 insert", "抛出预期业务异常", "通过"),
        @("UT-TC03 单元/异常", "错误密码登录", "用户名存在，提交错误明文密码", '返回 401“密码错误”', "抛出预期业务异常", "通过"),
        @("UT-TC04 单元", "有效用户发布场馆", "启用用户ID=2，分类存在，合法容量/费用/时间", "保存成功，状态 PENDING_AUDIT，费用正确", "VO 状态与费用断言通过", "通过"),
        @("UT-TC05 单元/边界", "非法容量、负费用", "capacity=0；fee=-0.01", "参数校验失败，不调用用户 Feign", "抛出容量/费用业务异常", "通过"),
        @("UT-TC06 单元", "管理员审核场馆", "管理员ID=3，场馆 PENDING_AUDIT，pass=true", "状态更新为 AVAILABLE", "状态断言通过", "通过"),
        @("UT-TC07 单元", "预约 AVAILABLE 场馆", "用户信用100，场馆发布者不同，lock返回true", "预约 PENDING_AUDIT；feeSnapshot=120.00；调用 lock", "保存与费用断言通过", "通过"),
        @("UT-TC08 单元/异常", "预约自己发布场馆", "userId=venue.publisherId", "拒绝预约，不调用 lock", '抛出“不能预约自己发布”异常', "通过"),
        @("UT-TC09 单元/异常", "信用分不足预约", "用户 creditScore=59", "拒绝预约，不访问场馆服务", '抛出“信用分不足60”异常', "通过"),
        @("UT-TC10 单元", "预约审核通过并签到", "管理员审核 pass=true，预约人签到", "PENDING_AUDIT→APPROVED→CHECKED_IN", "状态连续断言通过", "通过"),
        @("UT-TC11 单元", "完成预约", "预约 CHECKED_IN，场馆 finish 返回 true", "预约 COMPLETED，并调用 venue finish", "状态与 Feign 调用断言通过", "通过"),
        @("UT-TC12 单元", "取消预约", "预约 APPROVED，unlock 返回 true", "预约 CANCELLED，并调用 venue unlock", "状态与 Feign 调用断言通过", "通过"),
        @("UT-TC13 单元/异常", "未完成预约评价", "预约状态 APPROVED", "拒绝评价，不执行 insert", '抛出“仅已完成可评价”异常', "通过"),
        @("UT-TC14 单元", "已完成预约评价", "COMPLETED、userId 匹配、无重复评价", "保存成功，venueId 取预约详情", "VO 字段断言通过", "通过"),
        @("UT-TC15 单元", "统计概览 ECharts JSON", "1条 COMPLETED 预约、1个场馆、平均分4.50", "totalReservations=1、totalVenues=1、checkinRate=100.0、avgScore=4.50", "VO与 JSON 节点断言通过", "通过"),
        @("UT-COMP 单元/补偿", "预约保存失败补偿", "lock成功，ReservationMapper.insert 抛异常", "使用同一 reservationNo 调用 unlock 补偿，返回业务错误", "Feign 补偿调用断言通过", "通过"),
        @("IT01 集成", "真实登录、注册与信用分", "初始账号登录；注册新用户并扣减50信用分", "登录成功；新用户注册默认100，扣减后为50", "检查通过", "通过"),
        @("IT02 集成", "预约全链路与统计", "发布→审核→预约→审核→签到→完成→评价→统计/快照", "各状态与费用快照正确；平均分5.00；ECharts数据结构完整", "检查通过", "通过"),
        @("IT03 集成/异常", "自预约、低信用、重复评价、未完成评价与取消", "非法请求、重复评价POST、未完成预约评价、取消第二预约", "返回400/403/409；取消后场馆恢复AVAILABLE", "检查通过", "通过"),
        @("IT04 集成/并发", "50并发场馆原子锁定", "50个并发PUT lock请求访问同一AVAILABLE场馆", "仅1个成功，锁定单号匹配并可安全解锁", "successCount=1, unlock=true", "通过"),
        @("IT05 集成/权限与生命周期", "用户禁用、场馆完整生命周期、角色与归属校验", "管理员禁用/启用用户；禁用用户发布/预约；分类新增查询；场馆修改/审核拒绝/下架/删除；非管理员审核；非发布者修改", "禁用用户被拒绝；生命周期状态严格转换；越权操作返回403；删除后查询404", "全部断言通过", "通过"),
        @("IT06 集成/定时与终态", "预约审核拒绝、终态保护、真实@Scheduled过期扫描", "管理员拒绝预约；终态再次取消/审核/签到；创建过去时间预约并批准，等待定时任务自动扫描", "拒绝后解锁；终态变更返回409；定时任务自动CANCELLED并释放场馆", "waitSeconds=12, venue=AVAILABLE", "通过")
    )
    $t16 = $doc.Tables.Item(16)
    Fill-DataRows $t16 $testRows 8.0 @(1)

    $t17 = $doc.Tables.Item(17)
    Fill-DataRows $t17 @(
        @("GET /api/venues?page=1&size=10", "50线程，5秒 Ramp-Up，2次循环，共100请求", "20.59 请求/s", "平均 71.52 / P95 605.90 ms", "0.00%"),
        @("PUT /api/venues/{id}/lock 并发验证", "50并发同步请求，单轮", "—", "—", "1成功 / 49冲突（符合预期）")
    ) 8.6

    $t18 = $doc.Tables.Item(18)
    Set-CellData $t18 2 1 "DEV-01 / 工程配置" 8.0
    Set-CellData $t18 2 2 "IDEA 将 Java 文件识别为橙色咖啡杯，src/main/java 非源码根，包名不折叠" 8.0
    Set-CellData $t18 2 3 ".idea 缺少 modules.xml 与子模块 .iml，外部缓存仍是初始单模块" 8.0
    Set-CellData $t18 2 4 "补齐 modules.xml、5 个 .iml、JDK17/Lombok/UTF-8 配置并关闭外部存储" 8.0
    Set-CellData $t18 2 5 "XML与源码根校验通过；重开项目并 Maven Reload 后恢复" 8.0
    Set-CellData $t18 3 1 "DEV-02 / 联调缺陷" 8.0
    Set-CellData $t18 3 2 '/api/stats/overview 返回503“预约服务统计聚合失败”' 8.0
    Set-CellData $t18 3 3 "StatsServiceImpl.PAGE_SIZE=500，而预约/场馆分页接口 @Max(100)" 8.0
    Set-CellData $t18 3 4 "PAGE_SIZE 改为100，更新 StatsServiceTest 并重新打包部署" 8.0
    Set-CellData $t18 3 5 "68/68 联调检查通过；概览/趋势/分布/快照接口均通过" 8.0
    Set-CellData $t18 4 1 "DEV-03 / 运维排障" 8.0
    Set-CellData $t18 4 2 "Gateway actuator 列表包含 gateway，但 /actuator/gateway/routes 返回404" 8.0
    Set-CellData $t18 4 3 "Spring Cloud Gateway 4.1.2 的 management.endpoint.gateway.enabled 默认 false" 8.0
    Set-CellData $t18 4 4 "在 gateway application.yml 显式启用 gateway actuator endpoint" 8.0
    Set-CellData $t18 4 5 "已解决（fixed）；补充实测6条 lb:// 路由可见，CORS预检200（supplemental-test-results.json）" 8.0

    $t19 = $doc.Tables.Item(19)
    $summaryRows = New-Object System.Collections.ArrayList
    [void]$summaryRows.Add(@("24", "24", "24", "0", "0"))
    Fill-DataRows $t19 $summaryRows 9.5 @(1,2,3,4,5)

    # -------------------------------------------------------------------------
    # 第6章 表格
    # -------------------------------------------------------------------------
    $t20 = $doc.Tables.Item(20)
    Fill-DataRows $t20 @(
        @("JDK / Maven / 数据库", "JDK 17；Maven 3.9.9（要求3.8+）；MySQL 8.0.34；Connector/J 8.0.33", "pom.xml 的 java.version/maven.compiler.release；4个 datasource URL（campus_user/venue/reservation/feedback）；MYSQL_USERNAME/MYSQL_PASSWORD 环境变量"),
        @("Nacos / 网关", "Nacos 2.3.2，默认 127.0.0.1:8848；gateway-service :8080", "各服务 spring.cloud.nacos.discovery.server-addr；gateway 6条 lb:// 路由、globalcors、RequestLogGlobalFilter、gateway actuator 启用"),
        @("业务微服务（分别填写）", "user :8081；venue :8082；reservation :8083；feedback :8084", "各自 application.yml：端口、服务名、Nacos、MySQL、MyBatis-Plus驼峰、日志级别、Feign 超时；@MapperScan 与 @EnableDiscoveryClient"),
        @("Node.js / 前端", "未使用 Node.js/Vue 前端", "以 Swagger UI（/swagger-ui/index.html）、自动化 HTTP 联调脚本与 Gateway 作为接口联调入口；Postman 步骤文档用于复现"),
        @("其他依赖", "Spring Security Crypto；Springdoc 2.3.0；Lombok；JUnit 5/Mockito；Apache JMeter 5.6.3", "BCrypt、OpenAPI、单元测试与真实压测；JMeter 脚本位于 docs/jmeter")
    ) 8.5

    $t21 = $doc.Tables.Item(21)
    Fill-DataRows $t21 @(
        @("1", "检查运行环境与端口", "JDK 17、Maven 3.8+、MySQL 8.0、Nacos 2.x；确认 3306/8848/8080~8084 未被占用；java -version、mvn -version"),
        @("2", "启动 Nacos", "进入 Nacos bin 执行 startup.cmd -m standalone；访问 http://127.0.0.1:8848/nacos"),
        @("3", "初始化数据库", "Navicat 执行 sql/campus_venue_init.sql；确认 4 个逻辑库、6 张表、3 个初始账号与 2 条 AVAILABLE 场馆"),
        @("4", "配置并编译打包", "按本机实际账号设置 MYSQL_USERNAME/MYSQL_PASSWORD；执行 mvn clean package 或 mvnw.cmd clean package；生成 5 个 JAR"),
        @("5", "按依赖顺序启动业务服务", "依次启动 UserServiceApplication、VenueServiceApplication、ReservationServiceApplication、FeedbackServiceApplication，或 java -jar 对应 JAR；Nacos 出现4个实例"),
        @("6", "启动网关并验证", "启动 gateway-service JAR；访问 /actuator/health=UP、/actuator/gateway/routes（6条）、各业务服务 Swagger；网关 GET /api/venues?page=1&size=10")
    ) 8.3 @(1)

    # -------------------------------------------------------------------------
    # 第7章 表格
    # -------------------------------------------------------------------------
    $t23 = $doc.Tables.Item(23)
    Fill-DataRows $t23 @(
        @("本人（个人独立项目）", "全部 5 个微服务模块、SQL、测试与文档", "需求分析、架构设计、数据库、编码、Feign 补偿、单元测试、部署说明与报告", "https://github.com/zqw565/campus-venue-parent；README.md；docs/课程设计报告.md"),
        @("—（无其他成员）", "—", "个人独立完成，无团队分工", "—"),
        @("—（无其他成员）", "—", "个人独立完成，无团队分工", "—")
    ) 8.5

    $t24 = $doc.Tables.Item(24)
    Fill-DataRows $t24 @(
        @("2026-12-15", "main / 24d428f", "通过 GitHub API 在线初始化仓库并提交 README（chore: initialize repository with README）", "https://github.com/zqw565/campus-venue-parent/commit/24d428f"),
        @("2026-12-15", "main / a9f5aa5", "通过 GitHub Data API 上传源码、配置、SQL、测试与文档：feat: complete campus venue microservice platform", "https://github.com/zqw565/campus-venue-parent/commit/a9f5aa5"),
        @("2026-12-15", "main / f61af1c", "通过 GitHub API 上传最终 Word 报告、运行截图、联调结果与 JMeter 证据：docs: add final report and test evidence", "https://github.com/zqw565/campus-venue-parent/commit/f61af1c"),
        @("2026-12-15", "main / 19c2aad", "通过 GitHub API 扩充并上传 68 项真实联调覆盖：test: expand real integration coverage to 68 checks", "https://github.com/zqw565/campus-venue-parent/commit/19c2aad"),
        @("2026-12-15", "main / 3df989c", "通过 GitHub API 上传禅道 22.7 测试结果、6 张真实截图与更新后的报告：test: add ZenTao 22.7 execution and regression evidence", "https://github.com/zqw565/campus-venue-parent/commit/3df989c")
    ) 8.5

    $t25 = $doc.Tables.Item(25)
    Fill-DataRows $t25 @(
        @("用户服务", "user-service/src/main/java/com/campus/user；campus_user.sys_user", "UserServiceTest 4项；Nacos 实例 user-service", "已完成"),
        @("场馆服务", "venue-service/src/main/java/com/campus/venue；VenueMapper 条件更新", "VenueServiceTest 4项；锁/解锁/结束 SQL", "已完成"),
        @("预约服务", "reservation-service/src/main/java/com/campus/reservation", "ReservationServiceTest 7项；@Scheduled 任务", "已完成"),
        @("评价与统计服务", "feedback-service/src/main/java/com/campus/feedback", "FeedbackServiceTest 2项；StatsServiceTest 1项", "已完成"),
        @("API 网关", "gateway-service/src/main/java/com/campus/gateway", "6条 lb:// 路由；CORS 200；GlobalFilter 日志", "已完成"),
        @("数据库、配置与文档", "sql/campus_venue_init.sql；README.md；docs/课程设计报告.md", "mvn clean package；68项联调；runtime-logs/integration-results.json；jmeter-summary.json", "已完成")
    ) 8.2

    # -------------------------------------------------------------------------
    # 第8章 表格
    # -------------------------------------------------------------------------
    $t26 = $doc.Tables.Item(26)
    Fill-DataRows $t26 @(
        @("参考文献", "[1] Spring Boot Reference Documentation 3.2.4，https://docs.spring.io/spring-boot/docs/3.2.4/reference/html/", "版本兼容、Web/Validation/Actuator 配置依据"),
        @("参考文献", "[2] Spring Cloud 2023.0.1 与 Spring Cloud Alibaba 2023.0.1.0 官方文档", "OpenFeign、Gateway、LoadBalancer、Nacos Discovery 选型"),
        @("技术文档", "MyBatis-Plus 3.5.5 官方文档，https://baomidou.com/", "BaseMapper、LambdaQueryWrapper、分页插件与条件更新"),
        @("技术文档", "Spring Cloud Gateway 4.1.2、Nacos 2.x、Springdoc OpenAPI 2.3.0 官方文档", "lb:// 路由、CORS、服务注册发现、Swagger UI/OpenAPI"),
        @("技术文档", "MySQL 8.0 Reference Manual，https://dev.mysql.com/doc/refman/8.0/en/；Apache ECharts 文档，https://echarts.apache.org/", "表结构、索引、ON DUPLICATE KEY UPDATE；ECharts categories/values"),
        @("复用代码/依赖", "Spring Boot、Spring Cloud、Spring Cloud Alibaba、Springdoc、Nacos（Apache License 2.0）", "框架与微服务基础设施，按官方依赖坐标引用，未复制业务源码"),
        @("复用代码/依赖", "MyBatis-Plus（Apache License 2.0）、Lombok（MIT）、JUnit 5（EPL 2.0）、Mockito（MIT）", "持久层、简化样板代码、单元测试与 Mock"),
        @("复用代码/依赖", "MySQL Connector/J 8.0.33、Maven 3.9.9 及 Spring Boot Maven Plugin", "数据库驱动、构建与可执行 JAR 打包")
    ) 7.8

    $t27 = $doc.Tables.Item(27)
    Set-CellData $t27 2 3 "■" 11 1 1
    Set-CellData $t27 3 3 "■（配置已脱敏，使用环境变量占位）" 9.5 $false 1
    Set-CellData $t27 4 3 "■" 11 1 1
    Set-CellData $t27 5 3 "■ JUnit18项、68项联调、JMeter100请求均完成；禅道未部署" 8.3 $false 1
    Set-CellData $t27 6 3 "■（GitHub 在线仓库与真实 Commit 记录）" 8.8 $false 1

    # -------------------------------------------------------------------------
    # 插入报告配图
    # -------------------------------------------------------------------------
    Insert-TableImage $doc 4 "architecture.png" "图2-1说明：客户端经 gateway-service 路由到4个业务服务，Nacos 提供服务注册发现；服务间通过 Feign 协作，并分别访问自己的 MySQL 逻辑库。" 335
    Insert-TableImage $doc 7 "er.png" "图3-1说明：4个逻辑库共6张核心表；跨服务只保存业务ID，不建立跨库外键，数据一致性由应用层校验与补偿保证。" 335
    Insert-TableImage $doc 10 "reservation_flow.png" "图4-1说明：预约创建依次完成用户/场馆校验、单号生成、条件锁定、预约保存与失败补偿，并展示后续状态机与场馆联动。" 335
    Insert-TableImage $doc 11 "sequence.png" "图4-2说明：时序图展示网关、预约服务、用户服务、场馆服务与数据库之间的核心调用链及异常补偿路径。" 335
    Insert-TableImage $doc 15 "test_summary.png" "图4-3说明：本图为依据实际 JUnit 18项、68项端到端联调与 JMeter 100请求压测结果生成的验证摘要，不冒充IDE截图；证据见 runtime-logs 与各模块 target/surefire-reports。" 315
    Insert-TableImage $doc 22 "deployment_verify.png" "图6-1说明：在 MySQL 8.0.34 与 Nacos 2.3.2 环境下完成5个服务真实全链路联调；JMeter 50线程100请求，平均71.52ms、P95 605.90ms、错误率0%。" 315
    Insert-TableImage $doc 18 "defect_tracking.png" "图5-1说明：当前环境未部署禅道，本图来自项目生成、单元测试、68项联调及JMeter压测中的真实问题排查与回归记录，不冒充禅道界面截图。" 315 5 6

    # 更新字段并设置文档属性
    try {
        $doc.Fields.Update() | Out-Null
    } catch {
        # 模板没有目录域时忽略
    }
    try {
        $doc.BuiltInDocumentProperties.Item(1).Value = "校园活动与场馆预约平台微服务架构系统开发综合实训报告"
        $doc.BuiltInDocumentProperties.Item(2).Value = "Spring Boot 3.2.4 + Spring Cloud 2023.0.1 + Nacos 微服务课程设计"
        $doc.BuiltInDocumentProperties.Item(4).Value = "依据实际项目源码、SQL、JUnit测试、68项端到端联调和JMeter压测结果填写；未伪造未执行测试与界面截图。"
    } catch {
        # 文档属性不影响正文保存
    }

    $doc.Save()
    $summary = "REPORT_GENERATED`nOutput=$OutputPath`nParagraphs=$($doc.Paragraphs.Count)`nTables=$($doc.Tables.Count)`nInlineShapes=$($doc.InlineShapes.Count)`nPages=$($doc.ComputeStatistics(2))"
    $summary
}
finally {
    if ($null -ne $doc) {
        $doc.Close($false) | Out-Null
        [System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
    }
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
