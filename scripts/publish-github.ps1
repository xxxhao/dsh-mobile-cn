#Requires -Version 5.1
<#
.SYNOPSIS
    DSH手机版 —— 通过 GitHub REST API 创建仓库并推送当前工作区（首次发布 / 完整同步）。

.DESCRIPTION
    很多国内网络环境无法直连 github.com（git push 超时），但 api.github.com 通常可达。
    本脚本用 GitHub REST API（Git Data API：blobs -> tree -> commit -> ref）把本仓库
    git 已跟踪的文件一次性发布到你的 GitHub 仓库，不依赖 git push。

.PARAMETER Token
    GitHub Personal Access Token（classic 需 repo 权限；fine-grained 需目标账号 Administration: Read and write + Contents: Read and write）。
    不传时读取环境变量 GH_TOKEN / GITHUB_TOKEN。令牌不会被写入文件或日志。

.PARAMETER RepoName
    仓库名，默认 dsh-mobile-cn。

.PARAMETER Private
    创建为私有仓库（默认公开）。

.PARAMETER Description
    仓库简介（默认中文介绍）。

.PARAMETER Message
    本次提交信息（默认见脚本）。

.PARAMETER DryRun
    只检查本地文件并打印将要做的事，不访问网络、不建仓库、不推送。

.EXAMPLE
    $env:GH_TOKEN = 'ghp_xxx'
    powershell -ExecutionPolicy Bypass -File .\scripts\publish-github.ps1
#>
param(
    [string]$Token = '',
    [string]$RepoName = 'dsh-mobile-cn',
    [switch]$Private,
    [string]$Description = 'DSH手机版：给编程小白的 DeepSeek Harness 安卓手机远程访问一键外壳（基于开源 dsh-mobile 0.9.24）。Windows 一键安装、状态面板、脱敏诊断、登录自启、中文新手手册 + 官方 APK 哈希基线。',
    [string]$Message = 'Initial commit: DSH手机版 一键安装外壳 + 运维脚本 + 中文文档',
    [string]$GitExe = 'C:\Program Files\Git\cmd\git.exe',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding -ArgumentList @($false) } catch { }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

function Write-Step([string]$m) { Write-Host ('[步骤] ' + $m) -ForegroundColor Cyan }
function Write-Info([string]$m) { Write-Host ('[信息] ' + $m) }
function Write-Ok([string]$m) { Write-Host ('[完成] ' + $m) -ForegroundColor Green }
function Write-Warn([string]$m) { Write-Host ('[警告] ' + $m) -ForegroundColor Yellow }
function Write-Err([string]$m) { Write-Host ('[错误] ' + $m) -ForegroundColor Red }

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'README.md'))) {
    Write-Err ('找不到仓库根目录（README.md 不存在）：' + $repoRoot)
    exit 1
}
if (-not $Token) {
    $Token = [string]$env:GH_TOKEN
    if (-not $Token) { $Token = [string]$env:GITHUB_TOKEN }
}
if (-not $Token -and -not $DryRun) {
    Write-Err '缺少 GitHub 令牌：请用 -Token 或环境变量 GH_TOKEN 传入（只需一次，之后可在 GitHub 设置里撤销）。'
    exit 1
}

# ---------- 读取要发布的文件列表（git 已跟踪文件；保证与本地提交一致） ----------
$gitForList = $GitExe
if (-not (Test-Path -LiteralPath $gitForList)) { $gitForList = 'git' }
Push-Location $repoRoot
try {
    $raw = & $gitForList ls-files -z 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $raw) {
        Write-Warn 'git ls-files 失败或仓库为空：回退为扫描当前目录（排除 .git/logs/dist/node_modules）。'
        $raw = $null
    }
} finally { Pop-Location }

