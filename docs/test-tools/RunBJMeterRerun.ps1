param(
    [string]$ProjectRoot = ".",
    [string]$EvidenceSubdir = "docs\test-evidence\jmeter-b-20261216",
    [int]$MySqlPort = 3307,
    [string]$JmeterBat = "C:\Users\q\AppData\Local\Temp\apache-jmeter-5.6.3\bin\jmeter.bat"
)

$ErrorActionPreference = "Stop"
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$Java17Home = "D:\jdk-17.0.12_windows-x64_bin\jdk-17.0.12"
$Java17 = Join-Path $Java17Home "bin\java.exe"
$Mysqld = "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe"
$Mysql = "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
$NacosSource = "D:\nacos-server-2.3.2\nacos"
$EvidenceDir = Join-Path $ProjectRoot $EvidenceSubdir
$RunRoot = Join-Path $env:TEMP ("campus-b-jmeter-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
$TestPassword = "CampusIT_20261216"
$processes = New-Object System.Collections.ArrayList
$nacosProcess = $null
$mysqlProcess = $null
$success = $false

Add-Type -AssemblyName System.Net.Http
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.Net.ServicePointManager]::DefaultConnectionLimit = 100

function Get-ListeningPid {
    param([int]$Port)
    $lines = & (Join-Path $env:SystemRoot "System32\netstat.exe") -ano
    foreach ($line in $lines) {
        if ($line -match ("^\s*TCP\s+\S+:" + $Port + "\s+\S+\s+LISTENING\s+(\d+)\s*$")) {
            return [int]$Matches[1]
        }
    }
    return $null
}

function Wait-TcpPort {
    param([string]$HostName, [int]$Port, [int]$TimeoutSeconds)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $client = $null
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $async = $client.BeginConnect($HostName, $Port, $null, $null)
            if ($async.AsyncWaitHandle.WaitOne(300) -and $client.Connected) {
                $client.EndConnect($async)
                return $true
            }
        } catch {
        } finally {
            if ($null -ne $client) { $client.Close() }
        }
        Start-Sleep -Milliseconds 400
    }
    return $false
}

function Wait-Http {
    param([string]$Url, $Process, [int]$TimeoutSeconds = 75)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if ($Process.HasExited) {
            throw "Service exited early: $Url (exit=$($Process.ExitCode))"
        }
        try {
            $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 3
            if ($resp.StatusCode -eq 200) { return }
        } catch {
        }
        Start-Sleep -Milliseconds 700
    }
    throw "Timeout waiting for $Url"
}

