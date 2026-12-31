# DSH手机版 - 卸载脚本
# 默认只处理我们自己创建的东西：开机自启（计划任务/启动文件夹快捷方式）+ 守护进程停止标记。
# -RemovePlugin 才卸载 dsh-mobile 插件；-PurgeData 才备份并删除数据。
param(
    [switch]$RemovePlugin,
    [switch]$PurgeData,
    [switch]$DryRun,
    [switch]$Force
)
$ErrorActionPreference = 'Continue'
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
} catch { }

$TaskName = 'DSHMobileCN-Autostart'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$BackupsRoot = Join-Path $RepoRoot 'backups'
$ProfileDir = Join-Path $env:USERPROFILE '.dsh\profiles\desktop'
$ProfilePkg = Join-Path $ProfileDir 'package.json'
$DataRoot = Join-Path $env:LOCALAPPDATA 'DSH手机版'
$StopFlag = Join-Path $DataRoot 'stop-watchdog.flag'
$MobileDir = Join-Path $env:USERPROFILE '.dsh\mobile-access'
$DshCmd = Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness\resources\runtime\cli\bin\dsh.cmd'
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

# 安全校验用的预期路径（从环境变量重新拼出，避免任何误删）
$ExpectedProfilePkg = Join-Path $env:USERPROFILE '.dsh\profiles\desktop\package.json'
$ExpectedMobileDir = Join-Path $env:USERPROFILE '.dsh\mobile-access'
$ExpectedDataRoot = Join-Path $env:LOCALAPPDATA 'DSH手机版'
$ExpectedStopFlag = Join-Path $ExpectedDataRoot 'stop-watchdog.flag'
$Startup = [Environment]::GetFolderPath('Startup')
$LnkName = 'DSHMobileCN-Autostart.lnk'
$LnkPath = ''
$ExpectedLnk = ''
if (-not [string]::IsNullOrWhiteSpace($Startup)) {
    $LnkPath = Join-Path $Startup $LnkName
    $ExpectedLnk = Join-Path $Startup $LnkName
}

