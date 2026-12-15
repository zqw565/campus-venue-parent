param(
    [string]$ProjectRoot = "D:\SpringBoot\实训\campus-venue-parent",
    [string]$RuntimeDir = "D:\SpringBoot\实训\runtime-logs",
    [string]$JavaExe = "D:\jdk-17.0.12_windows-x64_bin\jdk-17.0.12\bin\java.exe",
    [string]$GatewayUrl = "http://127.0.0.1:8080",
    [string]$NacosUrl = "http://127.0.0.1:8848"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Net.Http
[System.Net.ServicePointManager]::DefaultConnectionLimit = 100

if (-not (Test-Path -LiteralPath $RuntimeDir)) {
    New-Item -ItemType Directory -Path $RuntimeDir -Force | Out-Null
}
$runId = Get-Date -Format "yyyyMMddHHmmss"
$checks = New-Object System.Collections.ArrayList
$processes = New-Object System.Collections.ArrayList

function Add-Check([string]$name, [bool]$passed, [string]$detail) {
    [void]$checks.Add([ordered]@{
        name = $name
        passed = $passed
        detail = $detail
    })
    if (-not $passed) {
        throw "集成测试失败：$name - $detail"
    }
}

function Wait-Http([string]$url, $process, [int]$timeoutSeconds = 75) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if ($process.HasExited) {
            throw "服务进程提前退出：$url，ExitCode=$($process.ExitCode)"
        }
        try {
            $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 3
            if ($r.StatusCode -eq 200) { return }
        } catch {
        }
        Start-Sleep -Milliseconds 800
    }
    throw "等待服务超时：$url"
}

