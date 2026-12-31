# DSH手机版 - 脱敏诊断包生成脚本
# 绝不读取 setup.json / devices.json / credentials 等内容，也不收集任何令牌或密钥。
$ErrorActionPreference = 'SilentlyContinue'
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
} catch { }

$TaskName = 'DSHMobileCN-Autostart'
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$DataRoot = Join-Path $env:LOCALAPPDATA 'DSH手机版'
$DiagDir = Join-Path $DataRoot 'diagnostics'
$ZipPath = Join-Path $DiagDir ('diagnose-' + $Timestamp + '.zip')
$TmpDir = Join-Path $env:TEMP ('DSHMobileCN-diagnose-' + $Timestamp + '-' + $PID)
$RepoRoot = Split-Path -Parent $PSScriptRoot
$DshDir = Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness'
$DshExe = Join-Path $DshDir 'DeepSeek Harness.exe'
$RuntimeJson = Join-Path $DshDir 'resources\runtime\primary-runtime\runtime.json'
$ProfileDir = Join-Path $env:USERPROFILE '.dsh\profiles\desktop'
$ProfilePkg = Join-Path $ProfileDir 'package.json'
$PluginPkg = Join-Path $ProfileDir 'node_modules\dsh-mobile\package.json'
$MobileDir = Join-Path $env:USERPROFILE '.dsh\mobile-access'

function Read-JsonFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
        if ($null -eq $text -or $text.Trim().Length -eq 0) { return $null }
        return (ConvertFrom-Json -InputObject $text)
    } catch { return $null }
}

function Get-SummaryText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== DSH手机版 诊断摘要 ===')
    [void]$sb.AppendLine('生成时间: ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- 系统 ---')
    try { [void]$sb.AppendLine('OS: ' + [Environment]::OSVersion.VersionString) } catch { [void]$sb.AppendLine('OS: 未知') }
    try { [void]$sb.AppendLine('PowerShell: ' + $PSVersionTable.PSVersion.ToString()) } catch { [void]$sb.AppendLine('PowerShell: 未知') }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- DSH Desktop ---')
    $rt = Read-JsonFile -Path $RuntimeJson
    if ($null -ne $rt -and $null -ne $rt.desktopVersion) {
        [void]$sb.AppendLine('desktopVersion: ' + [string]$rt.desktopVersion)
    } else {
        [void]$sb.AppendLine('desktopVersion: 未读取到（runtime.json 不存在或无法解析）')
    }
    if (Test-Path -LiteralPath $DshExe) {
        try {
            $vi = (Get-Item -LiteralPath $DshExe).VersionInfo
            [void]$sb.AppendLine('exe 存在: 是；文件版本: ' + [string]$vi.FileVersion)
        } catch { [void]$sb.AppendLine('exe 存在: 是；文件版本: 读取失败') }
    } else {
        [void]$sb.AppendLine('exe 存在: 否（' + $DshExe + '）')
    }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- dsh-mobile 插件 ---')
    $plug = Read-JsonFile -Path $PluginPkg
    if ($null -ne $plug -and $null -ne $plug.version) {
        [void]$sb.AppendLine('插件已安装，版本: ' + [string]$plug.version)
    } else {
        [void]$sb.AppendLine('插件未安装（未找到 ' + $PluginPkg + '）')
    }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- profile package.json（只列名称与版本） ---')
    $pkg = Read-JsonFile -Path $ProfilePkg
    if ($null -eq $pkg) {
        [void]$sb.AppendLine('未找到或无法解析 profile package.json')
    } else {
        $bundles = @()
        $hasBundles = $false
        try {
            if ($null -ne $pkg.dsh -and $null -ne $pkg.dsh.profile -and $null -ne $pkg.dsh.profile.bundles) {
                $bundles = @($pkg.dsh.profile.bundles)
                $hasBundles = $true
            }
        } catch { $hasBundles = $false }
        if ($hasBundles) {
            [void]$sb.AppendLine('bundles（' + $bundles.Count + '）:')
            foreach ($b in $bundles) {
                if ($b -is [string]) {
                    [void]$sb.AppendLine('  ' + $b)
                } elseif ($null -ne $b) {
                    $line = '  '
                    if ($null -ne $b.name) { $line = $line + [string]$b.name }
                    if ($null -ne $b.version) { $line = $line + ' ' + [string]$b.version }
                    [void]$sb.AppendLine($line)
                }
            }
        } else {
            [void]$sb.AppendLine('bundles: 未找到')
        }
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('dependencies（名称 + 版本/来源规格）:')
        if ($null -ne $pkg.dependencies) {
            foreach ($prop in @($pkg.dependencies.PSObject.Properties)) {
                [void]$sb.AppendLine('  ' + $prop.Name + ' ' + [string]$prop.Value)
            }
        } else {
            [void]$sb.AppendLine('  （无）')
        }
    }
    return $sb.ToString()
}

