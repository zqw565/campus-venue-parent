param(
    [string]$Owner = "zqw565",
    [string]$Repo = "campus-venue-parent",
    [string]$Branch = "main",
    [string]$CommitMessage = "test: add ZenTao 22.7 execution and regression evidence",
    [string]$ItemsFile = "",
    [string]$TokenFile = "",
    [string]$ResultFile = "",
    [switch]$DeleteTokenOnSuccess
)

$ErrorActionPreference = "Stop"
Remove-Item Env:HTTP_PROXY,Env:HTTPS_PROXY,Env:ALL_PROXY,Env:GIT_HTTP_PROXY,Env:GIT_HTTPS_PROXY -ErrorAction SilentlyContinue
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::DefaultConnectionLimit = 20

$utf8 = [System.Text.Encoding]::UTF8
$workspaceRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ItemsFile)) {
    $ItemsFile = Join-Path $PSScriptRoot "zentao-upload-items.json"
}
$itemsPath = $ItemsFile

if ([string]::IsNullOrWhiteSpace($TokenFile)) {
    $candidate1 = Join-Path $workspaceRoot ".github_token.txt.txt"
    $candidate2 = Join-Path $workspaceRoot ".github_token.txt"
    if (Test-Path -LiteralPath $candidate1) {
        $TokenFile = $candidate1
    } elseif (Test-Path -LiteralPath $candidate2) {
        $TokenFile = $candidate2
    } else {
        throw "GitHub token file is missing. Save a temporary token to .github_token.txt.txt first."
    }
}
if ([string]::IsNullOrWhiteSpace($ResultFile)) {
    $ResultFile = Join-Path $workspaceRoot "runtime-logs\github-zentao-upload-result.json"
}
if (-not (Test-Path -LiteralPath $TokenFile)) {
    throw "Token file not found: $TokenFile"
}

$token = [System.IO.File]::ReadAllText($TokenFile, $utf8).Trim()
if ([string]::IsNullOrWhiteSpace($token) -or -not $token.StartsWith("github_pat_")) {
    throw "Token file is empty or not a fine-grained GitHub token."
}

$headers = @{
    Authorization = "Bearer $token"
    Accept = "application/vnd.github+json"
    "X-GitHub-Api-Version" = "2022-11-28"
    "User-Agent" = "campus-venue-zentao-upload"
}
$apiBase = "https://api.github.com"

function Invoke-GitHubGet([string]$uri) {
    return Invoke-RestMethod -Uri $uri -Method Get -Headers $headers -TimeoutSec 90
}
function Invoke-GitHubPost([string]$uri, $payload) {
    $json = $payload | ConvertTo-Json -Depth 15 -Compress
    $bytes = $utf8.GetBytes($json)
    return Invoke-RestMethod -Uri $uri -Method Post -Headers $headers -ContentType "application/json; charset=utf-8" -Body $bytes -TimeoutSec 90
}
function Invoke-GitHubPatch([string]$uri, $payload) {
    $json = $payload | ConvertTo-Json -Depth 15 -Compress
    $bytes = $utf8.GetBytes($json)
    return Invoke-RestMethod -Uri $uri -Method Patch -Headers $headers -ContentType "application/json; charset=utf-8" -Body $bytes -TimeoutSec 90
}

$items = [System.IO.File]::ReadAllText($itemsPath, $utf8) | ConvertFrom-Json
foreach ($item in $items) {
    $localPath = Join-Path $workspaceRoot ([string]$item.local)
    if (-not (Test-Path -LiteralPath $localPath)) {
        throw "Local upload source not found: $localPath"
    }
}

$userInfo = Invoke-GitHubGet "$apiBase/user"
$userName = [string]$userInfo.login
$userEmail = "$($userInfo.id)+$userName@users.noreply.github.com"
$branchRef = Invoke-GitHubGet "$apiBase/repos/$Owner/$Repo/git/ref/heads/$Branch"
$parentSha = [string]$branchRef.object.sha
$parentCommit = Invoke-GitHubGet "$apiBase/repos/$Owner/$Repo/git/commits/$parentSha"
$baseTreeSha = [string]$parentCommit.tree.sha

$treeEntries = New-Object System.Collections.ArrayList
$index = 0
foreach ($item in $items) {
    $index++
    $localPath = Join-Path $workspaceRoot ([string]$item.local)
    $base64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($localPath))
    $blob = Invoke-GitHubPost "$apiBase/repos/$Owner/$Repo/git/blobs" @{
        content = $base64
        encoding = "base64"
    }
    [void]$treeEntries.Add([ordered]@{
        path = [string]$item.repo
        mode = "100644"
        type = "blob"
        sha = [string]$blob.sha
    })
    Write-Host "  blob $index/$($items.Count) $($item.repo)"
}

$tree = Invoke-GitHubPost "$apiBase/repos/$Owner/$Repo/git/trees" @{
    base_tree = $baseTreeSha
    tree = $treeEntries.ToArray()
}
$timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$commit = Invoke-GitHubPost "$apiBase/repos/$Owner/$Repo/git/commits" @{
    message = $CommitMessage
    tree = [string]$tree.sha
    parents = @($parentSha)
    author = @{ name = $userName; email = $userEmail; date = $timestamp }
    committer = @{ name = $userName; email = $userEmail; date = $timestamp }
}
$commitSha = [string]$commit.sha
$null = Invoke-GitHubPatch "$apiBase/repos/$Owner/$Repo/git/refs/heads/$Branch" @{
    sha = $commitSha
    force = $false
}

$verification = Invoke-GitHubGet "$apiBase/repos/$Owner/$Repo/git/trees/$($tree.sha)?recursive=1"
$totalFiles = @($verification.tree | Where-Object { $_.type -eq "blob" }).Count
$result = [ordered]@{
    uploadedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    repositoryUrl = "https://github.com/$Owner/$Repo"
    branch = $Branch
    commitSha = $commitSha
    shortSha = $commitSha.Substring(0, 7)
    commitMessage = $CommitMessage
    commitUrl = "https://github.com/$Owner/$Repo/commit/$commitSha"
    uploadedFiles = $items.Count
    totalRepositoryFiles = $totalFiles
    treeSha = [string]$tree.sha
}
$resultDir = Split-Path -Parent $ResultFile
if (-not (Test-Path -LiteralPath $resultDir)) {
    New-Item -ItemType Directory -Path $resultDir -Force | Out-Null
}
[System.IO.File]::WriteAllText(
    $ResultFile,
    ($result | ConvertTo-Json -Depth 6),
    [System.Text.UTF8Encoding]::new($false)
)

if ($DeleteTokenOnSuccess) {
    Remove-Item -LiteralPath $TokenFile -Force -ErrorAction SilentlyContinue
}

"GITHUB_EVIDENCE_SUCCESS files=$($items.Count) totalFiles=$totalFiles sha=$commitSha url=$($result.commitUrl)"