function Start-CampusService([string]$name, [int]$port, [string]$jarName) {
    $jar = Join-Path $ProjectRoot $jarName
    if (-not (Test-Path -LiteralPath $jar)) { throw "JAR 不存在：$jar" }
    $outLog = Join-Path $RuntimeDir "$name.out.log"
    $errLog = Join-Path $RuntimeDir "$name.err.log"
    $proc = Start-Process -FilePath $JavaExe -ArgumentList @("-jar", $jar) -WorkingDirectory $ProjectRoot `
        -RedirectStandardOutput $outLog -RedirectStandardError $errLog -WindowStyle Hidden -PassThru
    [void]$processes.Add($proc)
    Wait-Http "http://127.0.0.1:$port/actuator/health" $proc 75
    Add-Check "启动 $name :$port" $true "PID=$($proc.Id)，/actuator/health=UP"
}

$httpClient = New-Object System.Net.Http.HttpClient
$httpClient.Timeout = [TimeSpan]::FromSeconds(25)

function Invoke-Api {
    param(
        [string]$Method,
        [string]$Path,
        $Body = $null,
        [hashtable]$Headers = @{}
    )
    $methodObj = New-Object System.Net.Http.HttpMethod -ArgumentList ($Method.ToUpperInvariant())
    $request = New-Object System.Net.Http.HttpRequestMessage($methodObj, ($GatewayUrl + $Path))
    $request.Headers.Accept.ParseAdd("application/json")
    foreach ($key in $Headers.Keys) {
        [void]$request.Headers.TryAddWithoutValidation($key, [string]$Headers[$key])
    }
    if ($null -ne $Body) {
        $json = $Body | ConvertTo-Json -Depth 15 -Compress
        $content = New-Object System.Net.Http.StringContent -ArgumentList $json, ([System.Text.Encoding]::UTF8), "application/json"
        $request.Content = $content
    }
    $response = $httpClient.SendAsync($request).GetAwaiter().GetResult()
    $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    $status = [int]$response.StatusCode
    $jsonObj = $null
    try { $jsonObj = $text | ConvertFrom-Json } catch { }
    $response.Dispose()
    $request.Dispose()
    return [pscustomobject]@{
        HttpStatus = $status
        Code = if ($null -ne $jsonObj) { [int]$jsonObj.code } else { -1 }
        Message = if ($null -ne $jsonObj) { [string]$jsonObj.message } else { $text }
        Data = if ($null -ne $jsonObj) { $jsonObj.data } else { $null }
        Raw = $text
    }
}

function Invoke-NacosInstances([string]$serviceName) {
    $uri = "$NacosUrl/nacos/v1/ns/instance/list?serviceName=$serviceName&groupName=zqw151&namespaceId=public&healthyOnly=true"
    $resp = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 5
    return @($resp.hosts)
}

function Wait-NacosInstances([string]$serviceName, [int]$timeoutSeconds = 20) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    do {
        try {
            $instances = @(Invoke-NacosInstances $serviceName)
            if ($instances.Count -gt 0) { return $instances }
        } catch {
        }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)
    return @()
}

try {
    if (-not $env:MYSQL_USERNAME) { $env:MYSQL_USERNAME = "root" }
    if (-not $env:MYSQL_PASSWORD) { throw "缺少环境变量 MYSQL_PASSWORD" }
    if (-not (Test-Path -LiteralPath $JavaExe)) { throw "JDK 17 不存在：$JavaExe" }
    foreach ($port in 8080,8081,8082,8083,8084) {
        if (Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue) {
            throw "端口 $port 已被占用，请先停止旧服务实例"
        }
    }

    Start-CampusService "user-service" 8081 "user-service\target\user-service-1.0.0.jar"
    Start-CampusService "venue-service" 8082 "venue-service\target\venue-service-1.0.0.jar"
    Start-CampusService "reservation-service" 8083 "reservation-service\target\reservation-service-1.0.0.jar"
    Start-CampusService "feedback-service" 8084 "feedback-service\target\feedback-service-1.0.0.jar"
    Start-CampusService "gateway-service" 8080 "gateway-service\target\gateway-service-1.0.0.jar"

    foreach ($svc in @("user-service", "venue-service", "reservation-service", "feedback-service", "gateway-service")) {
        $instances = @(Wait-NacosInstances $svc 20)
        Add-Check "Nacos 注册 $svc" ($instances.Count -gt 0) "健康实例数=$($instances.Count)"
    }

    $loginStudent = Invoke-Api "Post" "/api/users/login" @{ username = "student1"; password = "123456" }
    Add-Check "student1 登录" ($loginStudent.Code -eq 200 -and $loginStudent.Data.role -eq "STUDENT") "code=$($loginStudent.Code), user=$($loginStudent.Data.username)"
    $loginTeacher = Invoke-Api "Post" "/api/users/login" @{ username = "teacher1"; password = "123456" }
    Add-Check "teacher1 登录" ($loginTeacher.Code -eq 200 -and $loginTeacher.Data.role -eq "TEACHER") "code=$($loginTeacher.Code), user=$($loginTeacher.Data.username)"
    $loginAdmin = Invoke-Api "Post" "/api/users/login" @{ username = "admin"; password = "123456" }
    Add-Check "admin 登录" ($loginAdmin.Code -eq 200 -and $loginAdmin.Data.role -eq "ADMIN") "code=$($loginAdmin.Code), user=$($loginAdmin.Data.username)"

    $newStudentName = "it_$runId"
    $newStudentNo = "IT$runId"
    $register = Invoke-Api "Post" "/api/users/register" @{
        username = $newStudentName
        password = "123456"
        realName = "集成测试学生"
        studentNo = $newStudentNo
        college = "计算机学院"
        phone = "13900139000"
        role = "STUDENT"
    }
    Add-Check "用户注册" ($register.Code -eq 200 -and $register.Data.creditScore -eq 100) "userId=$($register.Data.id), creditScore=$($register.Data.creditScore)"
    $newStudentId = [long]$register.Data.id

    $deduct = Invoke-Api "Put" "/api/users/$newStudentId/credit/deduct?points=50"
    Add-Check "信用分原子扣减" ($deduct.Code -eq 200 -and $deduct.Data.creditScore -eq 50) "creditScore=$($deduct.Data.creditScore)"

    $start = (Get-Date).AddDays(5).Date.AddHours(9)
    $startText = $start.ToString("yyyy-MM-ddTHH:mm:ss")
    $endText = $start.AddHours(2).ToString("yyyy-MM-ddTHH:mm:ss")
    $venueName = "集成测试报告厅-$runId"
    $publishVenue = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2
        categoryId = 1
        name = $venueName
        venueType = "报告厅"
        location = "东区实训楼A101"
        description = "用于端到端集成测试"
        capacity = 120
        fee = 188.50
        startTime = $startText
        endTime = $endText
    }
    Add-Check "教师发布场馆" ($publishVenue.Code -eq 200 -and $publishVenue.Data.status -eq "PENDING_AUDIT") "venueId=$($publishVenue.Data.id), status=$($publishVenue.Data.status)"
    $venueId = [long]$publishVenue.Data.id

    $auditVenue = Invoke-Api "Put" "/api/venues/$venueId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    Add-Check "管理员审核场馆" ($auditVenue.Code -eq 200 -and $auditVenue.Data.status -eq "AVAILABLE") "status=$($auditVenue.Data.status)"

    $createReservation = Invoke-Api "Post" "/api/reservations" @{
        userId = 1
        venueId = $venueId
        startTime = $startText
        endTime = $endText
        participants = 20
    }
    Add-Check "创建预约并锁定场馆" ($createReservation.Code -eq 200 -and $createReservation.Data.status -eq "PENDING_AUDIT" -and [decimal]$createReservation.Data.feeSnapshot -eq 188.50) "reservationId=$($createReservation.Data.id), fee=$($createReservation.Data.feeSnapshot)"
    $reservationId = [long]$createReservation.Data.id
    $reservationNo = [string]$createReservation.Data.reservationNo

    $lockedVenue = Invoke-Api "Get" "/api/venues/$venueId"
    Add-Check "场馆状态为 LOCKED 且单号匹配" ($lockedVenue.Code -eq 200 -and $lockedVenue.Data.status -eq "LOCKED" -and $lockedVenue.Data.lockedReservationNo -eq $reservationNo) "status=$($lockedVenue.Data.status), lockedNo=$($lockedVenue.Data.lockedReservationNo)"

    $duplicateLock = Invoke-Api "Post" "/api/reservations" @{
        userId = 1
        venueId = $venueId
        startTime = $startText
        endTime = $endText
        participants = 1
    }
    Add-Check "同场馆不能重复预约" ($duplicateLock.Code -eq 409) "code=$($duplicateLock.Code), message=$($duplicateLock.Message)"

    $selfVenueResp = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2
        categoryId = 3
        name = "教师自建活动室-$runId"
        venueType = "活动室"
        location = "西区活动中心202"
        description = "用于自预约和低信用分验证"
        capacity = 40
        fee = 88.00
        startTime = $startText
        endTime = $endText
    }
    $selfVenueId = [long]$selfVenueResp.Data.id
    $selfAudit = Invoke-Api "Put" "/api/venues/$selfVenueId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    Add-Check "第二场馆审核通过" ($selfAudit.Code -eq 200 -and $selfAudit.Data.status -eq "AVAILABLE") "venueId=$selfVenueId"

    $selfReserve = Invoke-Api "Post" "/api/reservations" @{
        userId = 2
        venueId = $selfVenueId
        startTime = $startText
        endTime = $endText
        participants = 5
    }
    Add-Check "禁止预约自己发布场馆" ($selfReserve.Code -eq 400 -and $selfReserve.Message -like "*自己发布*") "code=$($selfReserve.Code), message=$($selfReserve.Message)"

    $lowCredit = Invoke-Api "Post" "/api/reservations" @{
        userId = $newStudentId
        venueId = $selfVenueId
        startTime = $startText
        endTime = $endText
        participants = 5
    }
    Add-Check "信用分低于60禁止预约" ($lowCredit.Code -eq 403 -and $lowCredit.Message -like "*信用分不足60*") "code=$($lowCredit.Code), message=$($lowCredit.Message)"

    $auditReservation = Invoke-Api "Put" "/api/reservations/$reservationId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    Add-Check "管理员审核预约通过" ($auditReservation.Code -eq 200 -and $auditReservation.Data.status -eq "APPROVED") "status=$($auditReservation.Data.status)"

    $checkin = Invoke-Api "Put" "/api/reservations/$reservationId/checkin" $null @{ "X-User-Id" = "1" }
    Add-Check "预约签到" ($checkin.Code -eq 200 -and $checkin.Data.status -eq "CHECKED_IN") "status=$($checkin.Data.status)"

    $complete = Invoke-Api "Put" "/api/reservations/$reservationId/complete" $null @{ "X-User-Id" = "1" }
    Add-Check "完成预约并结束场馆" ($complete.Code -eq 200 -and $complete.Data.status -eq "COMPLETED") "status=$($complete.Data.status)"
    $finishedVenue = Invoke-Api "Get" "/api/venues/$venueId"
    Add-Check "场馆状态变为 FINISHED" ($finishedVenue.Code -eq 200 -and $finishedVenue.Data.status -eq "FINISHED") "status=$($finishedVenue.Data.status)"

    $feedback = Invoke-Api "Post" "/api/feedback" @{
        reservationId = $reservationId
        userId = 1
        score = 5
        content = "端到端集成测试评价：场馆设施完善，流程顺畅。"
    }
    Add-Check "提交评价" ($feedback.Code -eq 200 -and $feedback.Data.venueId -eq $venueId -and $feedback.Data.score -eq 5) "feedbackId=$($feedback.Data.id)"

    $duplicateFeedback = Invoke-Api "Post" "/api/feedback" @{
        reservationId = $reservationId
        userId = 1
        score = 4
        content = "不应成功的重复评价"
    }
    Add-Check "重复评价被拒绝" ($duplicateFeedback.Code -eq 409) "code=$($duplicateFeedback.Code), message=$($duplicateFeedback.Message)"

    $average = Invoke-Api "Get" "/api/feedback/venue/$venueId/average"
    Add-Check "场馆平均分统计" ($average.Code -eq 200 -and [decimal]$average.Data.averageScore -eq 5.00 -and $average.Data.feedbackCount -ge 1) "averageScore=$($average.Data.averageScore), count=$($average.Data.feedbackCount)"

    $overview = Invoke-Api "Get" "/api/stats/overview"
    Add-Check "统计概览" ($overview.Code -eq 200 -and $null -ne $overview.Data.totalReservations -and $overview.Data.totalVenues -ge 4) "totalReservations=$($overview.Data.totalReservations), totalVenues=$($overview.Data.totalVenues), avgScore=$($overview.Data.avgScore)"
    $trend = Invoke-Api "Get" "/api/stats/reservation-trend?days=7"
    Add-Check "预约趋势 ECharts JSON" ($trend.Code -eq 200 -and $trend.Data.categories.Count -eq 7 -and $trend.Data.values.Count -eq 7) "categories=$($trend.Data.categories.Count), values=$($trend.Data.values.Count)"
    $usage = Invoke-Api "Get" "/api/stats/venue-usage"
    Add-Check "场馆使用量 ECharts JSON" ($usage.Code -eq 200 -and $usage.Data.categories.Count -eq $usage.Data.values.Count) "venues=$($usage.Data.categories.Count)"
    $scores = Invoke-Api "Get" "/api/stats/score-distribution"
    Add-Check "评分分布 1~5" ($scores.Code -eq 200 -and $scores.Data.categories.Count -eq 5) "categories=$($scores.Data.categories -join ',')"
    $snapshot = Invoke-Api "Post" "/api/stats/snapshot" $null
    Add-Check "统计快照写入" ($snapshot.Code -eq 200 -and $snapshot.Data.venueCount -ge 4) "venueCount=$($snapshot.Data.venueCount)"

    $cancelReservation = Invoke-Api "Post" "/api/reservations" @{
        userId = 1
        venueId = $selfVenueId
        startTime = $startText
        endTime = $endText
        participants = 5
    }
    Add-Check "创建第二个预约" ($cancelReservation.Code -eq 200 -and $cancelReservation.Data.status -eq "PENDING_AUDIT") "reservationId=$($cancelReservation.Data.id)"
    $cancelId = [long]$cancelReservation.Data.id
    $cancel = Invoke-Api "Put" "/api/reservations/$cancelId/cancel" $null @{ "X-User-Id" = "1" }
    Add-Check "取消预约" ($cancel.Code -eq 200 -and $cancel.Data.status -eq "CANCELLED") "status=$($cancel.Data.status)"
    $restoredVenue = Invoke-Api "Get" "/api/venues/$selfVenueId"
    Add-Check "取消后场馆恢复 AVAILABLE" ($restoredVenue.Code -eq 200 -and $restoredVenue.Data.status -eq "AVAILABLE" -and $null -eq $restoredVenue.Data.lockedReservationNo) "status=$($restoredVenue.Data.status)"

    # ------------------------------------------------------------------
    # 扩展真实联调：分类、用户禁用、场馆生命周期、权限与状态转换
    # ------------------------------------------------------------------
    $categoryName = "集成测试分类-$runId"
    $categoryCreate = Invoke-Api "Post" "/api/categories" @{
        name = $categoryName
        description = "用于分类新增与查询联调"
    }
    Add-Check "新增场馆分类" ($categoryCreate.Code -eq 200 -and $categoryCreate.Data.status -eq 1) "categoryId=$($categoryCreate.Data.id)"
    $categoryList = Invoke-Api "Get" "/api/categories"
    $categoryExists = @($categoryList.Data | Where-Object { $_.id -eq $categoryCreate.Data.id }).Count -eq 1
    Add-Check "查询分类包含新增分类" ($categoryList.Code -eq 200 -and $categoryExists) "categories=$(@($categoryList.Data).Count)"

    $disabledUsername = "dis_$runId"
    $disabledRegister = Invoke-Api "Post" "/api/users/register" @{
        username = $disabledUsername
        password = "123456"
        realName = "禁用测试用户"
        studentNo = "DIS$runId"
        college = "计算机学院"
        phone = "13900139001"
        role = "STUDENT"
    }
    Add-Check "注册禁用测试用户" ($disabledRegister.Code -eq 200 -and $disabledRegister.Data.status -eq 1) "userId=$($disabledRegister.Data.id)"
    $disabledUserId = [long]$disabledRegister.Data.id
    $disableUser = Invoke-Api "Put" "/api/users/$disabledUserId/status?status=0" $null @{ "X-User-Id" = "3" }
    Add-Check "管理员禁用用户" ($disableUser.Code -eq 200 -and $disableUser.Data.status -eq 0) "status=$($disableUser.Data.status)"
    $disabledLogin = Invoke-Api "Post" "/api/users/login" @{ username = $disabledUsername; password = "123456" }
    Add-Check "禁用用户登录被拒绝" ($disabledLogin.Code -eq 403 -and $disabledLogin.Message -like "*禁用*") "code=$($disabledLogin.Code), message=$($disabledLogin.Message)"
    $disabledPublish = Invoke-Api "Post" "/api/venues" @{
        publisherId = $disabledUserId
        categoryId = 1
        name = "禁用用户不应发布的场馆-$runId"
        venueType = "报告厅"
        location = "测试位置"
        description = "应被拒绝"
        capacity = 20
        fee = 0
        startTime = $startText
        endTime = $endText
    }
    Add-Check "禁用用户不能发布场馆" ($disabledPublish.Code -eq 403 -and $disabledPublish.Message -like "*禁用*") "code=$($disabledPublish.Code), message=$($disabledPublish.Message)"
    $disabledReserve = Invoke-Api "Post" "/api/reservations" @{
        userId = $disabledUserId
        venueId = $selfVenueId
        startTime = $startText
        endTime = $endText
        participants = 2
    }
    Add-Check "禁用用户不能创建预约" ($disabledReserve.Code -eq 403 -and $disabledReserve.Message -like "*禁用*") "code=$($disabledReserve.Code), message=$($disabledReserve.Message)"
    $enableUser = Invoke-Api "Put" "/api/users/$disabledUserId/status?status=1" $null @{ "X-User-Id" = "3" }
    $enabledLogin = Invoke-Api "Post" "/api/users/login" @{ username = $disabledUsername; password = "123456" }
    Add-Check "管理员重新启用用户后可登录" ($enableUser.Code -eq 200 -and $enableUser.Data.status -eq 1 -and $enabledLogin.Code -eq 200) "status=$($enableUser.Data.status)"

    $lifecycleName = "场馆生命周期测试-$runId"
    $lifecyclePublish = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2
        categoryId = 3
        name = $lifecycleName
        venueType = "活动室"
        location = "东区测试楼101"
        description = "用于修改、审核拒绝、下架与删除联调"
        capacity = 50
        fee = 66.00
        startTime = $startText
        endTime = $endText
    }
    Add-Check "发布生命周期测试场馆" ($lifecyclePublish.Code -eq 200 -and $lifecyclePublish.Data.status -eq "PENDING_AUDIT") "venueId=$($lifecyclePublish.Data.id)"
    $lifecycleVenueId = [long]$lifecyclePublish.Data.id
    $lifecycleUpdateBody = @{
        categoryId = 3
        name = "$lifecycleName-已修改"
        venueType = "活动室"
        location = "东区测试楼202"
        description = "发布者修改后的描述"
        capacity = 60
        fee = 77.50
        startTime = $startText
        endTime = $endText
    }
    $ownerUpdate = Invoke-Api "Put" "/api/venues/$lifecycleVenueId" $lifecycleUpdateBody @{ "X-User-Id" = "2" }
    Add-Check "发布者修改待审核场馆" ($ownerUpdate.Code -eq 200 -and $ownerUpdate.Data.name -like "*-已修改" -and [decimal]$ownerUpdate.Data.fee -eq 77.50 -and $ownerUpdate.Data.status -eq "PENDING_AUDIT") "name=$($ownerUpdate.Data.name), fee=$($ownerUpdate.Data.fee)"
    $nonOwnerUpdate = Invoke-Api "Put" "/api/venues/$lifecycleVenueId" $lifecycleUpdateBody @{ "X-User-Id" = "1" }
    Add-Check "非发布者修改场馆被拒绝" ($nonOwnerUpdate.Code -eq 403) "code=$($nonOwnerUpdate.Code), message=$($nonOwnerUpdate.Message)"
    $nonAdminAudit = Invoke-Api "Put" "/api/venues/$lifecycleVenueId/audit?pass=true" $null @{ "X-User-Id" = "2" }
    Add-Check "非管理员审核场馆被拒绝" ($nonAdminAudit.Code -eq 403) "code=$($nonAdminAudit.Code), message=$($nonAdminAudit.Message)"
    $lifecycleAuditPass = Invoke-Api "Put" "/api/venues/$lifecycleVenueId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    Add-Check "生命周期场馆审核通过" ($lifecycleAuditPass.Code -eq 200 -and $lifecycleAuditPass.Data.status -eq "AVAILABLE") "status=$($lifecycleAuditPass.Data.status)"
    $lifecycleOffline = Invoke-Api "Put" "/api/venues/$lifecycleVenueId/offline" $null @{ "X-User-Id" = "2" }
    Add-Check "发布者下架 AVAILABLE 场馆" ($lifecycleOffline.Code -eq 200 -and $lifecycleOffline.Data.status -eq "OFFLINE") "status=$($lifecycleOffline.Data.status)"
    $offlineAgain = Invoke-Api "Put" "/api/venues/$lifecycleVenueId/offline" $null @{ "X-User-Id" = "2" }
    Add-Check "已下架场馆不能重复下架" ($offlineAgain.Code -eq 409) "code=$($offlineAgain.Code), message=$($offlineAgain.Message)"
    $offlineUpdate = Invoke-Api "Put" "/api/venues/$lifecycleVenueId" $lifecycleUpdateBody @{ "X-User-Id" = "2" }
    Add-Check "发布者可修改已下架场馆并重新进入待审核" ($offlineUpdate.Code -eq 200 -and $offlineUpdate.Data.status -eq "PENDING_AUDIT") "status=$($offlineUpdate.Data.status)"
    $lifecycleAuditReject = Invoke-Api "Put" "/api/venues/$lifecycleVenueId/audit?pass=false" $null @{ "X-User-Id" = "3" }
    Add-Check "管理员审核拒绝场馆" ($lifecycleAuditReject.Code -eq 200 -and $lifecycleAuditReject.Data.status -eq "OFFLINE") "status=$($lifecycleAuditReject.Data.status)"
    $deleteVenue = Invoke-Api "Delete" "/api/venues/$lifecycleVenueId" $null @{ "X-User-Id" = "2" }
    Add-Check "发布者删除已下架场馆" ($deleteVenue.Code -eq 200) "code=$($deleteVenue.Code)"
    $deletedVenue = Invoke-Api "Get" "/api/venues/$lifecycleVenueId"
    Add-Check "删除后场馆详情返回不存在" ($deletedVenue.Code -eq 404) "code=$($deletedVenue.Code), message=$($deletedVenue.Message)"

    $pendingRejectReservation = Invoke-Api "Post" "/api/reservations" @{
        userId = 1
        venueId = $selfVenueId
        startTime = $startText
        endTime = $endText
        participants = 5
    }
    Add-Check "创建待审核测试预约" ($pendingRejectReservation.Code -eq 200 -and $pendingRejectReservation.Data.status -eq "PENDING_AUDIT") "reservationId=$($pendingRejectReservation.Data.id)"
    $pendingRejectId = [long]$pendingRejectReservation.Data.id
    $incompleteFeedback = Invoke-Api "Post" "/api/feedback" @{
        reservationId = $pendingRejectId
        userId = 1
        score = 5
        content = "未完成预约不应允许评价"
    }
    Add-Check "未完成预约评价被拒绝（真实联调）" ($incompleteFeedback.Code -eq 409 -and $incompleteFeedback.Message -like "*已完成*") "code=$($incompleteFeedback.Code), message=$($incompleteFeedback.Message)"
    $nonOwnerCancel = Invoke-Api "Put" "/api/reservations/$pendingRejectId/cancel" $null @{ "X-User-Id" = "2" }
    Add-Check "非预约人取消预约被拒绝" ($nonOwnerCancel.Code -eq 403) "code=$($nonOwnerCancel.Code), message=$($nonOwnerCancel.Message)"
    $nonAdminReservationAudit = Invoke-Api "Put" "/api/reservations/$pendingRejectId/audit?pass=true" $null @{ "X-User-Id" = "1" }
    Add-Check "非管理员审核预约被拒绝" ($nonAdminReservationAudit.Code -eq 403) "code=$($nonAdminReservationAudit.Code), message=$($nonAdminReservationAudit.Message)"
    $reservationReject = Invoke-Api "Put" "/api/reservations/$pendingRejectId/audit?pass=false" $null @{ "X-User-Id" = "3" }
    Add-Check "管理员审核拒绝预约" ($reservationReject.Code -eq 200 -and $reservationReject.Data.status -eq "CANCELLED") "status=$($reservationReject.Data.status)"
    $afterReservationRejectVenue = Invoke-Api "Get" "/api/venues/$selfVenueId"
    Add-Check "审核拒绝后场馆解锁恢复 AVAILABLE" ($afterReservationRejectVenue.Code -eq 200 -and $afterReservationRejectVenue.Data.status -eq "AVAILABLE" -and $null -eq $afterReservationRejectVenue.Data.lockedReservationNo) "status=$($afterReservationRejectVenue.Data.status)"
    $checkinCancelled = Invoke-Api "Put" "/api/reservations/$pendingRejectId/checkin" $null @{ "X-User-Id" = "1" }
    $completeCancelled = Invoke-Api "Put" "/api/reservations/$pendingRejectId/complete" $null @{ "X-User-Id" = "1" }
    Add-Check "已取消预约不能签到或完成" ($checkinCancelled.Code -eq 409 -and $completeCancelled.Code -eq 409) "checkin=$($checkinCancelled.Code), complete=$($completeCancelled.Code)"
    $cancelCompleted = Invoke-Api "Put" "/api/reservations/$reservationId/cancel" $null @{ "X-User-Id" = "1" }
    $auditCompleted = Invoke-Api "Put" "/api/reservations/$reservationId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    $checkinCompleted = Invoke-Api "Put" "/api/reservations/$reservationId/checkin" $null @{ "X-User-Id" = "1" }
    Add-Check "已完成预约终态保护" ($cancelCompleted.Code -eq 409 -and $auditCompleted.Code -eq 409 -and $checkinCompleted.Code -eq 409) "cancel=$($cancelCompleted.Code), audit=$($auditCompleted.Code), checkin=$($checkinCompleted.Code)"

    # ------------------------------------------------------------------
    # 真实定时过期扫描：创建过去时间的 APPROVED 预约，等待 @Scheduled 自动取消
    # ------------------------------------------------------------------
    $expireVenueResp = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2
        categoryId = 1
        name = "定时过期扫描测试场馆-$runId"
        venueType = "报告厅"
        location = "东区定时任务测试点"
        description = "用于验证@Scheduled自动取消过期预约"
        capacity = 80
        fee = 99.00
        startTime = $startText
        endTime = $endText
    }
    $expireVenueId = [long]$expireVenueResp.Data.id
    $null = Invoke-Api "Put" "/api/venues/$expireVenueId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    $pastStart = (Get-Date).AddDays(-2).Date.AddHours(9)
    $pastStartText = $pastStart.ToString("yyyy-MM-ddTHH:mm:ss")
    $pastEndText = $pastStart.AddHours(2).ToString("yyyy-MM-ddTHH:mm:ss")
    $expireReservationResp = Invoke-Api "Post" "/api/reservations" @{
        userId = 1
        venueId = $expireVenueId
        startTime = $pastStartText
        endTime = $pastEndText
        participants = 10
    }
    $expireReservationId = [long]$expireReservationResp.Data.id
    $approveExpiredReservation = Invoke-Api "Put" "/api/reservations/$expireReservationId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    Add-Check "创建并批准已过期时间预约用于定时扫描" ($approveExpiredReservation.Code -eq 200 -and $approveExpiredReservation.Data.status -eq "APPROVED") "reservationId=$expireReservationId, start=$pastStartText"

    Write-Host "Waiting for @Scheduled expire scan (up to 100s) ..."
    $scheduledWaitStart = Get-Date
    $scheduledCancelled = $false
    $pollCount = 0
    $deadline = (Get-Date).AddSeconds(100)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        $pollCount++
        $expiredCheck = Invoke-Api "Get" "/api/reservations/$expireReservationId"
        if ($expiredCheck.Code -eq 200 -and $expiredCheck.Data.status -eq "CANCELLED") {
            $scheduledCancelled = $true
            break
        }
        if ($pollCount % 10 -eq 0) {
            $elapsed = [int]((Get-Date) - $scheduledWaitStart).TotalSeconds
            Write-Host "  still waiting for scheduled task... elapsed=${elapsed}s status=$($expiredCheck.Data.status)"
        }
    }
    $expiredVenueAfter = Invoke-Api "Get" "/api/venues/$expireVenueId"
    Add-Check "Spring @Scheduled 定时任务自动取消过期预约并解锁场馆" ($scheduledCancelled -and $expiredVenueAfter.Code -eq 200 -and $expiredVenueAfter.Data.status -eq "AVAILABLE" -and $null -eq $expiredVenueAfter.Data.lockedReservationNo) "reservationStatus=$(if($scheduledCancelled){'CANCELLED'}else{'NOT_CANCELLED'}), venueStatus=$($expiredVenueAfter.Data.status), waitSeconds=$([int]((Get-Date)-$scheduledWaitStart).TotalSeconds)"

    $lockVenueResp = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2
        categoryId = 2
        name = "并发锁测试体育馆-$runId"
        venueType = "体育馆"
        location = "西区测试馆"
        description = "用于50并发原子锁定验证"
        capacity = 200
        fee = 168.00
        startTime = $startText
        endTime = $endText
    }
    $lockVenueId = [long]$lockVenueResp.Data.id
    $null = Invoke-Api "Put" "/api/venues/$lockVenueId/audit?pass=true" $null @{ "X-User-Id" = "3" }

    $tasks = New-Object 'System.Collections.Generic.List[System.Threading.Tasks.Task[System.Net.Http.HttpResponseMessage]]'
    for ($i = 1; $i -le 50; $i++) {
        $no = "CONC_${runId}_$i"
        $url = "$GatewayUrl/api/venues/$lockVenueId/lock?reservationNo=$no"
        $tasks.Add($httpClient.PutAsync($url, $null))
    }
    $successCount = 0
    foreach ($task in $tasks) {
        $resp = $task.GetAwaiter().GetResult()
        $text = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        $obj = $text | ConvertFrom-Json
        if ($obj.code -eq 200 -and $obj.data -eq $true) {
            $successCount++
        }
        $resp.Dispose()
    }
    $winnerVenue = Invoke-Api "Get" "/api/venues/$lockVenueId"
    $winnerNo = [string]$winnerVenue.Data.lockedReservationNo
    $unlockWinner = Invoke-Api "Put" "/api/venues/$lockVenueId/unlock?reservationNo=$winnerNo"
    Add-Check "50并发场馆锁定仅一个成功并安全解锁" ($successCount -eq 1 -and $winnerVenue.Data.status -eq "LOCKED" -and -not [string]::IsNullOrWhiteSpace($winnerNo) -and $winnerNo -like "CONC_${runId}_*" -and $unlockWinner.Data -eq $true) "successCount=$successCount, winnerNo=$winnerNo, unlock=$($unlockWinner.Data)"

    $passed = @($checks | Where-Object { $_.passed }).Count
    $result = [ordered]@{
        runId = $runId
        executedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        gatewayUrl = $GatewayUrl
        nacosUrl = $NacosUrl
        nacosGroup = "zqw151"
        checkCount = $checks.Count
        passedCount = $passed
        failedCount = $checks.Count - $passed
        records = $checks
        createdIds = [ordered]@{
            newStudentId = $newStudentId
            venueId = $venueId
            selfVenueId = $selfVenueId
            reservationId = $reservationId
            lockVenueId = $lockVenueId
        }
    }
    $resultPath = Join-Path $RuntimeDir "integration-results.json"
    [System.IO.File]::WriteAllText($resultPath, ($result | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
    "INTEGRATION_SUCCESS checks=$($checks.Count) passed=$passed result=$resultPath"
}
finally {
    foreach ($proc in $processes) {
        try {
            if (-not $proc.HasExited) {
                $proc.Kill()
                $proc.WaitForExit(5000) | Out-Null
            }
        } catch {
        }
    }
    $httpClient.Dispose()
}
