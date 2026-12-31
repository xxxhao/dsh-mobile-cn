# DSH手机版 - 注册/移除开机自启
# 方案: 优先尝试 Windows 计划任务（当前用户登录时触发，普通权限，不弹 UAC）；
#       若 schtasks 创建失败（系统拒绝/无权限），自动降级为当前用户『启动』文件夹快捷方式（无需管理员）。
# 任务名/快捷方式名: DSHMobileCN-Autostart
param(
    [switch]$Remove,
    [switch]$DryRun
)
$ErrorActionPreference = 'Continue'
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
} catch { }

$TaskName = 'DSHMobileCN-Autostart'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ScriptsDir = Join-Path $RepoRoot 'scripts'
$Watchdog = Join-Path $ScriptsDir 'watchdog.ps1'
$StopFlag = Join-Path $env:LOCALAPPDATA 'DSH手机版\stop-watchdog.flag'
$Startup = [Environment]::GetFolderPath('Startup')
$LnkName = 'DSHMobileCN-Autostart.lnk'
if ([string]::IsNullOrWhiteSpace($Startup)) { $LnkPath = '' } else { $LnkPath = Join-Path $Startup $LnkName }
$PsExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $PsExe)) { $PsExe = 'powershell.exe' }
$ShortcutArgs = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Watchdog + '"'
$ShortcutDesc = 'DSH手机版后台守护（登录时自动启动）'

# schtasks 将 /TR 的内容作为要执行的命令行保存。
# 该命令行里需要保留 watchdog.ps1 路径两侧的双引号（路径可能含空格/中文）。
# PowerShell 5.1 对外部程序参数中内嵌双引号的转义方式是在其前面加反斜杠（\"）。
$TaskActionDisplay = 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Watchdog + '"'
$TaskActionArg = 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"' + $Watchdog + '\"'

function Test-TaskExists {
    try {
        & schtasks.exe /Query /TN $TaskName 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
        return $false
    } catch { return $false }
}