function Start-ServiceJar {
    param([string]$Name, [int]$Port, [string]$JarRelativePath)
    $jar = Join-Path $ProjectRoot $JarRelativePath
    if (-not (Test-Path -LiteralPath $jar)) { throw "JAR not found: $jar" }
    $logDir = Join-Path $EvidenceDir "service-logs"
    if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $out = Join-Path $logDir "$Name.out.log"
    $err = Join-Path $logDir "$Name.err.log"
    $p = Start-Process -FilePath $Java17 -ArgumentList @("-jar", $jar) -WorkingDirectory $ProjectRoot `
        -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    [void]$processes.Add($p)
    Wait-Http "http://127.0.0.1:$Port/actuator/health" $p 75
    Write-Output "Started $Name :$Port (PID=$($p.Id))"
}

$httpClient = New-Object System.Net.Http.HttpClient
$httpClient.Timeout = [TimeSpan]::FromSeconds(25)

function Invoke-Api {
    param([string]$Method, [string]$Path, $Body = $null, [hashtable]$Headers = @{})
    $methodObj = New-Object System.Net.Http.HttpMethod -ArgumentList ($Method.ToUpperInvariant())
    $request = New-Object System.Net.Http.HttpRequestMessage($methodObj, ("http://127.0.0.1:8080" + $Path))
    $request.Headers.Accept.ParseAdd("application/json")
    foreach ($key in $Headers.Keys) {
        [void]$request.Headers.TryAddWithoutValidation($key, [string]$Headers[$key])
    }
    if ($null -ne $Body) {
        $json = $Body | ConvertTo-Json -Depth 15 -Compress
        $request.Content = New-Object System.Net.Http.StringContent -ArgumentList $json, ([System.Text.Encoding]::UTF8), "application/json"
    }
    $response = $httpClient.SendAsync($request).GetAwaiter().GetResult()
    $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    $status = [int]$response.StatusCode
    $obj = $null
    try { $obj = $text | ConvertFrom-Json } catch { }
    $response.Dispose(); $request.Dispose()
    return [pscustomobject]@{
        HttpStatus = $status
        Code = if ($null -ne $obj) { [int]$obj.code } else { -1 }
        Message = if ($null -ne $obj) { [string]$obj.message } else { $text }
        Data = if ($null -ne $obj) { $obj.data } else { $null }
        Raw = $text
    }
}

function Convert-JtlToSummary {
    param([string]$JtlPath, [string]$HtmlDir, [string]$ScriptPath, [string]$Endpoint, [string]$RoleAccount)
    $rows = @(Import-Csv -LiteralPath $JtlPath -Delimiter ",")
    if ($rows.Count -eq 0) { throw "JTL has no samples: $JtlPath" }
    $failed = @($rows | Where-Object { $_.success -ne "true" }).Count
    $elapsed = @($rows | ForEach-Object { [int]$_.elapsed })
    $sorted = @($elapsed | Sort-Object)
    $first = [long]$rows[0].timeStamp
    $lastRow = $rows[$rows.Count - 1]
    $last = [long]$lastRow.timeStamp + [int]$lastRow.elapsed
    $durationSec = [Math]::Max(0.001, ($last - $first) / 1000.0)
    $avg = ($elapsed | Measure-Object -Average).Average
    $min = ($elapsed | Measure-Object -Minimum).Minimum
    $max = ($elapsed | Measure-Object -Maximum).Maximum
    $p95Index = [Math]::Min($sorted.Count - 1, [Math]::Max(0, [int][Math]::Ceiling($sorted.Count * 0.95) - 1))
    $p95 = $sorted[$p95Index]
    return [ordered]@{
        executedByAccount = $RoleAccount
        endpoint = $Endpoint
        script = $ScriptPath
        jtl = $JtlPath
        htmlReport = $HtmlDir
        samples = $rows.Count
        errors = $failed
        errorRatePercent = [Math]::Round(($failed / [double]$rows.Count) * 100, 2)
        throughputPerSec = [Math]::Round($rows.Count / $durationSec, 2)
        averageMs = [Math]::Round($avg, 2)
        minMs = $min
        p95Ms = $p95
        maxMs = $max
        durationSec = [Math]::Round($durationSec, 2)
        allHttp200 = (@($rows | Where-Object { $_.responseCode -ne "200" }).Count -eq 0)
        allSuccess = ($failed -eq 0)
    }
}

function Invoke-JmeterPlan {
    param([string]$Name, [string]$JmxPath, [string]$Endpoint, [string]$RoleAccount)
    $dir = Join-Path $EvidenceDir $Name
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $jtl = Join-Path $dir "$Name.jtl"
    $html = Join-Path $dir "html-report"
    $console = Join-Path $dir "jmeter-console.log"
    $err = Join-Path $dir "jmeter-console.err.log"
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    Push-Location (Join-Path $ProjectRoot "docs\jmeter")
    try {
        $jmOut = & $JmeterBat -n -t $JmxPath -l $jtl -e -o $html 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        Pop-Location
        $ErrorActionPreference = $oldEap
    }
    $jmOut | Set-Content -LiteralPath $console -Encoding UTF8
    if ($exitCode -ne 0 -or -not (Test-Path -LiteralPath $jtl)) {
        Set-Content -LiteralPath $err -Value ("JMeter exit code=" + $exitCode) -Encoding UTF8
        throw "JMeter plan failed: $Name (exit=$exitCode)"
    }
    $summary = Convert-JtlToSummary -JtlPath $jtl -HtmlDir $html -ScriptPath $JmxPath -Endpoint $Endpoint -RoleAccount $RoleAccount
    $summaryPath = Join-Path $dir "summary.json"
    [System.IO.File]::WriteAllText($summaryPath, ($summary | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("JMETER_SUCCESS {0} samples={1} errors={2} avg={3}ms p95={4}ms throughput={5}/s" -f $Name,$summary.samples,$summary.errors,$summary.averageMs,$summary.p95Ms,$summary.throughputPerSec)
    return $summary
}

try {
    if (Test-Path -LiteralPath $EvidenceDir) { throw "Evidence directory already exists: $EvidenceDir" }
    foreach ($port in 3307,8848,8080,8081,8082,8083,8084) {
        if (Get-ListeningPid -Port $port) { throw "Port $port is already in use" }
    }
    if (-not (Test-Path -LiteralPath $JmeterBat)) { throw "JMeter not found: $JmeterBat" }
    $env:JAVA_HOME = $Java17Home
    $env:PATH = "C:\Windows\System32;C:\Windows;C:\Windows\System32\Wbem;$Java17Home\bin;$env:PATH"

    New-Item -ItemType Directory -Path (Join-Path $RunRoot "mysql-data") -Force | Out-Null
    New-Item -ItemType Directory -Path $EvidenceDir -Force | Out-Null

    $mysqlData = Join-Path $RunRoot "mysql-data"
    $mysqlInitErr = Join-Path $RunRoot "mysql-init.err"
    & $Mysqld --initialize-insecure --basedir="C:\Program Files\MySQL\MySQL Server 8.0" --datadir="$mysqlData" --log-error="$mysqlInitErr"
    if ($LASTEXITCODE -ne 0) { throw "MySQL initialization failed" }

    $mysqlConfig = Join-Path $RunRoot "my.ini"
    $mysqlErr = Join-Path $RunRoot "mysql.err"
    $mysqlPid = Join-Path $RunRoot "mysql.pid"
    @(
        "[mysqld]",
        "basedir=C:/Program Files/MySQL/MySQL Server 8.0",
        "datadir=$(($mysqlData -replace '\\','/'))",
        "port=$MySqlPort",
        "bind-address=127.0.0.1",
        "mysqlx=0",
        "skip-log-bin",
        "log-error=$(($mysqlErr -replace '\\','/'))",
        "pid-file=$(($mysqlPid -replace '\\','/'))"
    ) | Set-Content -LiteralPath $mysqlConfig -Encoding ASCII

    $mysqlProcess = Start-Process -FilePath $Mysqld -ArgumentList "--defaults-file=$mysqlConfig" `
        -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $RunRoot "mysql.out") `
        -RedirectStandardError (Join-Path $RunRoot "mysql-start.err")
    if (-not (Wait-TcpPort "127.0.0.1" $MySqlPort 30)) { throw "Temporary MySQL start timeout" }

    $sqlText = Get-Content -LiteralPath (Join-Path $ProjectRoot "sql\campus_venue_init.sql") -Raw -Encoding UTF8
    $sqlTemp = Join-Path $RunRoot "init.sql"
    [System.IO.File]::WriteAllText($sqlTemp, $sqlText, (New-Object System.Text.UTF8Encoding($false)))
    & $Mysql -h 127.0.0.1 -P $MySqlPort -u root --default-character-set=utf8mb4 -e ("source " + ($sqlTemp -replace '\\','/'))
    if ($LASTEXITCODE -ne 0) { throw "Schema import failed" }
    & $Mysql -h 127.0.0.1 -P $MySqlPort -u root -e "ALTER USER 'root'@'localhost' IDENTIFIED BY '$TestPassword';"
    if ($LASTEXITCODE -ne 0) { throw "Temporary DB credential setup failed" }

    $nacosTarget = Join-Path $RunRoot "nacos"
    New-Item -ItemType Directory -Path $nacosTarget -Force | Out-Null
    foreach ($item in @("bin", "conf", "target", "LICENSE", "NOTICE")) {
        Copy-Item -LiteralPath (Join-Path $NacosSource $item) -Destination $nacosTarget -Recurse -Force
    }
    $env:JAVA_HOME = $Java17Home
    $nacosStartup = Join-Path $nacosTarget "bin\startup.cmd"
    $nacosProcess = Start-Process -FilePath (Join-Path $env:SystemRoot "System32\cmd.exe") `
        -ArgumentList @("/c", "`"$nacosStartup`" -m standalone") `
        -WorkingDirectory $nacosTarget -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $EvidenceDir "nacos-console.out.log") `
        -RedirectStandardError (Join-Path $EvidenceDir "nacos-console.err.log")
    $nacosReady = $false; $deadline = (Get-Date).AddSeconds(80)
    while ((Get-Date) -lt $deadline) {
        try {
            $r = Invoke-WebRequest -Uri "http://127.0.0.1:8848/nacos/v1/console/health/readiness" -UseBasicParsing -TimeoutSec 3
            if ($r.StatusCode -eq 200) { $nacosReady = $true; break }
        } catch { }
        Start-Sleep -Milliseconds 700
    }
    if (-not $nacosReady) { throw "Temporary Nacos readiness timeout" }

    $env:MYSQL_HOST = "127.0.0.1"
    $env:MYSQL_PORT = "$MySqlPort"
    $env:MYSQL_USERNAME = "root"
    $env:MYSQL_PASSWORD = $TestPassword
    $env:NACOS_SERVER_ADDR = "127.0.0.1:8848"
    $env:NACOS_NAMESPACE = ""
    Remove-Item Env:NACOS_GROUP -ErrorAction SilentlyContinue
    Remove-Item Env:NACOS_DISCOVERY_GROUPS -ErrorAction SilentlyContinue

    Start-ServiceJar "user-service" 8081 "user-service\target\user-service-1.0.0.jar"
    Start-ServiceJar "venue-service" 8082 "venue-service\target\venue-service-1.0.0.jar"
    Start-ServiceJar "reservation-service" 8083 "reservation-service\target\reservation-service-1.0.0.jar"
    Start-ServiceJar "feedback-service" 8084 "feedback-service\target\feedback-service-1.0.0.jar"
    Start-ServiceJar "gateway-service" 8080 "gateway-service\target\gateway-service-1.0.0.jar"
    Start-Sleep -Seconds 2

    $suffix = Get-Date -Format "yyyyMMddHHmmss"
    $loginTeacher = Invoke-Api "Post" "/api/users/login" @{ username = "teacher1"; password = "123456" }
    $loginStudent = Invoke-Api "Post" "/api/users/login" @{ username = "student1"; password = "123456" }
    $loginAdmin = Invoke-Api "Post" "/api/users/login" @{ username = "admin"; password = "123456" }
    if ($loginTeacher.Code -ne 200 -or $loginStudent.Code -ne 200 -or $loginAdmin.Code -ne 200) { throw "Seed login failed" }

    $venueStart = (Get-Date).AddDays(-1).Date.AddHours(8).ToString("yyyy-MM-ddTHH:mm:ss")
    $venueEnd = (Get-Date).AddDays(30).Date.AddHours(22).ToString("yyyy-MM-ddTHH:mm:ss")
    $reserveStart = (Get-Date).AddDays(1).Date.AddHours(9).ToString("yyyy-MM-ddTHH:mm:ss")
    $reserveEnd = (Get-Date).AddDays(1).Date.AddHours(11).ToString("yyyy-MM-ddTHH:mm:ss")

    $venue = Invoke-Api "Post" "/api/venues" @{
        publisherId = 2; categoryId = 1; name = "JMeter性能测试报告厅-$suffix"; venueType = "报告厅";
        location = "测试区"; description = "用于B模块JMeter真实联调的数据"; capacity = 150; fee = 88.00;
        startTime = $venueStart; endTime = $venueEnd
    }
    if ($venue.Code -ne 200) { throw "Seed venue create failed: $($venue.Raw)" }
    $venueId = [long]$venue.Data.id
    $venueAudit = Invoke-Api "Put" "/api/venues/$venueId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    if ($venueAudit.Code -ne 200) { throw "Seed venue audit failed: $($venueAudit.Raw)" }

    $reservation = Invoke-Api "Post" "/api/reservations" @{
        userId = 1; venueId = $venueId; startTime = $reserveStart; endTime = $reserveEnd; participants = 20
    }
    if ($reservation.Code -ne 200) { throw "Seed reservation create failed: $($reservation.Raw)" }
    $reservationId = [long]$reservation.Data.id
    $approve = Invoke-Api "Put" "/api/reservations/$reservationId/audit?pass=true" $null @{ "X-User-Id" = "3" }
    $checkin = Invoke-Api "Put" "/api/reservations/$reservationId/checkin" $null @{ "X-User-Id" = "1" }
    $complete = Invoke-Api "Put" "/api/reservations/$reservationId/complete" $null @{ "X-User-Id" = "1" }
    $feedback = Invoke-Api "Post" "/api/feedback" @{ reservationId = $reservationId; userId = 1; score = 5; content = "JMeter性能测试真实评价" }
    if ($approve.Code -ne 200 -or $checkin.Code -ne 200 -or $complete.Code -ne 200 -or $feedback.Code -ne 200) {
        throw "Seed reservation/feedback flow failed: approve=$($approve.Code), checkin=$($checkin.Code), complete=$($complete.Code), feedback=$($feedback.Code)"
    }
    $preflightReservations = Invoke-Api "Get" "/api/reservations?page=1&size=10"
    $preflightStats = Invoke-Api "Get" "/api/stats/overview"
    if ($preflightReservations.Code -ne 200 -or $preflightStats.Code -ne 200) { throw "Preflight target API failed" }

    $reservationJmx = Join-Path $ProjectRoot "docs\jmeter\reservation-load-test.jmx"
    $statsJmx = Join-Path $ProjectRoot "docs\jmeter\stats-overview-load-test.jmx"
    $reservationSummary = Invoke-JmeterPlan "reservation-load" $reservationJmx "GET /api/reservations?page=1&size=10" "yjx144"
    $statsSummary = Invoke-JmeterPlan "feedback-stats-overview" $statsJmx "GET /api/stats/overview" "yjx144"

    $seedData = [ordered]@{
        executedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        executedByAccount = "yjx144"
        seededVenueId = $venueId
        seededReservationId = $reservationId
        preflightReservations = [ordered]@{ httpStatus = $preflightReservations.HttpStatus; code = $preflightReservations.Code; raw = $preflightReservations.Raw }
        preflightStatsOverview = [ordered]@{ httpStatus = $preflightStats.HttpStatus; code = $preflightStats.Code; raw = $preflightStats.Raw }
        reservationJmeter = $reservationSummary
        feedbackStatsJmeter = $statsSummary
    }
    [System.IO.File]::WriteAllText((Join-Path $EvidenceDir "b-jmeter-summary.json"), ($seedData | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
    if (-not $reservationSummary.allSuccess -or -not $statsSummary.allSuccess) { throw "JMeter assertions failed" }
    $success = $true
    Write-Output "B_JMETER_RERUN_SUCCESS evidence=$EvidenceDir"
} finally {
    foreach ($p in $processes) {
        try { if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } } catch { }
    }
    $nacosPid = Get-ListeningPid -Port 8848
    if ($null -ne $nacosPid) { Stop-Process -Id $nacosPid -Force -ErrorAction SilentlyContinue }
    if ($null -ne $nacosProcess -and -not $nacosProcess.HasExited) { Stop-Process -Id $nacosProcess.Id -Force -ErrorAction SilentlyContinue }
    $mysqlPid = Get-ListeningPid -Port $MySqlPort
    if ($null -ne $mysqlPid) { Stop-Process -Id $mysqlPid -Force -ErrorAction SilentlyContinue }
    if ($null -ne $mysqlProcess -and -not $mysqlProcess.HasExited) { Stop-Process -Id $mysqlProcess.Id -Force -ErrorAction SilentlyContinue }
    $httpClient.Dispose()
    if ($success) {
        Start-Sleep -Seconds 2
        $resolvedRun = [IO.Path]::GetFullPath($RunRoot); $resolvedTemp = [IO.Path]::GetFullPath($env:TEMP)
        if ($resolvedRun.StartsWith($resolvedTemp, [StringComparison]::OrdinalIgnoreCase) -and (Split-Path -Leaf $resolvedRun) -like "campus-b-jmeter-*") {
            Remove-Item -LiteralPath $resolvedRun -Recurse -Force -ErrorAction SilentlyContinue
        }
    } else {
        Write-Output "Temporary run directory retained: $RunRoot"
    }
}
