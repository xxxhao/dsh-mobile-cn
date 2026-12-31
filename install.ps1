# ============================================================
# DSH手机版 · 一键安装脚本（Windows PowerShell 5.1）
# ============================================================
# 作用：检查电脑上的 DSH 桌面版 → 检查并备份 profile → 用 DSH 自带 CLI 安装 dsh-mobile@0.9.24
#       → 下载上游安卓 APK 并校验 SHA-256 → 打印接下来的三步。
# 用法（推荐直接双击 install.cmd，等价于不带参数运行本脚本）：
#   powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -DryRun
# 参数：
#   -DryRun        演练：只检查环境并打印将要做的事；不写日志、不备份、不装插件、不下载 APK（零改动）
#   -SkipPlugin    跳过插件安装（只检查并下载 APK）
#   -SkipApk       跳过 APK 下载（只检查并安装插件）
#   -ApkVariant    iroh（默认，完整版，出门首选）| compat（兼容版，仅用于不支持 iroh 的设备）
#   -Force         即使已安装 dsh-mobile（>= 0.9.23）也强制重新安装 / 升级到 0.9.24
# 退出码：0 成功；1 失败。
# 约定：不改系统设置、不注册计划任务、不删除用户文件、不自动停用或卸载任何已有插件；
#       发现其他远程类插件只打印警告，由用户在 DSH 插件页自行决定。
# 编码：UTF-8 带 BOM（Windows PowerShell 5.1 需要）；install.cmd 为纯 ASCII。
# 依赖：scripts\common.ps1（公共函数）、scripts\download-apk.ps1（下载 APK）、仓库根 apk-sha256.txt（预期哈希）。
# 日志：正式运行写入 %LOCALAPPDATA%\DSH手机版\logs\install-<yyyyMMdd-HHmmss>.log（-DryRun 不落盘）。
# 备份：正式运行把 profile 的 package.json、cordis.patch.yml、pnpm-lock.yaml 复制到
#       %LOCALAPPDATA%\DSH手机版\backups\<yyyyMMdd-HHmmss>\（-DryRun 只打印不复制）。

