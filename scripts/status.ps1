# DSH手机版 - 状态面板（只读，不修改任何东西，不打印任何令牌或配对码）
$ErrorActionPreference = 'SilentlyContinue'
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
} catch { }

$TaskName = 'DSHMobileCN-Autostart'
$DshDir = Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness'
$DshExe = Join-Path $DshDir 'DeepSeek Harness.exe'
$RuntimeJson = Join-Path $DshDir 'resources\runtime\primary-runtime\runtime.json'
$ProfileDir = Join-Path $env:USERPROFILE '.dsh\profiles\desktop'
$ProfilePkg = Join-Path $ProfileDir 'package.json'
$PluginPkg = Join-Path $ProfileDir 'node_modules\dsh-mobile\package.json'
$MobileDir = Join-Path $env:USERPROFILE '.dsh\mobile-access'
$SetupJson = Join-Path $MobileDir 'setup.json'
$DevicesJson = Join-Path $MobileDir 'devices.json'
$ApkDir = Join-Path $env:USERPROFILE 'Downloads\DSH手机版'
$GatewayPort = 3443

function Read-JsonText {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
        if ($null -eq $text -or $text.Trim().Length -eq 0) { return $null }
        return (ConvertFrom-Json -InputObject $text)
    } catch { return $null }
}

function Get-DshProcessList {
    param([string]$ExePath)
    $matched = @()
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
        if ($pathState -eq 'unavailable') { $include = $true }
        if ($include) { $matched += $p }
    }
    return $matched
}

function Test-PortListening {
    param([int]$Port)
    $result = @{ Listening = $null; Method = ''; Detail = '' }
    $netErr = ''
    try {
        $conns = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction Stop)
        if ($conns.Count -gt 0) {
            $addrs = @($conns | ForEach-Object { [string]$_.LocalAddress + ':' + [string]$_.LocalPort } | Select-Object -Unique)
            $result.Listening = $true
            $result.Method = 'Get-NetTCPConnection'
            $result.Detail = ($addrs -join ', ')
        } else {
            $result.Listening = $false
            $result.Method = 'Get-NetTCPConnection'
            $result.Detail = ''
        }
        return $result
    } catch {
        # PowerShell 5.1 在查询无匹配对象时会抛 ObjectNotFound，这表示端口未监听而非查询失败
        if ($_.FullyQualifiedErrorId -like 'CmdletizationQuery_NotFound*' -or [string]$_.CategoryInfo.Category -eq 'ObjectNotFound') {
            $result.Listening = $false
            $result.Method = 'Get-NetTCPConnection'
            $result.Detail = ''
            return $result
        }
        $netErr = $_.Exception.Message
    }
    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $iar = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        $finished = $iar.AsyncWaitHandle.WaitOne(3000, $false)
        if ($finished) {
            try { $client.EndConnect($iar) } catch { }
            $connected = $client.Connected
            $client.Close()
            $result.Listening = $connected
            $result.Method = 'TcpClient 兜底探测'
            $result.Detail = 'Get-NetTCPConnection 不可用：' + $netErr
        } else {
            try { $client.Close() } catch { }
            $result.Listening = $null
            $result.Method = '不可用'
            $result.Detail = 'Get-NetTCPConnection 不可用（' + $netErr + '），TCP 探测也超时'
        }
    } catch {
        $result.Listening = $null
        $result.Method = '不可用'
        $result.Detail = '无法检测端口（' + $netErr + '；' + $_.Exception.Message + '）'
    }
    return $result
}

function Get-DeviceSummary {
    param([string]$Path)
    try {
        $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
        if ($null -eq $text -or $text.Trim().Length -eq 0) { return '有 0 台设备记录（文件为空）' }
        $devices = ConvertFrom-Json -InputObject $text
        if ($null -eq $devices) { return '有 0 台设备记录' }
        if ($devices -is [System.Array]) { return ('有 ' + $devices.Count + ' 台设备记录') }
        if ($devices -is [System.Management.Automation.PSCustomObject]) {
            $prop = $devices.PSObject.Properties['devices']
            if ($null -ne $prop) {
                if ($null -eq $prop.Value) { return '有 0 台设备记录' }
                if ($prop.Value -is [System.Array]) { return ('有 ' + $prop.Value.Count + ' 台设备记录') }
                return ('有 ' + @($prop.Value.PSObject.Properties).Count + ' 台设备记录')
            }
            return ('有 ' + @($devices.PSObject.Properties).Count + ' 台设备记录')
        }
        return '有设备记录（格式未知）'
    } catch {
        return '有设备记录（无法解析数量）'
    }
}