function Test-SafeLnkPath {
    try {
        if ([string]::IsNullOrWhiteSpace($Startup) -or [string]::IsNullOrWhiteSpace($LnkPath)) { return $false }
        $full = [System.IO.Path]::GetFullPath($LnkPath).TrimEnd('\')
        $expected = [System.IO.Path]::GetFullPath((Join-Path $Startup $LnkName)).TrimEnd('\')
        $root = [System.IO.Path]::GetFullPath($Startup).TrimEnd('\')
        if (-not ($full -ieq $expected)) { return $false }
        return $full.StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)
    } catch { return $false }
}

function New-StartupShortcut {
    if (-not (Test-SafeLnkPath)) { throw ('启动文件夹路径校验失败: ' + $LnkPath) }
    if (-not (Test-Path -LiteralPath $Startup)) { New-Item -ItemType Directory -Path $Startup -Force -ErrorAction Stop | Out-Null }
    $shell = $null
    $sc = $null
    try {
        $shell = New-Object -ComObject WScript.Shell -ErrorAction Stop
        $sc = $shell.CreateShortcut($LnkPath)
        $sc.TargetPath = $PsExe
        $sc.Arguments = $ShortcutArgs
        $sc.WorkingDirectory = $ScriptsDir
        $sc.WindowStyle = 7
        $sc.Description = $ShortcutDesc
        $sc.Save()
    } finally {
        if ($null -ne $sc) { try { [void][System.Runtime.InteropServices.Marshal]::FinalReleaseComObject($sc) } catch { } }
        if ($null -ne $shell) { try { [void][System.Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) } catch { } }
    }
    if (-not (Test-Path -LiteralPath $LnkPath)) { throw '快捷方式保存后未找到文件' }
    $fi = Get-Item -LiteralPath $LnkPath
    if ($fi.Length -le 0) { throw '快捷方式文件为空' }
}

# ---------- -Remove: 同时清理计划任务与启动快捷方式 ----------
if ($Remove) {
    if ($DryRun) {
        Write-Output '（DryRun）只打印将执行的操作，不做任何修改。'
        Write-Output ('将删除计划任务（如果存在）: schtasks.exe /Delete /TN "' + $TaskName + '" /F')
        Write-Output ('将删除启动快捷方式（如果存在）: ' + $LnkPath)
        exit 0
    }
    $hadError = $false
    if (Test-TaskExists) {
        $out = @(& schtasks.exe /Delete /TN $TaskName /F 2>&1)
        $code = $LASTEXITCODE
        foreach ($l in $out) { Write-Output ('  ' + [string]$l) }
        if ($code -eq 0) { Write-Output ('已删除计划任务: ' + $TaskName) }
        else { Write-Output ('警告: 删除计划任务失败（退出码 ' + [string]$code + '）: ' + $TaskName); $hadError = $true }
    } else {
        Write-Output ('计划任务未注册，跳过: ' + $TaskName)
    }
    if ((-not [string]::IsNullOrWhiteSpace($LnkPath)) -and (Test-Path -LiteralPath $LnkPath)) {
        if (-not (Test-SafeLnkPath)) {
            Write-Output ('安全校验失败：快捷方式不在当前用户启动文件夹下，未删除: ' + $LnkPath)
            $hadError = $true
        } else {
            try {
                Remove-Item -LiteralPath $LnkPath -Force -ErrorAction Stop
                Write-Output ('已删除启动快捷方式: ' + $LnkPath)
            } catch {
                Write-Output ('警告: 删除启动快捷方式失败: ' + $_.Exception.Message)
                $hadError = $true
            }
        }
    } else {
        Write-Output ('启动快捷方式不存在，跳过: ' + $LnkPath)
    }
    if ($hadError) { exit 1 } else { exit 0 }
}

if (-not (Test-Path -LiteralPath $Watchdog)) {
    Write-Output ('找不到守护脚本: ' + $Watchdog)
    Write-Output '请确认脚本位于项目的 scripts 目录下。'
    exit 1
}

if ($DryRun) {
    Write-Output '（DryRun）只打印将执行的操作，不做任何修改。'
    Write-Output '注册策略: 先尝试创建计划任务；如果 schtasks 失败（非零退出），自动降级为启动文件夹快捷方式。'
    Write-Output ''
    Write-Output '步骤 1（优先，计划任务）:'
    Write-Output ('  清除残留的停止标记（如果存在）: ' + $StopFlag)
    Write-Output ('  schtasks.exe /Create /TN "' + $TaskName + '" /TR "' + $TaskActionDisplay + '" /SC ONLOGON /RL LIMITED /F')
    Write-Output '  （当前用户登录时触发，普通权限 LIMITED，不弹 UAC；/TR 内嵌双引号实际传参时转义为 \"）'
    Write-Output ''
    Write-Output '步骤 2（仅当计划任务创建失败时，自动执行降级方案）:'
    Write-Output ('  创建启动快捷方式: ' + $LnkPath)
    Write-Output ('  目标: ' + $PsExe)
    Write-Output ('  参数: ' + $ShortcutArgs)
    Write-Output ('  起始位置: ' + $ScriptsDir)
    Write-Output ('  窗口样式: 最小化（7）；说明: ' + $ShortcutDesc)
    Write-Output '  （当前用户启动文件夹不需要管理员权限）'
    if (Test-Path -LiteralPath $StopFlag) {
        Write-Output ('  将清除残留的停止标记: ' + $StopFlag)
    } else {
        Write-Output '  没有残留的停止标记'
    }
    exit 0
}

# 清除上次卸载留下的停止标记，否则守护进程一启动就会退出
if (Test-Path -LiteralPath $StopFlag) {
    try {
        Remove-Item -LiteralPath $StopFlag -Force -ErrorAction Stop
        Write-Output ('已清除残留的停止标记: ' + $StopFlag)
    } catch {
        Write-Output ('警告: 无法清除残留的停止标记（守护进程启动后会立即退出）: ' + $_.Exception.Message)
    }
}

# ---------- 步骤 1: 优先尝试计划任务 ----------
$taskOut = @()
$taskCode = 1
try {
    $taskOut = @(& schtasks.exe /Create /TN $TaskName /TR $TaskActionArg /SC ONLOGON /RL LIMITED /F 2>&1)
    $taskCode = $LASTEXITCODE
} catch {
    $taskCode = 1
    $taskOut = @([string]$_.Exception.Message)
}
foreach ($l in $taskOut) { Write-Output ('  ' + [string]$l) }
if ($taskCode -eq 0) {
    Write-Output ''
    Write-Output ('已注册计划任务: ' + $TaskName)
    if ((Test-SafeLnkPath) -and (Test-Path -LiteralPath $LnkPath)) {
        try {
            Remove-Item -LiteralPath $LnkPath -Force -ErrorAction Stop
            Write-Output ('已移除旧的启动快捷方式（改用计划任务）: ' + $LnkPath)
        } catch {
            Write-Output ('提示: 旧启动快捷方式未能移除（不影响使用，守护本身防重复）: ' + $_.Exception.Message)
        }
    }
    Write-Output '下次登录 Windows 时会自动在后台运行守护脚本（不弹窗口）。'
    Write-Output ('如需立即生效，可手动运行: powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Watchdog + '"')
    Write-Output ('要取消开机自启，请运行: powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Remove')
    exit 0
}

# ---------- 步骤 2: 计划任务失败 -> 自动降级为启动文件夹快捷方式 ----------
Write-Output ''
Write-Output ('计划任务创建失败（退出码 ' + [string]$taskCode + '，普通用户可能没有创建登录任务的权限），自动改用启动文件夹快捷方式...')
try {
    New-StartupShortcut
    Write-Output ('已通过启动文件夹快捷方式注册（无需管理员）: ' + $LnkPath)
    Write-Output ('登录当前用户时会自动在后台运行守护脚本；快捷方式目标: ' + $PsExe)
    Write-Output ('如需立即生效，可手动运行: powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $Watchdog + '"')
    Write-Output ('要取消开机自启，请运行: powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Remove')
    exit 0
} catch {
    Write-Output ''
    Write-Output ('创建启动文件夹快捷方式也失败了: ' + $_.Exception.Message)
    Write-Output '请检查当前用户启动文件夹是否可写，或稍后重试。'
    exit 1
}