function Get-ProcessesText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== DeepSeek Harness 进程列表 ===')
    $procs = @()
    try { $procs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -eq 'DeepSeek Harness' }) } catch { $procs = @() }
    if ($procs.Count -eq 0) {
        [void]$sb.AppendLine('未检测到 DeepSeek Harness 进程')
        return $sb.ToString()
    }
    foreach ($p in $procs) {
        $pth = '(无权限读取路径)'
        try { if ($p.Path) { $pth = [string]$p.Path } } catch { $pth = '(无权限读取路径)' }
        $start = '(未知)'
        try { $start = $p.StartTime.ToString('yyyy-MM-dd HH:mm:ss') } catch { $start = '(未知)' }
        [void]$sb.AppendLine('PID=' + [string]$p.Id + ' | Name=' + $p.ProcessName + ' | Start=' + $start + ' | Path=' + $pth)
    }
    return $sb.ToString()
}

function Get-PortText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== 本机端口 3443 状态 ===')
    $done = $false
    try {
        $conns = @(Get-NetTCPConnection -State Listen -LocalPort 3443 -ErrorAction Stop)
        if ($conns.Count -eq 0) {
            [void]$sb.AppendLine('127.0.0.1:3443 未在监听（Get-NetTCPConnection）')
        } else {
            foreach ($c in $conns) {
                $procName = ''
                try { $procName = (Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue).ProcessName } catch { $procName = '' }
                [void]$sb.AppendLine('LocalAddress=' + [string]$c.LocalAddress + ' | LocalPort=' + [string]$c.LocalPort + ' | State=' + [string]$c.State + ' | OwningProcess=' + [string]$c.OwningProcess + ' | ProcessName=' + $procName)
            }
        }
        $done = $true
    } catch {
        if ($_.FullyQualifiedErrorId -like 'CmdletizationQuery_NotFound*' -or [string]$_.CategoryInfo.Category -eq 'ObjectNotFound') {
            [void]$sb.AppendLine('127.0.0.1:3443 未在监听（Get-NetTCPConnection，无匹配记录）')
            $done = $true
        } else {
            [void]$sb.AppendLine('Get-NetTCPConnection 不可用: ' + $_.Exception.Message)
        }
    }
    if (-not $done) {
        try {
            $lines = @(& netstat.exe -ano -p TCP 2>$null | Where-Object { [string]$_ -match ':3443\s' })
            if ($lines.Count -eq 0) {
                [void]$sb.AppendLine('netstat 兜底: 未发现 3443 端口的 TCP 记录')
            } else {
                [void]$sb.AppendLine('netstat 兜底结果:')
                foreach ($l in $lines) { [void]$sb.AppendLine('  ' + [string]$l) }
            }
        } catch { [void]$sb.AppendLine('netstat 兜底也失败: ' + $_.Exception.Message) }
    }
    return $sb.ToString()
}

function Get-AutostartText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== 开机自启状态（计划任务 + 启动文件夹快捷方式） ===')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- 计划任务 ---')
    [void]$sb.AppendLine('任务名: ' + $TaskName)
    $out = @()
    $code = 1
    try {
        $out = @(& schtasks.exe /Query /TN $TaskName /FO LIST /V 2>$null)
        $code = $LASTEXITCODE
    } catch { $code = 1 }
    if ($code -eq 0) {
        [void]$sb.AppendLine('状态: 已注册')
        [void]$sb.AppendLine('')
        foreach ($l in $out) { [void]$sb.AppendLine([string]$l) }
    } else {
        [void]$sb.AppendLine('状态: 未注册（或查询失败）')
    }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('--- 启动文件夹快捷方式 ---')
    $startupDir = [Environment]::GetFolderPath('Startup')
    $lnkName = 'DSHMobileCN-Autostart.lnk'
    $lnkExists = $false
    if ([string]::IsNullOrWhiteSpace($startupDir)) {
        [void]$sb.AppendLine('启动文件夹: 无法获取')
        [void]$sb.AppendLine('状态: 未注册（无法获取启动文件夹路径）')
    } else {
        $lnkPath = Join-Path $startupDir $lnkName
        [void]$sb.AppendLine('快捷方式: ' + $lnkPath)
        if (Test-Path -LiteralPath $lnkPath) {
            $lnkExists = $true
            [void]$sb.AppendLine('是否存在: 是')
            try {
                $fi = Get-Item -LiteralPath $lnkPath -ErrorAction Stop
                [void]$sb.AppendLine('大小: ' + [string]$fi.Length + ' 字节；修改时间: ' + $fi.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))
            } catch { }
        } else {
            [void]$sb.AppendLine('是否存在: 否')
        }
    }
    [void]$sb.AppendLine('')
    if (($code -eq 0) -or $lnkExists) {
        [void]$sb.AppendLine('总状态: 已注册（任一方式存在即可）')
    } else {
        [void]$sb.AppendLine('总状态: 未注册')
    }
    return $sb.ToString()
}