# ---------- 收集状态 ----------
$procs = @(Get-DshProcessList -ExePath $DshExe)
$dshRunning = ($procs.Count -gt 0)
$dshPids = @($procs | ForEach-Object { [string]$_.Id })

$dshVersion = '未读取到'
$rt = Read-JsonText -Path $RuntimeJson
if ($null -ne $rt) {
    if ($null -ne $rt.desktopVersion -and ([string]$rt.desktopVersion).Length -gt 0) { $dshVersion = [string]$rt.desktopVersion }
    else { $dshVersion = '未读取到（runtime.json 无 desktopVersion）' }
} else {
    $dshVersion = '未读取到（未找到 runtime.json）'
}

$pluginVersion = $null
$pluginPkgObj = Read-JsonText -Path $PluginPkg
if ($null -ne $pluginPkgObj -and $null -ne $pluginPkgObj.version) { $pluginVersion = [string]$pluginPkgObj.version }
$pluginInstalled = ($null -ne $pluginVersion -and $pluginVersion.Length -gt 0)

$inBundles = $false
$profileObj = Read-JsonText -Path $ProfilePkg
if ($null -ne $profileObj) {
    try {
        $bundleList = @()
        if ($null -ne $profileObj.dsh -and $null -ne $profileObj.dsh.profile -and $null -ne $profileObj.dsh.profile.bundles) {
            $bundleList = @($profileObj.dsh.profile.bundles)
        }
        foreach ($b in $bundleList) {
            if ($b -is [string]) {
                if ($b -eq 'dsh-mobile') { $inBundles = $true }
            } elseif ($null -ne $b) {
                if ($null -ne $b.name -and ([string]$b.name) -eq 'dsh-mobile') { $inBundles = $true }
            }
        }
    } catch { $inBundles = $false }
}

$portInfo = Test-PortListening -Port $GatewayPort

$setupExists = Test-Path -LiteralPath $SetupJson
$devicesExists = Test-Path -LiteralPath $DevicesJson
$devicesSummary = ''
if ($devicesExists) { $devicesSummary = Get-DeviceSummary -Path $DevicesJson }

$apks = @()
try { $apks = @(Get-ChildItem -LiteralPath $ApkDir -Filter '*.apk' -File -ErrorAction SilentlyContinue) } catch { $apks = @() }

$taskExists = $false
try {
    & schtasks.exe /Query /TN $TaskName 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $taskExists = $true }
} catch { $taskExists = $false }

$StartupDir = [Environment]::GetFolderPath('Startup')
$StartupLnkName = 'DSHMobileCN-Autostart.lnk'
$startupLnkPath = ''
if (-not [string]::IsNullOrWhiteSpace($StartupDir)) { $startupLnkPath = Join-Path $StartupDir $StartupLnkName }
$lnkExists = $false
if (-not [string]::IsNullOrWhiteSpace($startupLnkPath)) { $lnkExists = Test-Path -LiteralPath $startupLnkPath }
$autostartRegistered = ($taskExists -or $lnkExists)

