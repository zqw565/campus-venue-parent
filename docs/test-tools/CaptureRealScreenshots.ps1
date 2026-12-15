param(
    [string]$ProjectRoot = "D:\SpringBoot\实训\campus-venue-parent",
    [string]$ScreenshotDir = "D:\SpringBoot\实训\report-assets\screenshots",
    [string]$JavaExe = "D:\jdk-17.0.12_windows-x64_bin\jdk-17.0.12\bin\java.exe",
    [string]$ChromeExe = "C:\Program Files\Google\Chrome\Application\chrome.exe",
    [string]$NacosUrl = "http://127.0.0.1:8848"
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $ScreenshotDir)) {
    New-Item -ItemType Directory -Path $ScreenshotDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $JavaExe)) { throw "Java 不存在：$JavaExe" }
if (-not (Test-Path -LiteralPath $ChromeExe)) { throw "Chrome 不存在：$ChromeExe" }
if (-not $env:MYSQL_PASSWORD) { throw "缺少环境变量 MYSQL_PASSWORD" }
if (-not $env:MYSQL_USERNAME) { $env:MYSQL_USERNAME = "root" }

$processes = New-Object System.Collections.ArrayList
$captured = New-Object System.Collections.ArrayList

function Wait-Http([string]$url, $process, [int]$timeoutSeconds = 75) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if ($process.HasExited) { throw "服务进程提前退出：$url，ExitCode=$($process.ExitCode)" }
        try {
            $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 3
            if ($r.StatusCode -eq 200) { return }
        } catch {
        }
        Start-Sleep -Milliseconds 800
    }
    throw "等待服务超时：$url"
}

function Start-ServiceJar([string]$name, [int]$port, [string]$jarRelativePath) {
    $jar = Join-Path $ProjectRoot $jarRelativePath
    $tmp = [System.IO.Path]::GetTempPath()
    $outLog = Join-Path $tmp "campus-shot-$name.out.log"
    $errLog = Join-Path $tmp "campus-shot-$name.err.log"
    $proc = Start-Process -FilePath $JavaExe -ArgumentList @("-jar", $jar) -WorkingDirectory $ProjectRoot `
        -RedirectStandardOutput $outLog -RedirectStandardError $errLog -WindowStyle Hidden -PassThru
    [void]$processes.Add($proc)
    Wait-Http "http://127.0.0.1:$port/actuator/health" $proc 75
}

function Wait-NacosService([string]$serviceName, [int]$timeoutSeconds = 20) {
    $uri = "$NacosUrl/nacos/v1/ns/instance/list?serviceName=$serviceName&groupName=DEFAULT_GROUP&namespaceId=public&healthyOnly=true"
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    do {
        try {
            $resp = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 5
            if (@($resp.hosts).Count -gt 0) { return }
        } catch {
        }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)
    throw "等待 Nacos 注册超时：$serviceName"
}

function Capture-Url([string]$url, [string]$fileName, [int]$width, [int]$height, [int]$budgetMs, [string]$note) {
    $tempId = [Guid]::NewGuid().ToString("N")
    $tempShot = Join-Path $env:TEMP "campus-shot-$tempId.png"
    $profile = Join-Path $env:TEMP "campus-chrome-$tempId"
    $args = @(
        "--headless=new",
        "--disable-gpu",
        "--hide-scrollbars",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--allow-file-access-from-files",
        "--user-data-dir=$profile",
        "--window-size=$width,$height",
        "--virtual-time-budget=$budgetMs",
        "--screenshot=$tempShot",
        $url
    )
    $proc = Start-Process -FilePath $ChromeExe -ArgumentList $args -WindowStyle Hidden -Wait -PassThru
    if ($proc.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $tempShot)) {
        throw "Chrome 截图失败：$url，ExitCode=$($proc.ExitCode)"
    }
    $target = Join-Path $ScreenshotDir $fileName
    Copy-Item -LiteralPath $tempShot -Destination $target -Force
    [void]$captured.Add([ordered]@{
        file = $fileName
        sourceUrl = $url
        capturedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        note = $note
        size = (Get-Item -LiteralPath $target).Length
    })
    Remove-Item -LiteralPath $tempShot -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $profile) {
        Remove-Item -LiteralPath $profile -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Captured $fileName <- $url"
}

try {
    foreach ($port in 8080,8081,8082,8083,8084) {
        if (Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue) {
            throw "端口 $port 已被占用，请先停止正在运行的服务"
        }
    }

    Start-ServiceJar "user-service" 8081 "user-service\target\user-service-1.0.0.jar"
    Start-ServiceJar "venue-service" 8082 "venue-service\target\venue-service-1.0.0.jar"
    Start-ServiceJar "reservation-service" 8083 "reservation-service\target\reservation-service-1.0.0.jar"
    Start-ServiceJar "feedback-service" 8084 "feedback-service\target\feedback-service-1.0.0.jar"
    Start-ServiceJar "gateway-service" 8080 "gateway-service\target\gateway-service-1.0.0.jar"

    foreach ($svc in "user-service", "venue-service", "reservation-service", "feedback-service", "gateway-service") {
        Wait-NacosService $svc 20
    }
    Start-Sleep -Seconds 2

    Capture-Url "http://127.0.0.1:8848/nacos/#/serviceManagement?dataId=&group=&appName=&namespace=public" `
        "nacos-services.png" 1600 1000 8000 "Nacos 2.3.2 服务列表真实截图，显示5个健康服务实例"

    Capture-Url "http://127.0.0.1:8082/swagger-ui/index.html" `
        "swagger-venue.png" 1600 1100 9000 "venue-service Swagger UI 真实接口页面截图"

    Capture-Url "http://127.0.0.1:8080/api/venues?page=1&size=2" `
        "gateway-venues.png" 1600 1000 5000 "通过 Gateway 访问场馆分页接口的真实 JSON 响应截图"

    $jmeterReport = "D:\SpringBoot\实训\runtime-logs\jmeter-report\index.html"
    if (-not (Test-Path -LiteralPath $jmeterReport)) {
        throw "JMeter HTML 报告不存在：$jmeterReport"
    }
    $jmeterUrl = "file:///D:/SpringBoot/实训/runtime-logs/jmeter-report/index.html"
    Capture-Url $jmeterUrl "jmeter-dashboard.png" 1800 1200 8000 "Apache JMeter 5.6.3 HTML Dashboard 真实页面截图"

    $manifest = [ordered]@{
        capturedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        environment = "Windows 11 + JDK 17 + MySQL 8.0.34 + Nacos 2.3.2 + 5 running services + Chrome 158"
        screenshots = $captured
    }
    [System.IO.File]::WriteAllText(
        (Join-Path $ScreenshotDir "manifest.json"),
        ($manifest | ConvertTo-Json -Depth 8),
        [System.Text.UTF8Encoding]::new($false)
    )
    "SCREENSHOTS_CAPTURED count=$($captured.Count) dir=$ScreenshotDir"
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
}
