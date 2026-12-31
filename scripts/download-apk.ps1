# DSH手机版 - 下载上游安卓 APK 并校验 SHA-256
# 上游：saya-ch/dsh-mobile（Apache-2.0），固定版本 0.8.17。
#
# 用法（Windows PowerShell 5.1）：
#   .\scripts\download-apk.ps1                       默认下载 iroh 完整版（约 31.6 MB）
#   .\scripts\download-apk.ps1 -Variant compat       下载兼容版（约 3.3 MB）
#   .\scripts\download-apk.ps1 -OutDir "D:\某个目录"  指定保存目录
#   .\scripts\download-apk.ps1 -DryRun               演练：只打印下载地址 / 保存位置 / 校验状态，不联网、不写文件
#
# 参数：
#   -Variant   iroh（完整版，默认）| compat（兼容版）
#   -OutDir    保存目录，默认 $env:USERPROFILE\Downloads\DSH手机版
#   -DryRun    只演练，不下载、不写任何文件
#
# 校验规则（仓库根目录 apk-sha256.txt，格式：<variant> <sha256> <filename>，一行一条，# 开头为注释）：
#   - 文件中存在该变体的哈希，且与实际下载文件的 SHA-256 一致 → 校验通过，APK 保留在 -OutDir。
#   - 文件中存在该变体的哈希，但两者不一致 → 报错、删除本次下载的临时文件、退出码 1。
#   - 文件中不存在该变体（或文件不存在）→ 提示"未能验证哈希，已记录本次哈希"：
#       文件保留在 -OutDir，并把本次算出的哈希写入同目录的 <APK 文件名>.sha256，同时在屏幕上打印可加入 apk-sha256.txt 的行。
#
# 退出码：0 成功；1 失败（网络 / 下载 / 校验 / 写入失败）。
# 编码：UTF-8 带 BOM（Windows PowerShell 5.1 需要）。只写入 -OutDir 目录内本脚本下载的文件与 .sha256 记录。

