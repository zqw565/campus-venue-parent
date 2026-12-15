param(
    [string]$BaseUrl = "http://127.0.0.1/zentao",
    [string]$CaptureDataPath = "$PSScriptRoot\zentao-capture-data.json",
    [string]$ScreenshotDir = "",
    [string]$ChromeExe = "C:\Program Files\Google\Chrome\Application\chrome.exe",
    [string]$Account = "admin",
    [string]$Password = $env:ZENTAO_PASSWORD,
    [int]$DebugPort = 9225,
    [int]$Width = 1600,
    [int]$Height = 1000
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Net.Http

if ([string]::IsNullOrWhiteSpace($Password)) {
    throw "Set ZENTAO_PASSWORD or pass -Password."
}
if ([string]::IsNullOrWhiteSpace($ScreenshotDir)) {
    $workspaceRoot = Split-Path -Parent $PSScriptRoot
    $ScreenshotDir = Join-Path $workspaceRoot "report-assets\screenshots"
}
if (-not (Test-Path -LiteralPath $ChromeExe)) {
    throw "Chrome not found: $ChromeExe"
}
if (-not (Test-Path -LiteralPath $CaptureDataPath)) {
    throw "Capture data not found: $CaptureDataPath"
}
if (-not (Test-Path -LiteralPath $ScreenshotDir)) {
    New-Item -ItemType Directory -Path $ScreenshotDir -Force | Out-Null
}

$utf8 = [System.Text.Encoding]::UTF8
$captures = [System.IO.File]::ReadAllText($CaptureDataPath, $utf8) | ConvertFrom-Json

function Get-WebLoginToken {
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.CookieContainer = [System.Net.CookieContainer]::new()
    $handler.AllowAutoRedirect = $false
    $client = [System.Net.Http.HttpClient]::new($handler)
    try {
        $loginUrl = "$BaseUrl/user-login.json"
        $get = $client.GetAsync($loginUrl).GetAwaiter().GetResult()
        $null = $get.Content.ReadAsStringAsync().GetAwaiter().GetResult()

        $request = [System.Net.Http.HttpRequestMessage]::new(
            [System.Net.Http.HttpMethod]::Post,
            $loginUrl
        )
        $form = "account=$([Uri]::EscapeDataString($Account))&password=$([Uri]::EscapeDataString($Password))&passwordStrength=3&keepLogin=0"
        $request.Content = [System.Net.Http.StringContent]::new(
            $form,
            $utf8,
            "application/x-www-form-urlencoded"
        )
        $request.Headers.Add("X-Requested-With", "XMLHttpRequest")
        $request.Headers.Referrer = [Uri]$loginUrl
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        if ([int]$response.StatusCode -ne 200) {
            throw "ZenTao web login failed: HTTP $([int]$response.StatusCode) $text"
        }
        $json = $text | ConvertFrom-Json
        if ($json.status -ne "success" -or -not $json.token) {
            throw "ZenTao web login failed: $text"
        }
        return [string]$json.token
    } finally {
        $client.Dispose()
    }
}

function Start-DebugChrome {
    $profile = Join-Path $env:TEMP ("zentao-chrome-" + [Guid]::NewGuid().ToString("N"))
    $outLog = Join-Path $env:TEMP ("zentao-chrome-" + [Guid]::NewGuid().ToString("N") + ".out.log")
    $errLog = Join-Path $env:TEMP ("zentao-chrome-" + [Guid]::NewGuid().ToString("N") + ".err.log")
    New-Item -ItemType Directory -Path $profile -Force | Out-Null

    $arguments = @(
        "--headless=new",
        "--disable-gpu",
        "--disable-crash-reporter",
        "--disable-breakpad",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--hide-scrollbars",
        "--remote-allow-origins=*",
        "--remote-debugging-port=$DebugPort",
        "--user-data-dir=$profile",
        "--window-size=$Width,$Height",
        "about:blank"
    )
    $process = Start-Process -FilePath $ChromeExe -ArgumentList $arguments -WindowStyle Hidden `
        -RedirectStandardOutput $outLog -RedirectStandardError $errLog -PassThru

    $deadline = (Get-Date).AddSeconds(20)
    $target = $null
    while ((Get-Date) -lt $deadline) {
        try {
            $json = Invoke-RestMethod -Uri "http://127.0.0.1:$DebugPort/json/list" -Method Get -TimeoutSec 2
            $target = @($json | Where-Object { $_.type -eq "page" }) | Select-Object -First 1
            if ($target) { break }
        } catch {
        }
        Start-Sleep -Milliseconds 300
    }
    if (-not $target) {
        $stderr = ""
        if (Test-Path -LiteralPath $errLog) {
            $stderr = [System.IO.File]::ReadAllText($errLog, $utf8)
        }
        throw "Timed out waiting for Chrome DevTools. ChromeExited=$($process.HasExited) Error=$stderr"
    }
    return [pscustomobject]@{
        process = $process
        profile = $profile
        outLog = $outLog
        errLog = $errLog
        wsUrl = [string]$target.webSocketDebuggerUrl
    }
}

function Connect-Cdp([string]$WebSocketUrl) {
    $ws = [System.Net.WebSockets.ClientWebSocket]::new()
    $uri = [Uri]$WebSocketUrl
    $null = $ws.Options.SetRequestHeader("Origin", "http://127.0.0.1:$DebugPort")
    $null = $ws.ConnectAsync($uri, [System.Threading.CancellationToken]::None).GetAwaiter().GetResult()
    return ,$ws
}

$script:cdpId = 0
function Invoke-Cdp {
    param(
        [System.Net.WebSockets.ClientWebSocket]$Socket,
        [string]$Method,
        $Params = @{}
    )
    $script:cdpId++
    $id = $script:cdpId
    $message = @{
        id = $id
        method = $Method
        params = $Params
    } | ConvertTo-Json -Depth 20 -Compress
    $bytes = $utf8.GetBytes($message)
    $segment = [System.ArraySegment[byte]]::new($bytes)
    $Socket.SendAsync(
        $segment,
        [System.Net.WebSockets.WebSocketMessageType]::Text,
        $true,
        [System.Threading.CancellationToken]::None
    ).GetAwaiter().GetResult()

    $buffer = New-Object byte[] 65536
    while ($true) {
        $stream = New-Object System.IO.MemoryStream
        do {
            $readSegment = [System.ArraySegment[byte]]::new($buffer)
            $result = $Socket.ReceiveAsync(
                $readSegment,
                [System.Threading.CancellationToken]::None
            ).GetAwaiter().GetResult()
            if ($result.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) {
                throw "CDP WebSocket closed."
            }
            $stream.Write($buffer, 0, $result.Count)
        } while (-not $result.EndOfMessage)

        $text = $utf8.GetString($stream.ToArray())
        $stream.Dispose()
        $response = $text | ConvertFrom-Json
        if ($response.id -eq $id) {
            if ($response.error) {
                throw "CDP $Method failed: $($response.error.message)"
            }
            return $response.result
        }
    }
}

function Wait-PageReady {
    param(
        [System.Net.WebSockets.ClientWebSocket]$Socket,
        [int]$ExtraWaitMs
    )
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        $state = Invoke-Cdp -Socket $Socket -Method "Runtime.evaluate" -Params @{
            expression = "document.readyState"
            returnByValue = $true
        }
        if ($state.result.value -eq "complete") { break }
    }
    Start-Sleep -Milliseconds $ExtraWaitMs
}

$chrome = $null
$socket = $null
try {
    $token = Get-WebLoginToken
    $chrome = Start-DebugChrome
    $socket = Connect-Cdp -WebSocketUrl $chrome.wsUrl

    $null = Invoke-Cdp -Socket $socket -Method "Page.enable"
    $null = Invoke-Cdp -Socket $socket -Method "Network.enable"
    $null = Invoke-Cdp -Socket $socket -Method "Emulation.setDeviceMetricsOverride" -Params @{
        width = $Width
        height = $Height
        deviceScaleFactor = 1
        mobile = $false
    }
    $null = Invoke-Cdp -Socket $socket -Method "Network.setCookie" -Params @{
        name = "zentaosid"
        value = $token
        domain = "127.0.0.1"
        path = "/zentao/"
        httpOnly = $true
        secure = $false
    }
    $null = Invoke-Cdp -Socket $socket -Method "Network.setCookie" -Params @{
        name = "lang"
        value = "zh-cn"
        domain = "127.0.0.1"
        path = "/zentao/"
    }
    $null = Invoke-Cdp -Socket $socket -Method "Network.setCookie" -Params @{
        name = "device"
        value = "desktop"
        domain = "127.0.0.1"
        path = "/zentao/"
    }

    $captured = New-Object System.Collections.ArrayList
    foreach ($capture in $captures) {
        $url = [string]$capture.url
        $shotWidth = $Width
        $shotHeight = $Height
        if ($capture.PSObject.Properties["width"] -and [int]$capture.width -gt 0) {
            $shotWidth = [int]$capture.width
        }
        if ($capture.PSObject.Properties["height"] -and [int]$capture.height -gt 0) {
            $shotHeight = [int]$capture.height
        }
        $null = Invoke-Cdp -Socket $socket -Method "Emulation.setDeviceMetricsOverride" -Params @{
            width = $shotWidth
            height = $shotHeight
            deviceScaleFactor = 1
            mobile = $false
        }
        $null = Invoke-Cdp -Socket $socket -Method "Page.navigate" -Params @{ url = $url }
        Wait-PageReady -Socket $socket -ExtraWaitMs ([int]$capture.waitMs)

        $shot = Invoke-Cdp -Socket $socket -Method "Page.captureScreenshot" -Params @{
            format = "png"
            fromSurface = $true
            captureBeyondViewport = $false
        }
        $targetPath = Join-Path $ScreenshotDir ([string]$capture.file)
        $pngBytes = [Convert]::FromBase64String([string]$shot.data)
        [System.IO.File]::WriteAllBytes($targetPath, $pngBytes)

        [void]$captured.Add([ordered]@{
            file = [string]$capture.file
            sourceUrl = $url
            capturedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
            note = [string]$capture.note
            size = $pngBytes.Length
        })
        Write-Output "Captured $($capture.file) <- $url ($($pngBytes.Length) bytes)"
    }

    $manifest = [ordered]@{
        capturedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        environment = "ZenTao 22.7 + Chrome 158 + authenticated admin session"
        screenshots = $captured
    }
    $manifestPath = Join-Path $ScreenshotDir "zentao-manifest.json"
    [System.IO.File]::WriteAllText(
        $manifestPath,
        ($manifest | ConvertTo-Json -Depth 10),
        [System.Text.UTF8Encoding]::new($false)
    )
    Write-Output "ZENTAO_SCREENSHOTS_DONE count=$($captured.Count) manifest=$manifestPath"
} finally {
    if ($socket) {
        try { $socket.Dispose() } catch {}
    }
    if ($chrome) {
        try {
            if ($chrome.process -and -not $chrome.process.HasExited) {
                $chrome.process.Kill()
                $chrome.process.WaitForExit(5000) | Out-Null
            }
        } catch {}
        try {
            $profilePattern = "*" + [string]$chrome.profile + "*"
            $chromeProcesses = Get-CimInstance Win32_Process -Filter "Name='chrome.exe'" |
                Where-Object { $_.CommandLine -like $profilePattern }
            foreach ($chromeProcess in $chromeProcesses) {
                Stop-Process -Id $chromeProcess.ProcessId -Force -ErrorAction SilentlyContinue
            }
        } catch {}
        foreach ($path in @($chrome.profile, $chrome.outLog, $chrome.errLog)) {
            if ($path -and (Test-Path -LiteralPath $path)) {
                Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
