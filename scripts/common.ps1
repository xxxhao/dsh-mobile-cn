# DSH手机版 - 公共函数库（被 install.ps1 / scripts\download-apk.ps1 点源使用）
# 用法：在 install.ps1 中 . (Join-Path $PSScriptRoot 'scripts\common.ps1')；在 scripts 目录内 . (Join-Path $PSScriptRoot 'common.ps1')
# 本文件只定义函数和变量，不修改任何文件或系统设置；编码：UTF-8 带 BOM（Windows PowerShell 5.1 需要）。
#
# 提供的函数（路径 / 函数名）：
#   Get-DshInstallDir   查找 DSH 桌面版安装目录：依次检查 %DSH_INSTALL_DIR%（可选，环境变量覆盖）、
#                       %LOCALAPPDATA%\Programs\DeepSeek Harness、%ProgramFiles%\DeepSeek Harness；
#                       目录内必须同时存在 "DeepSeek Harness.exe" 与 resources\runtime\cli\bin\dsh.cmd；
#                       找到返回目录路径（字符串），找不到返回 $null。
#   Get-DshExePath      返回 DSH 主程序路径：<安装目录>\DeepSeek Harness.exe；找不到返回 $null。
#   Get-DshCliPath      返回 DSH 自带 CLI 路径：<安装目录>\resources\runtime\cli\bin\dsh.cmd；找不到返回 $null。
#   Get-DshVersion      返回 DSH 版本字符串：先运行 dsh.cmd --version 取第一行（例如 0.4.0-rc.2）；
#                       失败则读 <安装目录>\resources\runtime\primary-runtime\runtime.json 的 desktopVersion；
#                       都失败返回 $null。
#   Get-ProfileDir      返回 profile 目录：%USERPROFILE%\.dsh\profiles\desktop（只算路径，不检查是否存在）。
#   Test-DshRunning     按可执行文件完整路径匹配（不按进程名猜测），返回 $true / $false；可传 -ExePath 覆盖。
#   Compare-DshVersion  比较两个版本号（-Version 对比 -Reference）：更高返回 1，相等返回 0，更低返回 -1。
#                       按数字段比较（0.9.24 > 0.9.9）；预发布后缀（如 -rc.1）视为低于同核心版本。
#   Write-Info / Write-Ok / Write-Warn / Write-Err / Write-Step
#                       彩色中文输出（青 / 绿 / 黄 / 红 / 洋红）；在输出被重定向、无控制台或设置 NO_COLOR 时自动退化为纯文本。
#
# 示例：
#   $dir = Get-DshInstallDir
#   $ver = Get-DshVersion
#   if ((Compare-DshVersion -Version $installed -Reference '0.9.23') -ge 0) { Write-Ok '版本够新' }

$script:DshColorEnabled = $true
if ($env:NO_COLOR) { $script:DshColorEnabled = $false }
try {
    if ([Console]::IsOutputRedirected) { $script:DshColorEnabled = $false }
} catch { }

function Write-DshColoredLine {
    param(
        [string]$Tag = '',
        [string]$Color = 'Gray',
        [string]$Message = ''
    )
    $line = $Tag + ' ' + $Message
    if ($script:DshColorEnabled) {
        Write-Host $line -ForegroundColor $Color
    } else {
        Write-Host $line
    }
}

function Write-Info {
    param([string]$Message = '')
    Write-DshColoredLine -Tag '[信息]' -Color 'Cyan' -Message $Message
}

function Write-Ok {
    param([string]$Message = '')
    Write-DshColoredLine -Tag '[完成]' -Color 'Green' -Message $Message
}

function Write-Warn {
    param([string]$Message = '')
    Write-DshColoredLine -Tag '[警告]' -Color 'Yellow' -Message $Message
}

function Write-Err {
    param([string]$Message = '')
    Write-DshColoredLine -Tag '[错误]' -Color 'Red' -Message $Message
}

function Write-Step {
    param([string]$Message = '')
    Write-DshColoredLine -Tag '[步骤]' -Color 'Magenta' -Message $Message
}

function Get-DshInstallDir {
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:DSH_INSTALL_DIR)) { $candidates += $env:DSH_INSTALL_DIR }
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness') }
    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) { $candidates += (Join-Path $env:ProgramFiles 'DeepSeek Harness') }
    foreach ($dir in $candidates) {
        $exe = Join-Path $dir 'DeepSeek Harness.exe'
        $cli = Join-Path $dir 'resources\runtime\cli\bin\dsh.cmd'
        if ((Test-Path -LiteralPath $exe -PathType Leaf) -and (Test-Path -LiteralPath $cli -PathType Leaf)) {
            return $dir
        }
    }
    return $null
}