[CmdletBinding()]
param(
    [ValidateSet('iroh', 'compat')]
    [string]$Variant = 'iroh',
    [string]$OutDir = (Join-Path $env:USERPROFILE 'Downloads\DSH手机版'),
    [switch]$DryRun
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'Continue'

. (Join-Path $PSScriptRoot 'common.ps1')

$RepoRoot = Split-Path -Parent $PSScriptRoot
$HashFileName = 'apk-sha256.txt'
$HashFilePath = Join-Path $RepoRoot $HashFileName

# 上游固定版本 0.8.17 的两个 APK（与 docs\架构决策.md 一致）
$ApkInfo = @{
    'iroh' = @{
        Label = 'iroh 完整版（Android 10+，64 位；含 iroh 组件，约 31.6 MB）'
        FileName = 'dsh-mobile-android-v0.8.17-iroh.apk'
        Url = 'https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17-iroh.apk'
    }
    'compat' = @{
        Label = '兼容版（约 3.3 MB，不含 iroh 组件，仅适用于不支持 iroh 的设备）'
        FileName = 'dsh-mobile-android-v0.8.17.apk'
        Url = 'https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17.apk'
    }
}

function Get-ExpectedApkHash {
    param(
        [string]$HashFile = '',
        [string]$VariantName = ''
    )
    if (-not (Test-Path -LiteralPath $HashFile -PathType Leaf)) { return $null }
    try {
        $lines = [System.IO.File]::ReadAllLines($HashFile, [System.Text.Encoding]::UTF8)
    } catch {
        return $null
    }
    foreach ($line in $lines) {
        $t = $line.Trim()
        if ($t.Length -eq 0) { continue }
        if ($t.StartsWith('#')) { continue }
        $parts = $t -split '\s+'
        if ($parts.Count -ge 2 -and $parts[0].Trim().ToLowerInvariant() -eq $VariantName.ToLowerInvariant()) {
            $hash = $parts[1].Trim().ToLowerInvariant()
            if ($hash -match '^[0-9a-f]{64}$') { return $hash }
        }
    }
    return $null
}

$info = $ApkInfo[$Variant]
$fileName = [string]$info.FileName
$url = [string]$info.Url
$destPath = Join-Path $OutDir $fileName
$partPath = $destPath + '.part'
$sidecarPath = $destPath + '.sha256'

Write-Host ''
Write-Host '------------------------------------------------------------'
Write-Host ('  DSH手机版 · 下载安卓 APK（上游 dsh-mobile 0.8.17，' + $Variant + '）')
Write-Host '------------------------------------------------------------'
Write-Info ('变体：' + [string]$info.Label)
Write-Info ('下载地址：' + $url)
Write-Info ('保存位置：' + $destPath)

$expectedHash = Get-ExpectedApkHash -HashFile $HashFilePath -VariantName $Variant

if ($DryRun) {
    Write-Step '[DryRun] 演练模式：只显示计划，不联网、不下载、不写入任何文件。'
    if ($null -ne $expectedHash) {
        Write-Info ('校验文件中的预期 SHA-256：' + $expectedHash)
        Write-Info '正式下载后将比对哈希：一致则通过；不一致则报错并删除临时文件。'
    } else {
        Write-Warn ('仓库的 ' + $HashFileName + ' 中没有 ' + $Variant + ' 的有效哈希记录。')
        Write-Info '正式下载后：会提示"未能验证哈希，已记录本次哈希"，APK 保留在保存位置，并写出 .sha256 记录文件。'
    }
    Write-Info ('[DryRun] 将下载：' + $url)
    Write-Info ('[DryRun] 并保存为：' + $destPath)
    Write-Info '[DryRun] 若 Invoke-WebRequest 失败，会尝试 curl.exe 兜底；都失败则给出中文错误并以退出码 1 结束。'
    exit 0
}

# 1) 准备保存目录
if (-not (Test-Path -LiteralPath $OutDir -PathType Container)) {
    try {
        [void](New-Item -ItemType Directory -Path $OutDir -Force -ErrorAction Stop)
    } catch {
        Write-Err ('无法创建保存目录：' + $OutDir + '；原因：' + $_.Exception.Message)
        exit 1
    }
}
if (Test-Path -LiteralPath $partPath -PathType Leaf) {
    try { Remove-Item -LiteralPath $partPath -Force -ErrorAction SilentlyContinue } catch { }
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$downloaded = $false
$lastError = ''

# 2) 首选：Invoke-WebRequest -UseBasicParsing（PowerShell 5.1 必须加 -UseBasicParsing）
Write-Info '开始下载（首选 Invoke-WebRequest，带进度条，请稍候）……'
try {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
    Invoke-WebRequest -Uri $url -OutFile $partPath -UseBasicParsing -ErrorAction Stop
    if ((Test-Path -LiteralPath $partPath -PathType Leaf) -and ((Get-Item -LiteralPath $partPath).Length -gt 0)) {
        $downloaded = $true
    } else {
        $lastError = 'Invoke-WebRequest 结束但没有得到文件'
    }
} catch {
    $lastError = $_.Exception.Message
    Write-Warn ('Invoke-WebRequest 下载失败：' + $lastError)
}

# 3) 兜底：系统自带 curl.exe -L
if (-not $downloaded) {
    $curlCmd = $null
    try { $curlCmd = Get-Command -Name 'curl.exe' -ErrorAction SilentlyContinue } catch { $curlCmd = $null }
    if ($null -ne $curlCmd) {
        Write-Info '改用系统自带的 curl.exe 重试下载（带进度条）……'
        try {
            if (Test-Path -LiteralPath $partPath -PathType Leaf) { Remove-Item -LiteralPath $partPath -Force -ErrorAction SilentlyContinue }
            & curl.exe -L --fail --retry 3 --retry-delay 2 --connect-timeout 20 --progress-bar -o $partPath $url
            $curlExit = $LASTEXITCODE
            if ($curlExit -eq 0 -and (Test-Path -LiteralPath $partPath -PathType Leaf) -and ((Get-Item -LiteralPath $partPath).Length -gt 0)) {
                $downloaded = $true
            } else {
                if ($curlExit -ne 0) { $lastError = 'curl.exe 退出码 ' + $curlExit } else { $lastError = 'curl.exe 结束但没有得到文件' }
            }
        } catch {
            $lastError = $_.Exception.Message
        }
    } else {
        if ($lastError.Length -eq 0) { $lastError = '系统里没有 curl.exe' }
    }
}
$sw.Stop()

if (-not $downloaded) {
    if (Test-Path -LiteralPath $partPath -PathType Leaf) { Remove-Item -LiteralPath $partPath -Force -ErrorAction SilentlyContinue }
    Write-Host ''
    Write-Err ('APK 下载失败：' + $lastError)
    Write-Err '可能原因与建议：'
    Write-Info ('  1) 网络连不上 GitHub（国内直连 GitHub 下载链接经常超时 / 被重置）。可尝试用浏览器手动打开：' + $url)
    Write-Info ('     下载完成后，把 APK 文件放到这个文件夹：' + $OutDir + '（文件名保持不变），再重新运行安装。')
    Write-Info '  2) 如果你有代理软件，可在运行前先在本窗口设置代理环境变量，例如：$env:HTTPS_PROXY="http://127.0.0.1:7890"（端口按你的代理软件改），然后再运行。'
    Write-Info '  3) 检查电脑时间和网络是否正常，稍等一会儿再试。'
    exit 1
}

$fileSize = (Get-Item -LiteralPath $partPath).Length
$fileMB = [Math]::Round($fileSize / 1MB, 2)
$seconds = [Math]::Round($sw.Elapsed.TotalSeconds, 1)
Write-Ok ('下载完成：' + $fileMB + ' MB，用时 ' + $seconds + ' 秒')

$actualHash = ''
try {
    $actualHash = (Get-FileHash -LiteralPath $partPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
} catch {
    Write-Err ('计算文件 SHA-256 失败：' + $_.Exception.Message + '；已删除临时文件。')
    if (Test-Path -LiteralPath $partPath -PathType Leaf) { Remove-Item -LiteralPath $partPath -Force -ErrorAction SilentlyContinue }
    exit 1
}
Write-Info ('本次下载文件的 SHA-256：' + $actualHash)

if ($null -ne $expectedHash) {
    if ($actualHash -ne $expectedHash) {
        if (Test-Path -LiteralPath $partPath -PathType Leaf) { Remove-Item -LiteralPath $partPath -Force -ErrorAction SilentlyContinue }
        Write-Err 'SHA-256 校验失败！下载的文件与预期不一致，为安全起见已删除本次下载的临时文件，没有覆盖保存位置。'
        Write-Info ('  预期（' + $HashFileName + '）：' + $expectedHash)
        Write-Info ('  实际（本次下载）      ：' + $actualHash)
        Write-Err '可能原因：下载不完整 / 被网络劫持 / 被代理篡改，或上游重新发布了文件。请稍后重试；如仍失败请把本输出发给开发者。'
        exit 1
    }
    Write-Ok ('SHA-256 校验通过（与 ' + $HashFileName + ' 一致）。')
}

try {
    Move-Item -LiteralPath $partPath -Destination $destPath -Force -ErrorAction Stop
} catch {
    Write-Err ('无法把下载好的 APK 移动到保存位置：' + $destPath + '；原因：' + $_.Exception.Message + '（临时文件在 ' + $partPath + '）')
    exit 1
}

if ($null -eq $expectedHash) {
    $sidecarLine = $actualHash + '  ' + $fileName
    try {
        $utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
        [System.IO.File]::WriteAllText($sidecarPath, ($sidecarLine + [Environment]::NewLine), $utf8NoBom)
    } catch {
        Write-Warn ('写出 .sha256 记录文件失败（不影响 APK 使用）：' + $_.Exception.Message)
    }
    Write-Warn ('未能验证哈希，已记录本次哈希：' + $actualHash)
    Write-Info ('已记录到：' + $sidecarPath)
    Write-Info ('如需把哈希固定到仓库校验文件，可把下面这一行追加到 ' + $HashFilePath + ' ：')
    Write-Info ('  ' + $Variant + ' ' + $actualHash + ' ' + $fileName)
}

Write-Ok ('APK 已保存：' + $destPath)
Write-Info '提示：APK 来自上游官方 Release；不要安装来源不明的同名文件。'
exit 0