function Get-InstallLogText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== 最近安装日志（最后 200 行） ===')
    $searchDirs = @($DataRoot, (Join-Path $DataRoot 'logs'), $RepoRoot, (Join-Path $RepoRoot 'logs'))
    $candidates = @()
    foreach ($d in $searchDirs) {
        if (Test-Path -LiteralPath $d) {
            try {
                $found = @(Get-ChildItem -LiteralPath $d -Filter 'install*.log' -File -ErrorAction SilentlyContinue)
                foreach ($f in $found) { $candidates += $f }
            } catch { }
        }
    }
    if ($candidates.Count -eq 0) {
        [void]$sb.AppendLine('未找到安装日志（install*.log）。')
        return $sb.ToString()
    }
    $latest = @($candidates | Sort-Object LastWriteTime -Descending)[0]
    try {
        $all = @(Get-Content -LiteralPath $latest.FullName -Encoding UTF8 -ErrorAction Stop)
        [void]$sb.AppendLine('日志文件: ' + $latest.Name + '（总行数 ' + $all.Count + '，显示最后 200 行）')
        $start = 0
        if ($all.Count -gt 200) { $start = $all.Count - 200 }
        $i = $start
        while ($i -lt $all.Count) {
            [void]$sb.AppendLine([string]$all[$i])
            $i = $i + 1
        }
    } catch {
        [void]$sb.AppendLine('读取安装日志失败: ' + $_.Exception.Message)
    }
    return $sb.ToString()
}

function Get-MobileAccessText {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('=== mobile-access 目录清单（只列文件名与大小，不含任何内容） ===')
    [void]$sb.AppendLine('目录: ' + $MobileDir)
    if (-not (Test-Path -LiteralPath $MobileDir)) {
        [void]$sb.AppendLine('目录不存在。')
        return $sb.ToString()
    }
    $items = @(Get-ChildItem -LiteralPath $MobileDir -Force -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($items.Count -eq 0) {
        [void]$sb.AppendLine('（目录为空）')
        return $sb.ToString()
    }
    foreach ($it in $items) {
        if ($it.PSIsContainer) {
            [void]$sb.AppendLine('[目录] ' + $it.Name)
        } else {
            [void]$sb.AppendLine('[文件] ' + $it.Name + ' | ' + [string]$it.Length + ' 字节 | 修改时间 ' + $it.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))
        }
    }
    return $sb.ToString()
}

function Save-SectionFile {
    param([string]$Name, [string]$Content)
    try {
        $path = Join-Path $TmpDir $Name
        [System.IO.File]::WriteAllText($path, [string]$Content, (New-Object System.Text.UTF8Encoding -ArgumentList @($true)))
    } catch {
        Write-Output ('警告: 写入 ' + $Name + ' 失败: ' + $_.Exception.Message)
    }
}

$exitCode = 0
try {
    New-Item -ItemType Directory -Path $TmpDir -Force -ErrorAction Stop | Out-Null
    Save-SectionFile -Name 'summary.txt' -Content (Get-SummaryText)
    Save-SectionFile -Name 'processes.txt' -Content (Get-ProcessesText)
    Save-SectionFile -Name 'port.txt' -Content (Get-PortText)
    Save-SectionFile -Name 'autostart.txt' -Content (Get-AutostartText)
    Save-SectionFile -Name 'install-log.txt' -Content (Get-InstallLogText)
    Save-SectionFile -Name 'mobile-access-files.txt' -Content (Get-MobileAccessText)

    $files = @(Get-ChildItem -LiteralPath $TmpDir -File -ErrorAction SilentlyContinue)
    if ($files.Count -eq 0) { throw '没有生成任何诊断文件' }

    if (-not (Test-Path -LiteralPath $DiagDir)) {
        New-Item -ItemType Directory -Path $DiagDir -Force -ErrorAction Stop | Out-Null
    }
    Compress-Archive -Path (Join-Path $TmpDir '*') -DestinationPath $ZipPath -Force -ErrorAction Stop
    if (-not (Test-Path -LiteralPath $ZipPath)) { throw '压缩包未生成' }
    Write-Output ('诊断包已生成: ' + $ZipPath)
    Write-Output '内容: summary.txt, processes.txt, port.txt, autostart.txt, install-log.txt, mobile-access-files.txt'
    Write-Output '说明: 不包含 setup.json / devices.json / credentials 的内容，也不包含任何令牌、密钥或配对码。'
} catch {
    Write-Output ('生成诊断包失败: ' + $_.Exception.Message)
    $exitCode = 1
} finally {
    try {
        if (Test-Path -LiteralPath $TmpDir) { Remove-Item -LiteralPath $TmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    } catch { }
}
exit $exitCode