# DSH手机版 - 后台守护脚本
# 每 N 秒检查一次 DSH Desktop 是否运行；未运行则最小化启动。
# 防重复运行：Mutex Local\DSHMobileCNWatchdog
param(
    [int]$IntervalSeconds = 60,
    [switch]$Once
)
$ErrorActionPreference = 'SilentlyContinue'
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
} catch { }

$script:DataRoot = Join-Path $env:LOCALAPPDATA 'DSH手机版'
$script:LogDir = Join-Path $script:DataRoot 'logs'
$script:LogFile = Join-Path $script:LogDir 'watchdog.log'
$script:StopFlag = Join-Path $script:DataRoot 'stop-watchdog.flag'
$script:DshExe = Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness\DeepSeek Harness.exe'
$script:MutexName = 'Local\DSHMobileCNWatchdog'
$script:MaxLogBytes = 1048576

function Write-WatchdogLog {
    param([string]$Message)
    try {
        if (-not (Test-Path -LiteralPath $script:LogDir)) {
            New-Item -ItemType Directory -Path $script:LogDir -Force -ErrorAction SilentlyContinue | Out-Null
        }
        if (Test-Path -LiteralPath $script:LogFile) {
            $fi = Get-Item -LiteralPath $script:LogFile -ErrorAction SilentlyContinue
            if ($null -ne $fi -and $fi.Length -gt $script:MaxLogBytes) {
                $old = $script:LogFile + '.old'
                if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue }
                Move-Item -LiteralPath $script:LogFile -Destination $old -Force -ErrorAction SilentlyContinue
            }
        }
        $line = '[' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '] ' + $Message
        Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    } catch { }
    try { Write-Host $Message } catch { }
}

function Get-DshRunningProcess {
    param([string]$ExePath)
    $all = @()
    try { $all = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -eq 'DeepSeek Harness' }) } catch { $all = @() }
    foreach ($p in $all) {
        $include = $false
        $pathState = 'unavailable'
        try {
            $procPath = $p.Path
            if ($procPath) {
                $pathState = 'ok'
                if ($procPath -ieq $ExePath) { $include = $true }
            }
        } catch { $pathState = 'unavailable' }
        # 无法读取进程路径（权限不足）时按进程名兜底，避免重复启动
        if ($pathState -eq 'unavailable') { $include = $true }
        if ($include) { return $p }
    }
    return $null
}

function Invoke-WatchdogCheck {
    if (Test-Path -LiteralPath $script:StopFlag) {
        Write-WatchdogLog '检测到 stop-watchdog.flag（用户主动停止/卸载），守护进程退出。'
        return 'stop'
    }
    $p = Get-DshRunningProcess -ExePath $script:DshExe
    if ($null -ne $p) {
        Write-WatchdogLog ('DSH Desktop 正在运行（PID ' + [string]$p.Id + '），无需启动。')
        return 'running'
    }
    Write-WatchdogLog '未检测到 DSH Desktop 进程。'
    if (-not (Test-Path -LiteralPath $script:DshExe)) {
        Write-WatchdogLog ('未找到 DSH Desktop 可执行文件: ' + $script:DshExe + '，跳过启动。')
        return 'missing'
    }
    try {
        $workDir = Split-Path -Parent $script:DshExe
        Start-Process -FilePath $script:DshExe -WorkingDirectory $workDir -WindowStyle Minimized -ErrorAction Stop
        Write-WatchdogLog ('已尝试最小化启动 DSH Desktop: ' + $script:DshExe)
        return 'started'
    } catch {
        Write-WatchdogLog ('启动 DSH Desktop 失败: ' + $_.Exception.Message)
        return 'failed'
    }
}

$mutex = $null
$hasMutex = $false
$exitCode = 0
try {
    $mutex = New-Object System.Threading.Mutex -ArgumentList @($false, $script:MutexName)
    try {
        $hasMutex = $mutex.WaitOne(0)
    } catch [System.Threading.AbandonedMutexException] {
        $hasMutex = $true
    }
} catch {
    Write-WatchdogLog ('创建互斥体失败: ' + $_.Exception.Message)
    $mutex = $null
    $hasMutex = $false
}
if ($null -eq $mutex) {
    Write-Output '守护进程无法创建互斥体，已退出。'
    exit 1
}
if (-not $hasMutex) {
    Write-WatchdogLog '已有另一个守护进程在运行，本次退出。'
    Write-Output '已有另一个守护进程在运行，本次退出。'
    try { $mutex.Dispose() } catch { }
    exit 0
}
try {
    if ($IntervalSeconds -lt 5) { $IntervalSeconds = 5 }
    if ($Once) {
        $state = Invoke-WatchdogCheck
        Write-Output ('检查完成: ' + $state)
    } else {
        Write-WatchdogLog ('守护启动，检查间隔 ' + [string]$IntervalSeconds + ' 秒。')
        while ($true) {
            $state = Invoke-WatchdogCheck
            if ($state -eq 'stop') { break }
            Start-Sleep -Seconds $IntervalSeconds
        }
        Write-WatchdogLog '守护进程已退出。'
    }
} catch {
    Write-WatchdogLog ('守护进程异常: ' + $_.Exception.Message)
    $exitCode = 1
} finally {
    if ($hasMutex) {
        try { $mutex.ReleaseMutex() } catch { }
    }
    try { $mutex.Dispose() } catch { }
}
exit $exitCode