[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$SkipPlugin,
    [switch]$SkipApk,
    [ValidateSet('iroh', 'compat')]
    [string]$ApkVariant = 'iroh',
    [switch]$Force
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'Continue'

# 控制台 UTF-8：让中文在 cmd / PowerShell 窗口正常显示（无控制台或重定向时忽略失败）
try {
    $utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList @($false)
    [Console]::OutputEncoding = $utf8NoBom
    $OutputEncoding = $utf8NoBom
} catch { }
try { $Host.UI.RawUI.WindowTitle = 'DSH手机版 - 一键安装' } catch { }

. (Join-Path $PSScriptRoot 'scripts\common.ps1')

# ---------- 常量 ----------
$pluginName = 'dsh-mobile'
$targetVersion = '0.9.24'
$minVersion = '0.9.23'
$apkVersion = '0.8.17'
$repoRoot = $PSScriptRoot
$downloadScript = Join-Path $PSScriptRoot 'scripts\download-apk.ps1'
$hashFile = Join-Path $repoRoot 'apk-sha256.txt'
$apkOutDir = Join-Path $env:USERPROFILE 'Downloads\DSH手机版'
$conflictNames = @('dsh-jiuling-remote-desktop', 'ds-harness-remote', 'dsh-pocket', 'dsh-bridge')
$backupFileNames = @('package.json', 'cordis.patch.yml', 'pnpm-lock.yaml')

if ($ApkVariant -eq 'compat') {
    $apkFileName = 'dsh-mobile-android-v' + $apkVersion + '.apk'
    $apkUrl = 'https://github.com/saya-ch/dsh-mobile/releases/download/android-v' + $apkVersion + '/dsh-mobile-android-v' + $apkVersion + '.apk'
} else {
    $apkFileName = 'dsh-mobile-android-v' + $apkVersion + '-iroh.apk'
    $apkUrl = 'https://github.com/saya-ch/dsh-mobile/releases/download/android-v' + $apkVersion + '/dsh-mobile-android-v' + $apkVersion + '-iroh.apk'
}
$apkDestPath = Join-Path $apkOutDir $apkFileName

$localAppData = $env:LOCALAPPDATA
if ([string]::IsNullOrWhiteSpace($localAppData)) { $localAppData = Join-Path $env:USERPROFILE 'AppData\Local' }

$transcriptStarted = $false
$logPath = ''
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

# ---------- 横幅 ----------
Write-Host ''
Write-Host '============================================================'
Write-Host ('   DSH手机版 · 一键安装向导   （dsh-mobile ' + $targetVersion + '）')
Write-Host '============================================================'
Write-Host ''
if ($DryRun) {
    Write-Warn '当前为演练模式（-DryRun）：只检查环境并打印计划，不会写日志、不会备份、不会安装插件、不会下载 APK。'
    Write-Host ''
}

try {
    # ============================================================
    # 日志（Start-Transcript；失败只警告，不影响安装）
    # ============================================================
    $logDir = Join-Path $localAppData 'DSH手机版\logs'
    $plannedLogPath = Join-Path $logDir ('install-' + $stamp + '.log')
    if ($DryRun) {
        Write-Info ('[DryRun] 正式运行时会记录日志到：' + $plannedLogPath)
    } else {
        try {
            if (-not (Test-Path -LiteralPath $logDir -PathType Container)) {
                [void](New-Item -ItemType Directory -Path $logDir -Force -ErrorAction Stop)
            }
            Start-Transcript -Path $plannedLogPath -Force -ErrorAction Stop | Out-Null
            $transcriptStarted = $true
            $logPath = $plannedLogPath
            Write-Info ('开始记录日志：' + $logPath)
        } catch {
            $transcriptStarted = $false
            Write-Warn ('无法开始记录日志（不影响安装继续进行）：' + $_.Exception.Message)
        }
    }
    Write-Host ''

    # ============================================================
    # 步骤 1：查找 DSH 桌面版
    # ============================================================
    Write-Step '步骤 1/7：查找 DSH 桌面版（DeepSeek Harness）'
    $dshDir = Get-DshInstallDir
    if ($null -eq $dshDir) {
        Write-Err '没有找到 DSH 桌面版（DeepSeek Harness）。'
        Write-Info '请先安装 DeepSeek Harness 桌面版（官方地址：https://www.deepseek.com/ ），安装后至少启动一次，再重新运行本安装器。'
        Write-Info '如果 DSH 装在别的位置：可先设置环境变量 DSH_INSTALL_DIR 指向安装目录（目录里应有 "DeepSeek Harness.exe" 和 resources\runtime\cli\bin\dsh.cmd）。'
        exit 1
    }
    $dshExe = Get-DshExePath
    $dshCli = Get-DshCliPath
    Write-Ok ('已找到 DSH 桌面版：' + $dshDir)
    Write-Info ('主程序：' + $dshExe)
    Write-Info ('自带 CLI：' + $dshCli)
    Write-Host ''

    # ============================================================
    # 步骤 2：DSH 版本、profile 状态、已装 dsh-mobile 状态
    # ============================================================
    Write-Step '步骤 2/7：读取 DSH 版本与 profile 状态'
    $dshVersion = Get-DshVersion
    if ([string]::IsNullOrWhiteSpace($dshVersion)) {
        Write-Warn '未能读取 DSH 版本号（继续执行）。'
    } else {
        Write-Info ('DSH 桌面版版本：' + [string]$dshVersion)
    }

    $profileDir = Get-ProfileDir
    $profileDirText = [string]$profileDir
    $profileExists = Test-Path -LiteralPath $profileDirText -PathType Container
    if ($profileExists) {
        Write-Info ('profile 目录：' + $profileDirText + '（已找到）')
    } else {
        Write-Warn ('profile 目录：' + $profileDirText + '（尚未创建）')
        Write-Info '这通常说明 DSH 桌面版还没启动过；请先启动 DSH 完成初始化，必要时再运行本安装器。'
    }

    $profilePkgPath = Join-Path $profileDirText 'package.json'
    $profilePkg = $null
    $bundles = @()
    $profileDependencyNames = @()
    if (Test-Path -LiteralPath $profilePkgPath -PathType Leaf) {
        try {
            $pkgRaw = [System.IO.File]::ReadAllText($profilePkgPath, [System.Text.Encoding]::UTF8)
            if (-not [string]::IsNullOrWhiteSpace($pkgRaw)) {
                $profilePkg = ConvertFrom-Json -InputObject $pkgRaw
            }
        } catch {
            Write-Warn ('读取 profile\package.json 失败（将按未读取到处理）：' + $_.Exception.Message)
            $profilePkg = $null
        }
    } else {
        Write-Info 'profile\package.json 还不存在（尚未初始化）。'
    }

    if ($null -ne $profilePkg) {
        try {
            if ($null -ne $profilePkg.dsh -and $null -ne $profilePkg.dsh.profile) {
                if ($null -ne $profilePkg.dsh.profile.bundles) { $bundles = @($profilePkg.dsh.profile.bundles) }
                if ($null -ne $profilePkg.dsh.profile.dependencies) {
                    $profileDependencyNames += @($profilePkg.dsh.profile.dependencies.PSObject.Properties | ForEach-Object { [string]$_.Name })
                }
            }
            if ($null -ne $profilePkg.dependencies) {
                $profileDependencyNames += @($profilePkg.dependencies.PSObject.Properties | ForEach-Object { [string]$_.Name })
            }
        } catch {
            Write-Warn ('解析 profile\package.json 内容失败：' + $_.Exception.Message)
        }
    }

    $inBundles = $false
    foreach ($b in $bundles) {
        if ([string]$b -ieq $pluginName) { $inBundles = $true }
    }
    if ($inBundles) {
        Write-Info ('profile 的 dsh.profile.bundles 已包含 ' + $pluginName + '（已登记启用）。')
    } else {
        Write-Info ('profile 的 dsh.profile.bundles 不含 ' + $pluginName + '（尚未登记安装）。')
    }

    $mobilePkgPath = Join-Path $profileDirText ('node_modules\' + $pluginName + '\package.json')
    $installedMobileVersion = $null
    if (Test-Path -LiteralPath $mobilePkgPath -PathType Leaf) {
        try {
            $mraw = [System.IO.File]::ReadAllText($mobilePkgPath, [System.Text.Encoding]::UTF8)
            $mjson = ConvertFrom-Json -InputObject $mraw
            if ($null -ne $mjson -and $mjson.version) { $installedMobileVersion = [string]$mjson.version }
        } catch {
            Write-Warn ('读取 node_modules\dsh-mobile\package.json 失败：' + $_.Exception.Message)
        }
    }
    if ($null -ne $installedMobileVersion) {
        Write-Info ('node_modules 里已安装的 dsh-mobile 版本：' + $installedMobileVersion)
    } else {
        Write-Info 'node_modules 里还没有 dsh-mobile。'
    }

    $isInstalled = $false
    if ($inBundles -and $null -ne $installedMobileVersion) {
        $cmpMin = Compare-DshVersion -Version $installedMobileVersion -Reference $minVersion
        if ($cmpMin -ge 0) { $isInstalled = $true }
    }
    $needInstall = $true
    if ($isInstalled -and (-not $Force)) { $needInstall = $false }

    if ($isInstalled -and (-not $Force)) {
        Write-Ok ('dsh-mobile 已安装：' + $installedMobileVersion + '（满足 >= ' + $minVersion + '），跳过重复安装。如需重装 / 升级请加 -Force。')
    } elseif ($isInstalled -and $Force) {
        Write-Warn ('dsh-mobile 已安装 ' + $installedMobileVersion + '，但指定了 -Force：将重新安装 / 升级到 ' + $targetVersion + '。')
    } elseif ($null -ne $installedMobileVersion -and (-not $inBundles)) {
        Write-Warn ('检测到 dsh-mobile ' + $installedMobileVersion + ' 的文件，但 profile 未登记启用：将重新安装并登记。')
    } elseif ($null -ne $installedMobileVersion) {
        Write-Warn ('已安装 dsh-mobile ' + $installedMobileVersion + '，低于最低要求 ' + $minVersion + '：将升级到 ' + $targetVersion + '。')
    } else {
        Write-Info ('dsh-mobile 尚未安装：将安装 ' + $targetVersion + '。')
    }
    Write-Host ''

    # ============================================================
    # 步骤 3：冲突检查（只警告，不动任何插件）
    # ============================================================
    Write-Step '步骤 3/7：检查其他远程类插件（只提示，不会自动停用或卸载）'
    $foundConflicts = @()
    foreach ($name in $conflictNames) {
        $hit = $false
        foreach ($b in $bundles) { if ([string]$b -ieq $name) { $hit = $true } }
        foreach ($d in $profileDependencyNames) { if ($d -ieq $name) { $hit = $true } }
        if ($hit) { $foundConflicts += $name }
    }
    if ($foundConflicts.Count -gt 0) {
        Write-Warn ('检测到其他远程类插件：' + ($foundConflicts -join '、'))
        Write-Warn '可能与 dsh-mobile 冲突，建议在 DSH 插件页停用它们，但本脚本不会自动动它们。'
        Write-Info '安装完成后如果手机连不上或 DSH 出现异常，请到 DSH 插件页手动停用上面这些远程类插件再试。'
    } else {
        Write-Ok '没有发现已知的其他远程类插件（dsh-jiuling-remote-desktop / ds-harness-remote / dsh-pocket / dsh-bridge）。'
    }
    Write-Host ''

    # ============================================================
    # 步骤 4：备份 profile 配置
    # ============================================================
    Write-Step '步骤 4/7：备份 profile 配置（package.json、cordis.patch.yml、pnpm-lock.yaml）'
    $backupRoot = Join-Path $localAppData 'DSH手机版\backups'
    $backupDir = Join-Path $backupRoot $stamp
    if ($DryRun) {
        Write-Info ('[DryRun] 将备份到：' + $backupDir)
        foreach ($f in $backupFileNames) {
            $src = Join-Path $profileDirText $f
            if (Test-Path -LiteralPath $src -PathType Leaf) {
                Write-Info ('  [DryRun] ' + $f + ' → ' + (Join-Path $backupDir $f))
            } else {
                Write-Info ('  [DryRun] ' + $f + ' 目前不存在（正式运行时会提示跳过）')
            }
        }
        Write-Info '  [DryRun] 不会实际创建备份目录或复制文件。'
    } elseif (-not $profileExists) {
        Write-Warn 'profile 目录不存在，没有可备份的文件（继续）。'
    } else {
        $copiedCount = 0
        try {
            foreach ($f in $backupFileNames) {
                $src = Join-Path $profileDirText $f
                if (-not (Test-Path -LiteralPath $src -PathType Leaf)) {
                    Write-Warn ('未找到 profile\' + $f + '，跳过备份。')
                    continue
                }
                if (-not (Test-Path -LiteralPath $backupDir -PathType Container)) {
                    [void](New-Item -ItemType Directory -Path $backupDir -Force -ErrorAction Stop)
                }
                $dst = Join-Path $backupDir $f
                Copy-Item -LiteralPath $src -Destination $dst -Force -ErrorAction Stop
                $copiedCount++
            }
        } catch {
            Write-Err ('备份 profile 失败：' + $_.Exception.Message)
            Write-Err '为安全起见已停止安装，没有改动任何插件或文件。请检查磁盘空间 / 权限后重试。'
            exit 1
        }
        if ($copiedCount -gt 0) {
            Write-Ok ('已备份 ' + $copiedCount + ' 个文件到：' + $backupDir)
        } else {
            Write-Warn '没有找到可备份的 profile 文件（继续）。'
        }
    }
    Write-Host ''

    # ============================================================
    # 步骤 5：安装 / 升级 dsh-mobile 插件
    # ============================================================
    Write-Step ('步骤 5/7：安装 / 升级插件 ' + $pluginName + '@' + $targetVersion)
    if ($SkipPlugin) {
        Write-Info '已指定 -SkipPlugin：跳过插件安装 / 升级。'
    } elseif (-not $needInstall) {
        Write-Ok ('已安装 ' + $pluginName + ' ' + $installedMobileVersion + '（>= ' + $minVersion + '），无需重复安装；如需重装请加 -Force。')
    } elseif ($DryRun) {
        Write-Info '[DryRun] 将执行命令：'
        Write-Info ('  "' + $dshCli + '" plugin --profile desktop add ' + $pluginName + '@' + $targetVersion)
        Write-Info ('  命令说明：用 DSH 自带的 CLI 给 desktop profile 添加 ' + $pluginName + ' 插件（内部调用 pnpm 下载安装）。')
        Write-Info '  正式运行时会联网下载插件包，可能需要 1~3 分钟。'
        Write-Info '  若正式运行时 DSH 桌面版正在运行且安装失败，脚本会提示你先完全退出 DSH 再重试。'
        Write-Info '  [DryRun] 不会实际执行这条命令。'
    } else {
        if (Test-DshRunning) {
            Write-Warn '检测到 DSH 桌面版正在运行：插件安装可能因文件占用而失败；若失败请完全退出 DSH 桌面版后重试。'
        }
        Write-Info ('执行："' + $dshCli + '" plugin --profile desktop add ' + $pluginName + '@' + $targetVersion)
        Write-Info '正在联网安装插件，可能需要 1~3 分钟，请耐心等待（不要关闭本窗口）……'
        $pluginExit = 1
        try {
            & $dshCli plugin --profile desktop add ($pluginName + '@' + $targetVersion)
            $pluginExit = $LASTEXITCODE
        } catch {
            Write-Err ('调用 DSH CLI 失败：' + $_.Exception.Message)
            $pluginExit = 1
        }
        if ($pluginExit -ne 0) {
            Write-Err ('插件安装 / 升级失败（CLI 退出码：' + $pluginExit + '）。')
            if (Test-DshRunning) {
                Write-Err '检测到 DSH 桌面版正在运行：请完全退出 DSH 桌面版（包括右下角托盘里的图标）后重试。'
            } else {
                Write-Warn '请检查网络连接（需要访问 npm 源）后重试；如果仍失败，可把安装日志发给开发者。'
            }
            if ($logPath.Length -gt 0) { Write-Info ('日志文件：' + $logPath) }
            exit 1
        }
        $newVersion = $null
        if (Test-Path -LiteralPath $mobilePkgPath -PathType Leaf) {
            try {
                $nraw = [System.IO.File]::ReadAllText($mobilePkgPath, [System.Text.Encoding]::UTF8)
                $njson = ConvertFrom-Json -InputObject $nraw
                if ($null -ne $njson -and $njson.version) { $newVersion = [string]$njson.version }
            } catch { $newVersion = $null }
        }
        if ($null -eq $newVersion) {
            Write-Err ('安装命令返回成功，但没有找到 ' + $pluginName + ' 的安装记录（' + $mobilePkgPath + '）。安装可能未生效，请重试或反馈。')
            exit 1
        }
        $cmpNew = Compare-DshVersion -Version $newVersion -Reference $minVersion
        if ($cmpNew -lt 0) {
            Write-Err ('装上的 ' + $pluginName + ' 版本是 ' + $newVersion + '，低于最低要求 ' + $minVersion + '。请重试；如仍失败请把日志发给开发者。')
            exit 1
        }
        Write-Ok ('插件安装成功：' + $pluginName + ' ' + $newVersion + '（满足 >= ' + $minVersion + '）。')
    }
    Write-Host ''

    # ============================================================
    # 步骤 6：下载手机端 APK
    # ============================================================
    Write-Step ('步骤 6/7：下载安卓手机端 APK（上游官方 ' + $apkVersion + '，变体：' + $ApkVariant + '）')
    if ($SkipApk) {
        Write-Info '已指定 -SkipApk：跳过 APK 下载。'
        Write-Info ('以后需要时可单独运行："' + $downloadScript + '" -Variant ' + $ApkVariant)
    } elseif ($DryRun) {
        Write-Info '[DryRun] 将执行：'
        Write-Info ('  & "' + $downloadScript + '" -Variant ' + $ApkVariant)
        Write-Info ('  下载地址：' + $apkUrl)
        Write-Info ('  保存为：' + $apkDestPath)
        $hashState = '仓库的 apk-sha256.txt 中没有 ' + $ApkVariant + ' 的有效哈希记录'
        if (Test-Path -LiteralPath $hashFile -PathType Leaf) {
            try {
                $hlines = [System.IO.File]::ReadAllLines($hashFile, [System.Text.Encoding]::UTF8)
                foreach ($hl in $hlines) {
                    $ht = $hl.Trim()
                    if ($ht.Length -eq 0) { continue }
                    if ($ht.StartsWith('#')) { continue }
                    $hparts = $ht -split '\s+'
                    if ($hparts.Count -ge 2 -and $hparts[0].Trim().ToLowerInvariant() -eq $ApkVariant.ToLowerInvariant()) {
                        if ($hparts[1].Trim() -match '^[0-9a-fA-F]{64}$') {
                            $hashState = 'apk-sha256.txt 中已有 ' + $ApkVariant + ' 的哈希记录（下载后会比对）'
                        }
                    }
                }
            } catch { }
        }
        Write-Info ('  校验：' + $hashState + '。无记录时会提示"未能验证哈希，已记录本次哈希"并保留 APK。')
        Write-Info '  [DryRun] 不会实际下载文件。'
    } else {
        $apkExit = 1
        try {
            & $downloadScript -Variant $ApkVariant
            $apkExit = $LASTEXITCODE
        } catch {
            Write-Err ('调用下载脚本失败：' + $_.Exception.Message)
            $apkExit = 1
        }
        if ($apkExit -ne 0) {
            Write-Err ('APK 下载或校验失败（下载脚本退出码：' + $apkExit + '）。')
            if ($SkipPlugin) {
                Write-Info '插件步骤本次被跳过；修好网络后重新运行本安装器即可。'
            } else {
                Write-Info '插件部分已完成；修好网络后重新运行本安装器即可（已安装的插件会自动跳过，也可加 -SkipPlugin）。'
            }
            if ($logPath.Length -gt 0) { Write-Info ('日志文件：' + $logPath) }
            exit 1
        }
        if (-not (Test-Path -LiteralPath $apkDestPath -PathType Leaf)) {
            Write-Err ('下载脚本显示成功，但没有找到 APK 文件：' + $apkDestPath + '。请检查后重试。')
            exit 1
        }
        Write-Ok ('APK 已准备好：' + $apkDestPath)
    }
    Write-Host ''

    # ============================================================
    # 步骤 7：接下来三步
    # ============================================================
    Write-Step '步骤 7/7：接下来三步（照着做就能用手机连上电脑）'
    Write-Host ''
    Write-Info '第 1 步：完全退出 DSH 桌面版，再重新打开。'
    Write-Info '         （右下角托盘里的 DSH 图标也要右键退出；重新打开后，新插件才会加载生效。）'
    Write-Info '第 2 步：在 DSH 里打开「移动访问」（或侧边栏里的入口），选择连接通道：'
    Write-Info '         · 在家（手机和电脑连同一个 WiFi）→ 选「局域网」，最简单，推荐先试。'
    Write-Info '         · 出门（手机流量或外面的 WiFi）→ 首选「iroh」（免账号；手机上需安装 iroh 完整版 APK：安卓 10+，64 位）。'
    Write-Info '         · iroh 不通时的备选 → 「cpolar」（免费版需要注册账号并实名认证，速度约 1 Mbps）。'
    Write-Info '         · 「cloudflared 快速隧道」在本机实测不可靠（容易 429 / 超时），仅可尝试，不作正式方案。'
    Write-Info '第 3 步：把 APK 传到安卓手机并点击安装（需允许「安装未知来源应用」），然后扫描 DSH「移动访问」页面上的二维码完成配对。'
    if ($SkipApk) {
        Write-Info ('         （本次跳过了 APK 下载；需要时单独运行 scripts\download-apk.ps1 -Variant ' + $ApkVariant + '，默认保存到 ' + $apkDestPath + '）')
    } elseif ($DryRun) {
        Write-Info ('         [DryRun] 正式运行时会下载 APK 到这里：' + $apkDestPath)
        Write-Info '         [DryRun] 本次演练没有下载任何文件、没有安装插件、没有备份、没有写日志。'
    } else {
        Write-Info ('         APK 位置：' + $apkDestPath)
    }
    Write-Host ''
    if ($logPath.Length -gt 0) { Write-Info ('本次安装日志：' + $logPath) }
    if ($DryRun) {
        Write-Ok '演练完成：环境检查通过，未做任何改动。去掉 -DryRun 正式运行即可开始安装。'
    } else {
        Write-Ok '全部完成！'
    }
    exit 0
} finally {
    if ($transcriptStarted) {
        try { Stop-Transcript -ErrorAction SilentlyContinue | Out-Null } catch { }
    }
}