$files = @()
if ($null -ne $raw) {
    $text = [string]::Join('', $raw)
    $paths = $text -split [char]0 | Where-Object { $_ -and $_.Trim().Length -gt 0 }
    foreach ($p in $paths) {
        $full = Join-Path $repoRoot ($p -replace '/', '\')
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $files += [pscustomobject]@{ Path = ($p -replace '\\', '/'); Full = $full }
        } else {
            Write-Warn ('跳过不存在的已跟踪文件：' + $p)
        }
    }
} else {
    $all = Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Force | Where-Object {
        $rel = $_.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/'
        ($rel -notmatch '^(\.git|logs|dist|node_modules)/') -and ($rel -notmatch '\.log$') -and ($rel -notmatch '^docs/research/tmp-')
    }
    foreach ($f in $all) {
        $files += [pscustomobject]@{ Path = ($f.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/'); Full = $f.FullName }
    }
}
$files = @($files | Sort-Object Path)
if ($files.Count -eq 0) { Write-Err '没有可发布的文件。'; exit 1 }

Write-Step ('本地检查：共 ' + $files.Count + ' 个文件将被发布到 GitHub 仓库 ' + $RepoName)
# 安全自检：确认没有意外把敏感文件纳入发布
$sensitive = @($files | Where-Object { $_.Path -match '(^|/)(\.env|credentials|id_rsa|.*\.pem|.*\.key|devices\.json|setup\.json|pair\.json)$' })
if ($sensitive.Count -gt 0) {
    Write-Err ('发现疑似敏感文件，已中止：' + (($sensitive | ForEach-Object { $_.Path }) -join ', '))
    exit 1
}
if ($DryRun) {
    Write-Info ('[DryRun] 将创建/更新仓库（公开=' + (-not $Private) + '）：' + $RepoName)
    Write-Info ('[DryRun] 提交信息：' + $Message)
    Write-Info ('[DryRun] 文件清单前 8 个：' + (($files | Select-Object -First 8 | ForEach-Object { $_.Path }) -join ', '))
    Write-Info '[DryRun] 不会访问网络、不会创建仓库、不会推送。去掉 -DryRun 并设置 GH_TOKEN 即可正式发布。'
    exit 0
}

# ---------- GitHub REST 调用封装 ----------
$apiBase = 'https://api.github.com'
$headers = @{
    'Authorization' = 'Bearer ' + $Token
    'Accept' = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent' = 'DSH-Shoujiban-Publisher'
}
function Invoke-GH {
    param([string]$Method, [string]$Path, $Body = $null, [switch]$Allow404)
    $uri = $apiBase + $Path
    try {
        if ($null -ne $Body) {
            $json = ConvertTo-Json -InputObject $Body -Depth 12 -Compress
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
            return Invoke-RestMethod -Method $Method -Uri $uri -Headers $headers -Body $bytes -ContentType 'application/json; charset=utf-8' -ErrorAction Stop
        }
        return Invoke-RestMethod -Method $Method -Uri $uri -Headers $headers -ErrorAction Stop
    } catch {
        $resp = $_.Exception.Response
        if ($null -ne $resp) {
            $code = [int]$resp.StatusCode
            if ($Allow404 -and $code -eq 404) { return $null }
            $bodyText = ''
            try {
                $reader = New-Object System.IO.StreamReader($resp.GetResponseStream())
                $bodyText = $reader.ReadToEnd()
                $reader.Close()
            } catch { }
            throw ('GitHub API ' + $code + ' ' + $Method + ' ' + $Path + ' :: ' + $bodyText)
        }
        throw
    }
}

Write-Step '1/7 验证令牌'
$me = Invoke-GH -Method Get -Path '/user'
$login = [string]$me.login
Write-Ok ('令牌属于 GitHub 用户：' + $login)

Write-Step ('2/7 确认仓库 ' + $login + '/' + $RepoName + '（不存在则创建）')
$repoPath = '/repos/' + $login + '/' + $RepoName
$repo = Invoke-GH -Method Get -Path $repoPath -Allow404
if ($null -eq $repo) {
    $newRepo = @{ name = $RepoName; description = $Description; private = [bool]$Private; has_issues = $true; has_wiki = $false; auto_init = $false }
    $repo = Invoke-GH -Method Post -Path '/user/repos' -Body $newRepo
    Write-Ok ('已创建仓库：' + $repo.html_url)
} else {
    Write-Info ('仓库已存在：' + $repo.html_url + '（将追加一次提交）')
}

Write-Step '3/7 上传文件为 blobs'
$treeItems = @()
$idx = 0
foreach ($f in $files) {
    $bytes = [System.IO.File]::ReadAllBytes($f.Full)
    $b64 = [Convert]::ToBase64String($bytes)
    $blob = Invoke-GH -Method Post -Path ($repoPath + '/git/blobs') -Body @{ content = $b64; encoding = 'base64' }
    $treeItems += @{ path = $f.Path; mode = '100644'; type = 'blob'; sha = [string]$blob.sha }
    $idx += 1
    if ($idx % 10 -eq 0 -or $idx -eq $files.Count) { Write-Info ('  已上传 ' + $idx + '/' + $files.Count) }
}

Write-Step '4/7 读取当前分支（若仓库非空）'
$parentSha = $null
$baseTreeSha = $null
$ref = Invoke-GH -Method Get -Path ($repoPath + '/git/ref/heads/main') -Allow404
if ($null -ne $ref) {
    $parentSha = [string]$ref.object.sha
    $parentCommit = Invoke-GH -Method Get -Path ($repoPath + '/git/commits/' + $parentSha)
    $baseTreeSha = [string]$parentCommit.tree.sha
    Write-Info ('main 分支现有提交：' + $parentSha.Substring(0, 7))
} else {
    Write-Info '仓库暂时为空（首次发布）。'
}

Write-Step '5/7 创建 tree'
$treeBody = @{ tree = $treeItems }
if ($baseTreeSha) { $treeBody['base_tree'] = $baseTreeSha }
$tree = Invoke-GH -Method Post -Path ($repoPath + '/git/trees') -Body $treeBody

Write-Step '6/7 创建 commit'
$commitBody = @{ message = $Message; tree = [string]$tree.sha }
if ($parentSha) { $commitBody['parents'] = @($parentSha) }
$commit = Invoke-GH -Method Post -Path ($repoPath + '/git/commits') -Body $commitBody

Write-Step '7/7 更新 main 分支指针'
if ($null -eq $ref) {
    $newRef = Invoke-GH -Method Post -Path ($repoPath + '/git/refs') -Body @{ ref = 'refs/heads/main'; sha = [string]$commit.sha }
} else {
    $newRef = Invoke-GH -Method Patch -Path ($repoPath + '/git/refs/heads/main') -Body @{ sha = [string]$commit.sha; force = $false }
}
# 仓库默认分支 & 主页（新建仓库默认 main，若不一样也校正）
try { [void](Invoke-GH -Method Patch -Path $repoPath -Body @{ default_branch = 'main'; homepage = 'https://github.com/' + $login + '/' + $RepoName + '#readme' }) } catch { Write-Warn '设置默认分支/主页失败（不影响代码推送）。' }
try { [void](Invoke-GH -Method Put -Path ($repoPath + '/topics') -Body @{ names = @('deepseek-harness','dsh','dsh-mobile','android','remote-access','windows','chinese') }) } catch { }

Write-Ok ('发布完成：https://github.com/' + $login + '/' + $RepoName)
Write-Info ('提交：' + [string]$commit.sha + '（' + $files.Count + ' 个文件）')
Write-Info '提示：令牌只用于本次调用，建议完成后到 GitHub 设置中撤销。'
exit 0