function Get-DshExePath {
    $dir = Get-DshInstallDir
    if ($null -eq $dir) { return $null }
    return (Join-Path $dir 'DeepSeek Harness.exe')
}

function Get-DshCliPath {
    $dir = Get-DshInstallDir
    if ($null -eq $dir) { return $null }
    return (Join-Path $dir 'resources\runtime\cli\bin\dsh.cmd')
}

function Get-DshVersion {
    $cli = Get-DshCliPath
    if ($null -ne $cli) {
        try {
            $out = & $cli --version 2>$null | Out-String
            if (-not [string]::IsNullOrWhiteSpace($out)) {
                $lines = $out -split '\r?\n'
                foreach ($line in $lines) {
                    $t = $line.Trim()
                    if ($t.Length -eq 0) { continue }
                    if ($t -match '^\d+\.\d+\.\d+') { return $t }
                }
            }
        } catch { }
    }
    $dir = Get-DshInstallDir
    if ($null -ne $dir) {
        $rt = Join-Path $dir 'resources\runtime\primary-runtime\runtime.json'
        if (Test-Path -LiteralPath $rt -PathType Leaf) {
            try {
                $raw = [System.IO.File]::ReadAllText($rt, [System.Text.Encoding]::UTF8)
                $json = ConvertFrom-Json -InputObject $raw
                if ($null -ne $json -and $json.desktopVersion) { return [string]$json.desktopVersion }
            } catch { }
        }
    }
    return $null
}

function Get-ProfileDir {
    return (Join-Path $env:USERPROFILE '.dsh\profiles\desktop')
}

function Test-DshRunning {
    param([string]$ExePath = '')
    if ([string]::IsNullOrWhiteSpace($ExePath)) { $ExePath = Get-DshExePath }
    if ([string]::IsNullOrWhiteSpace($ExePath)) { return $false }
    $list = @()
    try {
        $list = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -eq 'DeepSeek Harness' })
    } catch { $list = @() }
    foreach ($p in $list) {
        try {
            $path = $p.Path
            if ($path -and ($path -ieq $ExePath)) { return $true }
        } catch { }
    }
    return $false
}

function ConvertTo-DshVersionParts {
    param([string]$Text = '')
    $t = $Text.Trim()
    $pre = ''
    $plus = $t.IndexOf('+')
    if ($plus -ge 0) { $t = $t.Substring(0, $plus) }
    $dash = $t.IndexOf('-')
    if ($dash -ge 0) {
        $pre = $t.Substring($dash + 1)
        $t = $t.Substring(0, $dash)
    }
    $nums = @()
    foreach ($x in $t.Split('.')) {
        $n = [int64]0
        [void][int64]::TryParse($x, [ref]$n)
        $nums += $n
    }
    return @{ Core = $nums; Pre = $pre }
}

function Compare-DshVersion {
    param(
        [string]$Version = '',
        [string]$Reference = ''
    )
    $pa = ConvertTo-DshVersionParts -Text $Version
    $pb = ConvertTo-DshVersionParts -Text $Reference
    $max = [Math]::Max($pa.Core.Count, $pb.Core.Count)
    for ($i = 0; $i -lt $max; $i++) {
        $x = [int64]0
        $y = [int64]0
        if ($i -lt $pa.Core.Count) { $x = $pa.Core[$i] }
        if ($i -lt $pb.Core.Count) { $y = $pb.Core[$i] }
        if ($x -lt $y) { return -1 }
        if ($x -gt $y) { return 1 }
    }
    if ($pa.Pre.Length -eq 0 -and $pb.Pre.Length -gt 0) { return 1 }
    if ($pa.Pre.Length -gt 0 -and $pb.Pre.Length -eq 0) { return -1 }
    if ($pa.Pre.Length -gt 0 -and $pb.Pre.Length -gt 0) {
        $c = [string]::Compare($pa.Pre, $pb.Pre, [System.StringComparison]::OrdinalIgnoreCase)
        if ($c -lt 0) { return -1 }
        if ($c -gt 0) { return 1 }
    }
    return 0
}