# ---------- 输出 ----------
Write-Output '=============================='
Write-Output '   DSH手机版 状态面板'
Write-Output '=============================='
Write-Output ''
if ($dshRunning) {
    $winProcs = @($procs | Where-Object { $_.MainWindowHandle -ne 0 })
    if ($winProcs.Count -ge 1) { Write-Output ('[DSH Desktop] 正在运行（主窗口 PID ' + (@($winProcs | ForEach-Object { [string]$_.Id }) -join ', ') + '，共 ' + $dshPids.Count + ' 个进程）') }
    else { Write-Output ('[DSH Desktop] 正在运行（共 ' + $dshPids.Count + ' 个进程）') }
} else {
    Write-Output '[DSH Desktop] 未运行'
}
Write-Output ('[DSH 版本]    ' + $dshVersion)
Write-Output ''
if ($pluginInstalled) {
    Write-Output ('[dsh-mobile]  已安装，版本 ' + $pluginVersion)
} else {
    Write-Output '[dsh-mobile]  未安装（未找到插件 package.json）'
}
if ($inBundles) {
    Write-Output '[profile]     bundles 已包含 dsh-mobile'
} else {
    Write-Output '[profile]     bundles 未包含 dsh-mobile'
}
Write-Output ''
if ($portInfo.Listening -eq $true) {
    Write-Output ('[本机网关]    127.0.0.1:' + $GatewayPort + ' 正在监听（' + $portInfo.Detail + '）')
} elseif ($portInfo.Listening -eq $false) {
    Write-Output ('[本机网关]    127.0.0.1:' + $GatewayPort + ' 未在监听')
} else {
    Write-Output ('[本机网关]    无法检测（' + $portInfo.Detail + '）')
}
Write-Output ''
Write-Output ('[移动访问数据] ' + $MobileDir + '（只显示是否存在，不显示内容）')
if ($setupExists) { Write-Output '  setup.json   已配置' } else { Write-Output '  setup.json   不存在（尚未配置）' }
if ($devicesExists) { Write-Output ('  devices.json ' + $devicesSummary) } else { Write-Output '  devices.json 不存在（还没有设备配对记录）' }
Write-Output ''
if ($apks.Count -gt 0) {
    Write-Output ('[APK]         已下载（' + $apks.Count + ' 个）')
    foreach ($a in $apks) {
        $mb = [math]::Round($a.Length / 1MB, 1)
        Write-Output ('  - ' + $a.Name + '（' + $mb + ' MB）')
    }
} else {
    Write-Output '[APK]         未下载（Downloads\DSH手机版 下没有 .apk 文件）'
}
Write-Output ''
if ($taskExists -and $lnkExists) {
    Write-Output ('[开机自启]    已注册（计划任务 ' + $TaskName + '、启动快捷方式 ' + $StartupLnkName + '）')
} elseif ($taskExists) {
    Write-Output ('[开机自启]    已注册（计划任务 ' + $TaskName + '）')
} elseif ($lnkExists) {
    Write-Output ('[开机自启]    已注册（启动快捷方式 ' + $StartupLnkName + '）')
} else {
    Write-Output ('[开机自启]    未注册（计划任务 ' + $TaskName + ' 与启动快捷方式 ' + $StartupLnkName + ' 均不存在）')
}
Write-Output ''
Write-Output '------------------------------'
Write-Output '下一步建议：'
$tips = @()
if (-not $dshRunning) { $tips += 'DSH Desktop 没有在运行：请打开 DeepSeek Harness，或运行 scripts\watchdog.ps1 -Once 后台拉起。' }
if (-not $pluginInstalled) { $tips += '还没有安装 dsh-mobile 插件：在项目根目录运行 install.cmd（或 install.ps1）。' }
elseif (-not $inBundles) { $tips += '插件文件已存在但 profile 的 bundles 未包含 dsh-mobile：请重新运行 install.cmd，或重启 DSH Desktop 后复查。' }
if ($pluginInstalled -and (-not $setupExists)) { $tips += '移动访问还没配置：在 DSH Desktop 中打开「移动访问」（dsh-mobile）页面并按提示完成设置。' }
elseif ($setupExists -and (-not $devicesExists)) { $tips += '移动访问已配置但还没有设备：打开「移动访问」页面生成二维码，用手机扫码配对。' }
if ($pluginInstalled -and ($portInfo.Listening -eq $false)) { $tips += '插件已安装但 3443 端口没有监听：重启 DSH Desktop，确认 dsh-mobile 已启用，并留意是否与 dsh-jiuling-remote-desktop 冲突。' }
if ($apks.Count -eq 0) { $tips += '手机端 APK 还没下载：运行 install.cmd（或 scripts\download-apk.ps1），也可以直接用手机浏览器访问。' }
if (-not $autostartRegistered) { $tips += '还没注册开机自启：运行 scripts\register-autostart.ps1。' }
if ($tips.Count -eq 0) { $tips += '一切就绪：保持 DSH Desktop 开着，手机通过「移动访问」连接即可。' }
foreach ($t in $tips) { Write-Output ('  - ' + $t) }
Write-Output ''
exit 0