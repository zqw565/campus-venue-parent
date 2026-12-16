param(
    [Parameter(Mandatory = $true)][string]$TokenFile,
    [Parameter(Mandatory = $true)][string]$FileListPath,
    [Parameter(Mandatory = $true)][string]$Message,
    [string]$Repo = "zqw565/campus-venue-parent",
    [string]$BaseBranch = "main",
    [string]$Branch = "feature/yjx144-b-tests",
    [string]$ExpectedAuthor = "yjx144",
    [string]$ResultPath = ""
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$token = (Get-Content -LiteralPath $TokenFile -Raw).Trim()
if ([string]::IsNullOrWhiteSpace($token)) { throw "Token file is empty" }
$headers = @{
    Authorization = "Bearer $token"
    Accept = "application/vnd.github+json"
    "X-GitHub-Api-Version" = "2022-11-28"
    "User-Agent" = "codex-local-assistant"
}
$api = "https://api.github.com/repos/$Repo"

function Invoke-GitHubJson {
    param([string]$Method, [string]$Uri, $Body = $null)
    $params = @{ Uri = $Uri; Method = $Method; Headers = $headers; TimeoutSec = 60 }
    if ($null -ne $Body) {
        $json = $Body | ConvertTo-Json -Depth 10 -Compress
        $params.ContentType = "application/json"
        $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
    }
    return Invoke-RestMethod @params
}

$me = Invoke-GitHubJson -Method Get -Uri "https://api.github.com/user"
if ($me.login -ne $ExpectedAuthor) {
    throw "Token belongs to $($me.login), expected $ExpectedAuthor"
}
$repoInfo = Invoke-GitHubJson -Method Get -Uri $api
if (-not $repoInfo.permissions.push) { throw "Token account has no push permission on $Repo" }

$branchExists = $false
$parentSha = $null
$baseTreeSha = $null
try {
    $existing = Invoke-GitHubJson -Method Get -Uri "$api/git/ref/heads/$Branch"
    if ($existing.object.sha) {
        $branchExists = $true
        $parentSha = $existing.object.sha
        $existingCommit = Invoke-GitHubJson -Method Get -Uri "$api/git/commits/$parentSha"
        $baseTreeSha = $existingCommit.tree.sha
    }
} catch { }
if (-not $branchExists) {
    $base = Invoke-GitHubJson -Method Get -Uri "$api/branches/$BaseBranch"
    $parentSha = $base.commit.sha
    $baseTreeSha = $base.commit.commit.tree.sha
}

$paths = Get-Content -LiteralPath $FileListPath -Encoding UTF8 | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.Trim() }
$entries = New-Object System.Collections.ArrayList
$index = 0
foreach ($path in $paths) {
    if (-not (Test-Path -LiteralPath $path)) { throw "File not found: $path" }
    $index++
    $bytes = [IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $path).Path)
    $blobBody = @{ content = [Convert]::ToBase64String($bytes); encoding = "base64" }
    $blob = Invoke-GitHubJson -Method Post -Uri "$api/git/blobs" -Body $blobBody
    [void]$entries.Add([ordered]@{
        path = ($path -replace "\\", "/")
        mode = "100644"
        type = "blob"
        sha = $blob.sha
    })
    if ($index % 20 -eq 0) { Write-Output "Uploaded blobs: $index / $($paths.Count)" }
    Start-Sleep -Milliseconds 120
}
$treeBody = @{ base_tree = $baseTreeSha; tree = @($entries) }
$newTree = Invoke-GitHubJson -Method Post -Uri "$api/git/trees" -Body $treeBody

$authorIdentity = @{
    name = $me.login
    email = "$($me.id)+$($me.login)@users.noreply.github.com"
    date = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
}
$commitBody = @{
    message = $Message
    tree = $newTree.sha
    parents = @($parentSha)
    author = $authorIdentity
    committer = $authorIdentity
}
$commit = Invoke-GitHubJson -Method Post -Uri "$api/git/commits" -Body $commitBody
if ($branchExists) {
    $refBody = @{ sha = $commit.sha; force = $false }
    $null = Invoke-GitHubJson -Method Patch -Uri "$api/git/refs/heads/$Branch" -Body $refBody
} else {
    $refBody = @{ ref = "refs/heads/$Branch"; sha = $commit.sha }
    $null = Invoke-GitHubJson -Method Post -Uri "$api/git/refs" -Body $refBody
}

$result = [ordered]@{
    repository = $Repo
    branch = $Branch
    baseBranch = $BaseBranch
    parentSha = $parentSha
    commitSha = $commit.sha
    commitUrl = "https://github.com/$Repo/commit/$($commit.sha)"
    author = $me.login
    authorId = $me.id
    fileCount = $paths.Count
    message = $Message
    committedAt = $authorIdentity.date
}
if (-not [string]::IsNullOrWhiteSpace($ResultPath)) {
    $resultDir = Split-Path -Parent $ResultPath
    if ($resultDir -and -not (Test-Path -LiteralPath $resultDir)) {
        New-Item -ItemType Directory -Path $resultDir -Force | Out-Null
    }
    [IO.File]::WriteAllText($ResultPath, ($result | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
}
Write-Output ($result | ConvertTo-Json -Depth 6)