function Test-SamePath {
    param([string]$Path, [string]$Expected)
    try {
        $a = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
        $b = [System.IO.Path]::GetFullPath($Expected).TrimEnd('\')
        return ($a -ieq $b)
    } catch { return $false }
}

function Test-UnderRoot {
    param([string]$Path, [string]$Root)
    try {
        $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
        $rootFull = [System.IO.Path]::GetFullPath($Root).TrimEnd('\')
        if ($full -ieq $rootFull) { return $true }
        return $full.StartsWith($rootFull + '\', [System.StringComparison]::OrdinalIgnoreCase)
    } catch { return $false }
}

function Test-WatchdogRunning {
    param([string]$Name)
    $m = $null
    try {
        $m = New-Object System.Threading.Mutex -ArgumentList @($false, $Name)
        $acquired = $false
        try { $acquired = $m.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $acquired = $true }
        if ($acquired) { try { $m.ReleaseMutex() } catch { } }
        # 能拿到互斥体说明当前没有守护进程持有它
        return (-not $acquired)
    } catch {
        return $false
    } finally {
        if ($null -ne $m) { try { $m.Dispose() } catch { } }
    }
}

Write-Output '=============================='
Write-Output '  DSH手机版 卸载脚本'
Write-Output '=============================='
if ($DryRun) { Write-Output '模式: DryRun（只打印，不做任何修改）' } else { Write-Output '模式: 实际执行' }
Write-Output ''
Write-Output '将执行的操作:'
Write-Output ('  1. 如果存在则删除开机自启：计划任务 ' + $TaskName + '；启动快捷方式 ' + $LnkPath)
Write-Output ('  2. 创建停止标记，让后台守护进程退出: ' + $StopFlag)
if ($RemovePlugin) {
    Write-Output '  3. 备份 profile package.json，然后调用 DSH 卸载 dsh-mobile 插件'
    Write-Output '     （需要 DSH 的命令行 dsh.cmd；插件未安装时该步可能提示失败，不影响还原）'
}
if ($PurgeData) {
    Write-Output '  4. 先备份，再删除 mobile-access 与 %LOCALAPPDATA%\DSH手机版 两个数据目录'
    Write-Output ('     备份位置: ' + (Join-Path $BackupsRoot ('purge-' + $Timestamp)))
}
Write-Output ''

# ---------- 路径安全校验 ----------
$pathOk = $true
if (-not (Test-SamePath -Path $DataRoot -Expected $ExpectedDataRoot)) { Write-Output ('安全校验失败：数据目录不是预期路径: ' + $DataRoot); $pathOk = $false }
if (-not (Test-SamePath -Path $StopFlag -Expected $ExpectedStopFlag)) { Write-Output ('安全校验失败：停止标记不是预期路径: ' + $StopFlag); $pathOk = $false }
if ($RemovePlugin -and (-not (Test-SamePath -Path $ProfilePkg -Expected $ExpectedProfilePkg))) { Write-Output ('安全校验失败：profile package.json 不是预期路径: ' + $ProfilePkg); $pathOk = $false }
if ($PurgeData -and (-not (Test-SamePath -Path $MobileDir -Expected $ExpectedMobileDir))) { Write-Output ('安全校验失败：mobile-access 不是预期路径: ' + $MobileDir); $pathOk = $false }
if (-not $pathOk) { Write-Output '已中止，未做任何修改。'; exit 1 }

# ---------- 确认 ----------
if (-not $DryRun -and -not $Force) {
    Write-Output ''
    $answer = Read-Host '确认执行以上操作? 输入 y 确认，其他任意键取消 [y/N]'
    if ($null -eq $answer) { $answer = '' }
    if ($answer.Trim() -notmatch '^(y|yes)$') {
        Write-Output '已取消，未做任何修改。'
        exit 0
    }
}

$hadError = $false
Write-Output ''

# ---------- 1. 删除开机自启（计划任务 + 启动快捷方式） ----------
$taskExists = $false
try {
    & schtasks.exe /Query /TN $TaskName 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $taskExists = $true }
} catch { $taskExists = $false }
if ($taskExists) {
    if ($DryRun) {
        Write-Output ('[DryRun] 将删除计划任务: ' + $TaskName)
    } else {
        $out = @(& schtasks.exe /Delete /TN $TaskName /F 2>&1)
        $code = $LASTEXITCODE
        foreach ($l in $out) { Write-Output ('  ' + [string]$l) }
        if ($code -eq 0) { Write-Output ('已删除计划任务: ' + $TaskName) }
        else { Write-Output ('警告: 删除计划任务失败（退出码 ' + [string]$code + '），请稍后手动在任务计划程序中删除 ' + $TaskName); $hadError = $true }
    }
} else {
    Write-Output ('计划任务未注册，跳过删除: ' + $TaskName)
}

# 启动文件夹快捷方式（来自自启降级方案）；删除前校验路径确实位于当前用户 Startup 文件夹下
$lnkExists = $false
if (-not [string]::IsNullOrWhiteSpace($LnkPath)) { $lnkExists = Test-Path -LiteralPath $LnkPath }
if ($lnkExists) {
    if ([string]::IsNullOrWhiteSpace($ExpectedLnk) -or (-not (Test-SamePath -Path $LnkPath -Expected $ExpectedLnk)) -or (-not (Test-UnderRoot -Path $LnkPath -Root $Startup))) {
        Write-Output ('安全校验失败：启动快捷方式不在当前用户启动文件夹下，未删除: ' + $LnkPath)
        $hadError = $true
    } elseif ($DryRun) {
        Write-Output ('[DryRun] 将删除启动快捷方式: ' + $LnkPath)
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
    if ([string]::IsNullOrWhiteSpace($LnkPath)) { Write-Output '无法获取当前用户启动文件夹，跳过启动快捷方式清理。' }
    else { Write-Output ('启动快捷方式不存在，跳过删除: ' + $LnkPath) }
}

# ---------- 2. 创建停止标记 ----------
if ($DryRun) {
    Write-Output ('[DryRun] 将创建停止标记: ' + $StopFlag)
} else {
    try {
        if (-not (Test-Path -LiteralPath $DataRoot)) {
            New-Item -ItemType Directory -Path $DataRoot -Force -ErrorAction Stop | Out-Null
        }
        $flagText = '由 uninstall.ps1 创建，时间: ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        Set-Content -LiteralPath $StopFlag -Value $flagText -Encoding UTF8 -ErrorAction Stop
        Write-Output ('已创建停止标记: ' + $StopFlag)
        Write-Output '后台守护进程会在下一次检查时（最多约 60 秒）发现该标记并退出。'
    } catch {
        Write-Output ('警告: 创建停止标记失败: ' + $_.Exception.Message)
        $hadError = $true
    }
}

# ---------- 3. 卸载 dsh-mobile 插件 ----------
if ($RemovePlugin) {
    if (-not (Test-Path -LiteralPath $ProfilePkg)) {
        Write-Output '未找到 profile package.json，跳过插件卸载。'
    } else {
        $backupDir = Join-Path $BackupsRoot ('uninstall-' + $Timestamp)
        $backupPkg = Join-Path $backupDir 'package.json'
        if ($DryRun) {
            Write-Output ('[DryRun] 将备份: ' + $ProfilePkg + ' -> ' + $backupPkg)
            Write-Output '[DryRun] 将执行: dsh.cmd plugin --profile desktop remove dsh-mobile'
        } else {
            $backupOk = $false
            try {
                New-Item -ItemType Directory -Path $backupDir -Force -ErrorAction Stop | Out-Null
                Copy-Item -LiteralPath $ProfilePkg -Destination $backupPkg -Force -ErrorAction Stop
                if (-not (Test-Path -LiteralPath $backupPkg)) { throw '备份文件未生成' }
                $backupOk = $true
                Write-Output ('已备份 profile package.json 到: ' + $backupPkg)
            } catch {
                Write-Output ('备份 profile package.json 失败，已跳过插件卸载: ' + $_.Exception.Message)
                $hadError = $true
            }
            if ($backupOk) {
                if (-not (Test-Path -LiteralPath $DshCmd)) {
                    Write-Output ('找不到 DSH 命令行: ' + $DshCmd + '，未卸载插件。')
                    $hadError = $true
                } else {
                    try {
                        $out = @(& $DshCmd plugin --profile desktop remove dsh-mobile 2>&1)
                        $code = $LASTEXITCODE
                        foreach ($l in $out) { Write-Output ('  ' + [string]$l) }
                        if ($code -eq 0) { Write-Output '已调用 DSH 卸载 dsh-mobile 插件。' }
                        else { Write-Output ('警告: 卸载 dsh-mobile 插件失败（退出码 ' + [string]$code + '）。可在 DSH 里手动移除，或查看上方输出。'); $hadError = $true }
                    } catch {
                        Write-Output ('调用 dsh.cmd 失败: ' + $_.Exception.Message)
                        $hadError = $true
                    }
                }
            }
        }
    }
}

# ---------- 4. 备份并清理数据 ----------
if ($PurgeData) {
    $purgeDir = Join-Path $BackupsRoot ('purge-' + $Timestamp)
    $mobileBackup = Join-Path $purgeDir 'mobile-access'
    $dataBackup = Join-Path $purgeDir 'DSH手机版'
    if (-not (Test-UnderRoot -Path $mobileBackup -Root $BackupsRoot)) { Write-Output '安全校验失败：备份路径异常，已跳过数据清理。'; $hadError = $true }
    elseif (-not (Test-UnderRoot -Path $dataBackup -Root $BackupsRoot)) { Write-Output '安全校验失败：备份路径异常，已跳过数据清理。'; $hadError = $true }
    elseif ($DryRun) {
        Write-Output ('[DryRun] 将备份: ' + $MobileDir + ' -> ' + $mobileBackup)
        Write-Output ('[DryRun] 将备份: ' + $DataRoot + ' -> ' + $dataBackup)
        Write-Output ('[DryRun] 将删除: ' + $MobileDir)
        Write-Output ('[DryRun] 将删除: ' + $DataRoot)
    } else {
        # 若后台守护仍在运行，先写入停止标记并等它退出，避免数据目录被删后守护找不到标记又继续运行
        if (Test-WatchdogRunning -Name 'Local\DSHMobileCNWatchdog') {
            Write-Output '检测到后台守护进程仍在运行：已写入停止标记，正在等待它退出（最多约 70 秒）...'
            $deadline = (Get-Date).AddSeconds(70)
            while (((Get-Date) -lt $deadline) -and (Test-WatchdogRunning -Name 'Local\DSHMobileCNWatchdog')) {
                Start-Sleep -Seconds 2
            }
        }
        if (Test-WatchdogRunning -Name 'Local\DSHMobileCNWatchdog') {
            Write-Output '后台守护进程仍在运行，已跳过数据清理（停止标记已写入；它退出后请重新运行本脚本 -PurgeData）。'
            $hadError = $true
        } else {
        $mobileBackedUp = $false
        $dataBackedUp = $false
        $purgeAbort = $false
        try {
            New-Item -ItemType Directory -Path $purgeDir -Force -ErrorAction Stop | Out-Null
            if (Test-Path -LiteralPath $MobileDir) {
                Copy-Item -LiteralPath $MobileDir -Destination $mobileBackup -Recurse -Force -ErrorAction Stop
                if (-not (Test-Path -LiteralPath $mobileBackup)) { throw 'mobile-access 备份未生成' }
                $mobileBackedUp = $true
                Write-Output ('已备份 mobile-access 到: ' + $mobileBackup)
            } else {
                Write-Output ('目录不存在，跳过备份/删除: ' + $MobileDir)
            }
            if (Test-Path -LiteralPath $DataRoot) {
                Copy-Item -LiteralPath $DataRoot -Destination $dataBackup -Recurse -Force -ErrorAction Stop
                if (-not (Test-Path -LiteralPath $dataBackup)) { throw '数据目录备份未生成' }
                $dataBackedUp = $true
                Write-Output ('已备份数据目录到: ' + $dataBackup)
            } else {
                Write-Output ('目录不存在，跳过备份/删除: ' + $DataRoot)
            }
        } catch {
            Write-Output ('备份数据失败，未删除数据: ' + $_.Exception.Message)
            $hadError = $true
            $purgeAbort = $true
        }
        if (-not $purgeAbort) {
            try {
                if ($mobileBackedUp -and (Test-Path -LiteralPath $MobileDir)) {
                    Remove-Item -LiteralPath $MobileDir -Recurse -Force -ErrorAction Stop
                    Write-Output ('已删除: ' + $MobileDir)
                }
                if ($dataBackedUp -and (Test-Path -LiteralPath $DataRoot)) {
                    Remove-Item -LiteralPath $DataRoot -Recurse -Force -ErrorAction Stop
                    Write-Output ('已删除: ' + $DataRoot)
                }
            } catch {
                Write-Output ('警告: 删除数据时出错: ' + $_.Exception.Message)
                $hadError = $true
            }
        }
        }
    }
}

Write-Output ''
Write-Output '------------------------------'
if ($DryRun) {
    Write-Output '（DryRun）未卸载 dsh-mobile 插件、未删除数据、未修改计划任务或启动快捷方式。'
} else {
    if ($RemovePlugin) { Write-Output '插件卸载: 见上方结果。' } else { Write-Output '未卸载 dsh-mobile 插件。' }
    if ($PurgeData) { Write-Output '数据清理: 见上方结果。' } else { Write-Output '未删除数据。' }
    Write-Output '默认只移除开机自启（计划任务/启动快捷方式）和停止后台守护，DSH Desktop 与 profile 的其他插件不受影响。'
}
if ($hadError) { exit 1 } else { exit 0 }