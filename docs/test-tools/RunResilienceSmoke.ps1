param(
    [string]$ProjectRoot = "",
    [string]$RuntimeDir = "",
    [string]$JavaExe = "D:\jdk-17.0.12_windows-x64_bin\jdk-17.0.12\bin\java.exe",
    [string]$NacosUrl = "http://127.0.0.1:8848",
    [string]$NacosGroup = "zqw151"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Net.Http

$workspaceRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $ProjectRoot = Join-Path $workspaceRoot "campus-venue-parent"
}
if ([string]::IsNullOrWhiteSpace($RuntimeDir)) {
    $RuntimeDir = Join-Path $workspaceRoot "runtime-logs"
}
if (-not (Test-Path -LiteralPath $RuntimeDir)) {
    New-Item -ItemType Directory -Path $RuntimeDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $JavaExe)) {
    throw "Java 17 executable not found: $JavaExe"
}

$services = @(
    @{ name = "user-service"; port = 8081; jar = "user-service\target\user-service-1.0.0.jar"; endpoint = "/v3/api-docs" },
    @{ name = "venue-service"; port = 8082; jar = "venue-service\target\venue-service-1.0.0.jar"; endpoint = "/v3/api-docs" },
    @{ name = "reservation-service"; port = 8083; jar = "reservation-service\target\reservation-service-1.0.0.jar"; endpoint = "/v3/api-docs" },
    @{ name = "feedback-service"; port = 8084; jar = "feedback-service\target\feedback-service-1.0.0.jar"; endpoint = "/v3/api-docs" },
    @{ name = "gateway-service"; port = 8080; jar = "gateway-service\target\gateway-service-1.0.0.jar"; endpoint = "/actuator/health" }
)

$processes = New-Object System.Collections.ArrayList
$managedEnv = @(
    "SPRING_CLOUD_NACOS_DISCOVERY_ENABLED",
    "MYSQL_HOST",
    "MYSQL_PORT",
    "MYSQL_USERNAME",
    "MYSQL_PASSWORD",
    "SPRING_DATASOURCE_HIKARI_INITIALIZATION_FAIL_TIMEOUT"
)
$originalEnv = @{}
foreach ($name in $managedEnv) {
    $originalEnv[$name] = [Environment]::GetEnvironmentVariable($name, "Process")
}

function Get-NacosHealthyCount([string]$serviceName) {
    $uri = "$NacosUrl/nacos/v1/ns/instance/list?serviceName=$serviceName&groupName=$NacosGroup&namespaceId=public&healthyOnly=true"
    try {
        $response = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 5
        return @($response.hosts).Count
    } catch {
        return -1
    }
}

function Wait-NacosEmpty([int]$timeoutSeconds = 45) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    do {
        $total = 0
        foreach ($svc in $services) {
            $count = Get-NacosHealthyCount $svc.name
            if ($count -gt 0) {
                $total += $count
            }
        }
        if ($total -eq 0) {
            return $true
        }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)
    return $false
}

function Wait-HttpStatus([string]$url, [int]$timeoutSeconds = 75) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    $lastStatus = -1
    while ((Get-Date) -lt $deadline) {
        try {
            $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5
            $lastStatus = [int]$response.StatusCode
            if ($lastStatus -eq 200) {
                return [pscustomobject]@{ status = $lastStatus; body = $response.Content }
            }
        } catch {
            if ($_.Exception.Response) {
                $lastStatus = [int]$_.Exception.Response.StatusCode
            }
        }
        Start-Sleep -Milliseconds 800
    }
    throw "Timed out waiting for HTTP 200: $url (lastStatus=$lastStatus)"
}

try {
    foreach ($port in 8080, 8081, 8082, 8083, 8084) {
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            $async = $client.BeginConnect("127.0.0.1", $port, $null, $null)
            if ($async.AsyncWaitHandle.WaitOne(300) -and $client.Connected) {
                throw "Port $port is already in use."
            }
        } finally {
            $client.Close()
        }
    }

    if (-not (Wait-NacosEmpty 45)) {
        throw "Nacos group $NacosGroup still contains old service instances."
    }

    [Environment]::SetEnvironmentVariable("SPRING_CLOUD_NACOS_DISCOVERY_ENABLED", "false", "Process")
    [Environment]::SetEnvironmentVariable("MYSQL_HOST", "127.0.0.1", "Process")
    [Environment]::SetEnvironmentVariable("MYSQL_PORT", "3399", "Process")
    [Environment]::SetEnvironmentVariable("MYSQL_USERNAME", "root", "Process")
    [Environment]::SetEnvironmentVariable("MYSQL_PASSWORD", "unused", "Process")
    [Environment]::SetEnvironmentVariable("SPRING_DATASOURCE_HIKARI_INITIALIZATION_FAIL_TIMEOUT", "-1", "Process")

    foreach ($svc in $services) {
        $jarPath = Join-Path $ProjectRoot $svc.jar
        if (-not (Test-Path -LiteralPath $jarPath)) {
            throw "JAR not found: $jarPath"
        }
        $outLog = Join-Path $RuntimeDir ("resilience-" + $svc.name + ".out.log")
        $errLog = Join-Path $RuntimeDir ("resilience-" + $svc.name + ".err.log")
        $process = Start-Process -FilePath $JavaExe -ArgumentList @("-jar", $jarPath) `
            -WorkingDirectory $ProjectRoot `
            -RedirectStandardOutput $outLog -RedirectStandardError $errLog `
            -WindowStyle Hidden -PassThru
        [void]$processes.Add([pscustomobject]@{ process = $process; name = $svc.name })
    }

    $results = New-Object System.Collections.ArrayList
    foreach ($svc in $services) {
        $apiResult = Wait-HttpStatus ("http://127.0.0.1:" + $svc.port + $svc.endpoint) 75
        $uiStatus = -1
        if ($svc.name -ne "gateway-service") {
            $ui = Wait-HttpStatus ("http://127.0.0.1:" + $svc.port + "/swagger-ui/index.html") 30
            $uiStatus = $ui.status
        }
        $nacosCount = Get-NacosHealthyCount $svc.name
        if ($nacosCount -ne 0) {
            throw "Nacos discovery should be disabled for $($svc.name), but healthy count is $nacosCount."
        }
        [void]$results.Add([ordered]@{
            name = $svc.name
            port = $svc.port
            primaryEndpoint = $svc.endpoint
            primaryEndpointStatus = $apiResult.status
            swaggerUiStatus = $uiStatus
            nacosHealthyInstances = $nacosCount
            started = $true
        })
    }

    $summary = [ordered]@{
        executedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        scenario = "Nacos discovery disabled and database connection delayed/unavailable"
        nacosDiscoveryEnabled = $false
        databaseHost = "127.0.0.1:3399"
        hikariInitializationFailTimeout = -1
        nacosGroupObservedDuringTest = $NacosGroup
        serviceCount = $results.Count
        allStarted = (@($results | Where-Object { -not $_.started }).Count -eq 0)
        businessSwaggerUiOk = (@($results | Where-Object { $_.name -ne "gateway-service" -and $_.swaggerUiStatus -eq 200 }).Count -eq 4)
        allNacosRegistrationsSuppressed = (@($results | Where-Object { $_.nacosHealthyInstances -eq 0 }).Count -eq 5)
        services = $results
    }
    $resultPath = Join-Path $RuntimeDir "resilience-smoke-results.json"
    [System.IO.File]::WriteAllText(
        $resultPath,
        ($summary | ConvertTo-Json -Depth 10),
        [System.Text.UTF8Encoding]::new($false)
    )
    "RESILIENCE_SMOKE_SUCCESS services=$($results.Count) swaggerUiOk=$($summary.businessSwaggerUiOk) nacosSuppressed=$($summary.allNacosRegistrationsSuppressed) output=$resultPath"
} finally {
    foreach ($entry in $processes) {
        try {
            if ($entry.process -and -not $entry.process.HasExited) {
                $entry.process.Kill()
                $entry.process.WaitForExit(5000) | Out-Null
            }
        } catch {
        }
    }
    foreach ($name in $managedEnv) {
        [Environment]::SetEnvironmentVariable($name, $originalEnv[$name], "Process")
    }
}
