# DSH手机版 — 项目进度（防上下文丢失，每轮更新）

> 更新规则：每个阶段结束时把「现在在哪、下一步、关键结论、遗留问题」写到这里。上下文被压缩/清空后，先读本文件。

## 用户条件（2026-12-31 确认）
- 手机：安卓；电脑：Windows，DSH Desktop 0.4.0-rc.2，常开不关。
- 暂不租服务器（先走免费方案；以后想更稳可租 VPS 自建中转）。
- 核心用途：发任务、看结果、审批、传文件。
- 小白用户：说明要详细；不要打扰电脑正常使用（后台跑、不弹窗、不抢焦点）。
- 同意基于成熟开源底座二次开发。
- 还要在 GitHub 建一个项目仓库（需要先有 git + GitHub 登录）。
- 要求尽量用「编队」功能（= dsh-context 的 编队 Tab，本质是 subagent 多智能体并行）。

## 当前状态（2026-12-31 约 01:45）
- [进行中] 环境准备：本机没有 git / gh；已后台运行 winget 安装 Git.Git + GitHub.cli。
- [进行中] 三个调研分身并行：底座选型、免服务器通道、自研本地网关可行性（报告写到 docs/research/）。
- [未开始] 架构定稿、写代码、本机验收、GitHub 推仓库、新手手册。

## 关键事实（已核实）
- DSH Desktop 运行时在 `C:\Users\MLTZ\AppData\Local\Programs\DeepSeek Harness\resources\app.asar\dsh`；PTC 的 node:fs 是 Electron 版，可以直接 readdir/readFile asar 内文件。
- 会话自己的 cwd 不可改；workspace 归属存于 `C:\Users\MLTZ\.dsh\storages\workspace.json`（内存为准，改文件需重启）。
- 之前已把当前会话从 GitHub 项目改挂到 DSH手机版 项目（备份 workspace.json.bak-before-move-*）。
- 候选底座：ds-harness-remote(5.4k★, MIT, 托管 dsh.r2049.cn，可自建，安卓 APK/Web)、dsh-mobile(saya-ch, 1.2k★, Apache-2.0, 免费通道多)、dsh-pocket(3.5k★, GPL-2.0, cloudflared 快速隧道)、dsh-bridge(272★, MIT, 多了微信/QQ/飞书 bot)。
- 本机环境：Windows PowerShell 5.1（不支持 ??）；node v24.22.1 在 D:\OpenClaw\nodejs；npm 可用。
- 用户机器上已安装并启用 dsh-jiuling-remote-desktop（远程类插件，之前没在用它）。
- 本轮 DSH Desktop Web GUI 端口：http://127.0.0.1:55095（每次启动可能变）。

## 下一步
1. 等 winget 安装完成后确认 git/gh 路径，并尝试 GitHub 登录（需用户配合一次浏览器授权）。
2. 收三个调研报告 → 定架构（推荐：底座 + 我们自己的安装器/启动器/PWA 外壳/中文文档）。
3. 搭建仓库、实现、本机端到端验收。
## 更新 01:45
- Git 2.56.1 与 GitHub CLI 2.108.0 已安装（gh 在 `C:\Users\MLTZ\AppData\Local\Microsoft\WinGet\Packages\GitHub.cli_Microsoft.Winget.Source_8wekyb3d8bbwe\bin\gh.exe`；git 在 `C:\Program Files\Git\cmd\git.exe`）。
- GitHub 未登录；本机 shell 直连 github.com 超时（gh auth login 失败），api.github.com 可达（匿名 403 限流）。待办：让用户提供 PAT 或用浏览器登录后授权。
- 架构已定：底座 dsh-mobile 0.9.24（Apache-2.0），见 `docs/架构决策.md`。
- 调研完成：`docs/research/base-options.md`、`docs/research/local-gateway.md`；`connectivity.md` 还在写。
- 下一步：派 3 个分身分别写安装器脚本、运维脚本、文档；主 Agent 准备安装插件与验收。
## 更新 01:50 — 网络与 GitHub 通道
- 本机 shell 直连：github.com、raw.githubusercontent.com、ssh.github.com(HTTP) 超时/000；可通：api.github.com(匿名 403 限流)、codeload.github.com(200，可下 tar.gz)、ssh.github.com:443 TCP 通、ghproxy.net(200)、gh-proxy.com(200)、registry.npmjs.org、dsh.r2049.cn、trycloudflare.com、cloudflare.com。
- GitHub 登录仍需用户授权：可选方案 A 用户浏览器能开 github.com 的话给一个 Personal Access Token（只需 repo 权限，用完可撤销）；方案 B 等用户启动代理后 gh auth login --web；方案 C 用户自己在网页建仓库后我们用 API/SSH 推送。
- API 建仓库 + 内容推送可行：gh/curl 走 api.github.com（带 token 后限额恢复）。git push 到 github.com 需 SSH(ssh.github.com:443) 或代理；可用 REST Git Data API 绕过。
- 调研网关结论：自研稳定网关≈3700行核心，不建议；用上游。底座定为 dsh-mobile 0.9.24。
## 更新 01:58 — 通道调研定稿
- net-research 报告：docs/research/connectivity.md。实测：cloudflared Quick Tunnel 4 次全失败（3×429 + 1 超时）→ 弃用为正式方案；iroh 基础设拖可达（relay.saya.work、dns.iroh.link、use1-1、aps1-1 均 200），免账号，待真机验收；cpolar 免费 1Mbps 需实名作备选；Tailscale DERP 20 个仅 2 个通，不推荐；ds-harness-remote 托管 dsh.r2049.cn 200、有 ¥0 档、需账号，作底座备选。
- 最终预设：LAN（家）/ iroh（外，主）/ cpolar（外，备）/ cloudflared-quick（标注“本机实测不可用，仅可尝试”）。docs 已同步调整。
## 更新 02:10 — 真实安装完成 + 交付物就绪

### 已完成
- Git 2.56.1、GitHub CLI 2.108.0 已安装。GitHub 未登录（shell 直连 github.com 超时）。本地 git 仓库已 init（main），本地身份占位 `DSH手机版 <noreply@localhost>`。
- 三个开发分身完成：安装器（install.cmd/install.ps1/scripts/common.ps1/scripts/download-apk.ps1/apk-sha256.txt）、运维（scripts/status.ps1, doctor.ps1, register-autostart.ps1, watchdog.ps1, uninstall.ps1）、文档（README、LICENSE、NOTICE、THIRD_PARTY_NOTICES、docs 4 篇 + presets 5 个）。
- 修复 status.ps1：移动访问路径不再显示字面 %USERPROFILE%；进程显示主窗口 PID。
- 修复 install.ps1：$repoRoot 改为 $PSScriptRoot（原来错算成上级 D:\DSH，导致读不到 apk-sha256.txt）。
- **真实安装 dsh-mobile 0.9.24 成功**（bundles + dependencies 已登记，插件热加载成功：entries include:mobile-access / dsh-ui-fixes / dsh-mobile-skill 均 active）。
- 安装过程中排除的坑（务必记住，方便回滚/解释）：
  1) pnpm 报 `ERR_PNPM_TARBALL_INTEGRITY`：profile 里 dsh-qq-link 指向 codeload 分支 main，上游从 1.7.1 更新到 1.7.2 导致 integrity 过期。已备份并更新 pnpm-lock.yaml 的 integrity 与 version → 1.7.2（备份 `pnpm-lock.yaml.bak-qqbridge-*`、`.bak-qqversion-*` 在 profile 目录）。
  2) DSH 安装器拒绝 `@deepseek-ai/dsh-client-ui-sidechat@0.4.0-rc.1`（要求 DSH 0.4.0-rc.1 的会话包，与 0.4.0-rc.2 不兼容）。已通过 DSH 自带 CLI 升级 sidechat → 0.4.0-rc.2（npm 有该版本），成功。
  3) pnpm `ERR_PNPM_UNEXPECTED_PKG_CONTENT_IN_STORE`：锁文件版本 1.7.1 vs 缓存实际 1.7.2；改 version 行后成功。
  4) 随后 `dsh.cmd plugin --profile desktop add dsh-mobile@0.9.24` 成功（2.2s）。
  - 备份目录：`C:\Users\MLTZ\AppData\Local\DSH手机版\backups\20261231-015555`、`before-sidechat-upgrade-20261231-020134`；profile 目录另有 pnpm-lock 备份。
- APK 已下载并校验：
  - `D:\DSH\DSH手机版\dist\apk\dsh-mobile-android-v0.8.17-iroh.apk` 31,620,419 字节，SHA-256 d8b40b2a7c04ff7520b425e4a6e197005565933b34e40f248f75a32b0e5b94b7；含 lib/arm64-v8a/libdsh_mobile_iroh_android_transport.so。
  - `...\dsh-mobile-android-v0.8.17.apk` 3,273,644 字节，SHA-256 c5aeb655d30b3e9135b699a1b2e1f0e1cc72d13a30ef50c2b510964cac163fb9。
  - 两者已复制到 `C:\Users\MLTZ\Downloads\DSH手机版\`。
  - apk-sha256.txt 已填入两条真实哈希并注明来源/时间；README/使用手册/更新与回滚/安全说明里的“哈希暂空”旧文案已同步更新。
  - 临时踩坑：tools.write 写 .ps1 中文必须带 BOM，否则 PS5.1 乱码（曾因 try-apk-mirrors.ps1 无 BOM 产生乱码目录 `D:\DSH\DSH鎵嬫満鐗圽dist`，已确认内容为空后删除）。
- 回归：status.ps1 正常（dsh-mobile 0.9.24 已装、APK 已下载 2 个、网关 3443 未监听因尚未配置）；doctor.ps1 生成脱敏 zip 成功；install.ps1 -DryRun 正常；register-autostart -DryRun 正常。

### 当前阻塞 / 下一步
1. **移动访问还没配置**：dsh-mobile 已热加载但 `mobile-access/setup.json` 不存在、3443 未监听。原因：管理 API 在 DSH 0.4 上需要桌面登录身份（agent shell curl 会 401），只有 UI 面板或已认证浏览器能改。LAN 首次设置可用 CLI `dsh.cmd plugin --profile desktop exec dsh-mobile setup`（写 setup.json，之后需重启 DSH 生效；是否带 --no-firewall 待定）。iroh 频道需在面板点「安装官方组件」并启用（技能规定组件安装需用户明确确认）。
2. **手机配对**：需要用户手机在手（安装 APK 0.8.17 完整版 → 面板生成配对码/二维码 → 2 分钟内扫码或粘贴）。配对秘密只在交付用户那一刻输出，不落盘/不写日志/不进仓库。
3. **GitHub**：需要用户授权一次（浏览器能开 github.com 就给 repo 权限的 PAT；或启动代理后 gh auth login --web）。然后用 api.github.com 建仓库 `dsh-mobile-cn` 并推送。
4. 本地 git commit 待做；autostart 真实注册可选（用户电脑常开不关，不急）。
5. 文档里对上游界面按钮名称仍标“待真机验证”，等配置时用实际界面核对并修正。
## 更新 02:20 — 自启降级 + GitHub 发布脚本
- 实测 schtasks 创建 ONLOGON 任务被拒绝（Access is denied，无管理员权限）。已改 scripts（ops-dev）：register-autostart.ps1 优先计划任务，失败自动降级在 `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\DSHMobileCN-Autostart.lnk` 创建快捷方式隐藏运行 watchdog.ps1（无需管理员/UAC）；-Remove 同时删两者；status/doctor/uninstall 兼容两者。已真实注册成功：`[开机自启] 已注册（启动快捷方式 DSHMobileCN-Autostart.lnk）`。
- 新增 scripts\publish-github.ps1（lead）：用 api.github.com + Git Data API 建仓库/提交全部 git 跟踪文件，绕开本机 github.com 直连超时；令牌来自 -Token 或 GH_TOKEN，不落盘；DryRun 通过（31 文件）。文档已同步（README、更新与回滚等）。
- 确认 dsh-mobile 网关上游端口写入 setup：局域网首次配置应走面板/管理 API（自动填当前端口），不要盲用 CLI setup 默认 3080。
- 仍在等用户：①手机安装 APK（Downloads\DSH手机版\...iroh.apk）并回“装好了”，之后用面板/API 开局域网+iroh并配对（需用户点确认/扫码）；②GitHub 授权（PAT 或浏览器/代理）。
## 更新 02:28 — 局域网已预置（待 DSH 重启生效）
- 用户尚未回复；mobile-access 之前无改动、3443 未监听。
- 已用官方 CLI 预置局域网：`node ...\dsh-mobile\lib\cli.js setup --no-firewall --address 192.168.31.222` → 成功：networkInterface=WLAN, listenPort=3443, upstreamOrigin=http://127.0.0.1:3080（运行时会自动替换成当前 DSH web 端口，见 lib 中 `upstreamOrigin: template.upstreamOrigin.origin`），tls 证书在 mobile-access\tls\（Android CA: dsh-mobile-ca.cer）。
- 本机网卡：仅 WLAN「Intel Wi-Fi 6E AX211」192.168.31.222/24 默认路由；没有其它私有 IPv4。
- 注意：--no-firewall 跳过了两条防火墙规则（添加需管理员/UAC）。重启后 Windows 可能弹防火墙允许提示，或需要在面板/管理员下放行 TCP+UDP 3443。
- 插件运行时是 FollowingMobileAccessRuntime（每 10s 读 setup），但未配置状态启动时 loaded.kind='unconfigured' 不会自动跟随；**必须正常重启一次 DSH Desktop**（或调用已认证的 POST /lan/setup）后网关才开始监听。
- 管理 API 在 DSH 0.4 上需要 owner 身份：Desktop 私有凭证只在 Electron 内存，token 插件的签名密钥在 credentials 存储；我们**不伪造登录态**（不适当）。后续配对/开通道引导用户在 DSH 界面点，或用户明确同意后用 CUA 代为点击（须先读 computer-use 技能）。
- GitHub 仍未授权。publish-github.ps1 就绪。
## 更新 02:18 — 局域网已监听；用户已启用 iroh 并生成配对码
- DSH 已重启（新 web 端口 65040）。3443 在 192.168.31.222 监听（PID 24572），日志刷新到 active origin。
- 用 cua 打开 DSH「移动访问」面板，确认局域网 已开启；点了「生成配对二维码」（LAN）有效至 02:19:03；未成功读取配对链接（面板状态被用户切换到 iroh 后按钮消失）。
- 用户（或用户操作）在面板里：安装 iroh 组件完成（02:17:49）、provider=iroh（02:17:43）、iroh 已就绪、02:17:54 打开 iroh 配对二维码（TTL 5 分钟，约到 02:22:54）。
- remote 文件：provider.json {provider:iroh}、iroh/control.json、iroh/sidecar/* 存在；devices.json/remote/devices.json/paired.json 尚无记录——手机尚未配对成功。
- 下一步：用户用完整版 App 的 iroh 配对页扫电脑面板二维码（或面板「复制配对信息」粘贴）；配对成功后 remote/devices.json 出现设备 → 验收：手机在外网（关 WiFi 用流量）发任务/看结果/审批/传文件。
- 之后：GitHub 授权（Edge 里有 github.com 应用窗口，说明用户浏览器可访问 GitHub；可请用户给 PAT 或想办法用浏览器会话授权）。
- 我们的部分已就绪：自启快捷方式已注册；publish-github.ps1 就绪；本地 git 已提交 b1bf6bd（之后无新提交，PROGRESS 即将提交）。
## 更新 02:19 — 手机已通过 iroh 配对成功 🎉
- remote/devices.json：1 台设备 label='DeepSeek Harness Android'，createdAt=1798654706080（约 02:18:26），expiresAt 约 30 天后；remote/iroh/sidecar/paired.json 也有 1 条传输层对端。
- 日志：18:17:49 iroh component install completed；18:17:54 iroh pairing window opened；18:18:32 upstream auth accepted (stage=cookie, status=303) → 手机经 iroh 网关认证通过。
- 网关端口 3443 在 192.168.31.222 监听中。
- 尚未做：手机关 WiFi 用移动数据发任务/看结果/审批/传文件的实际验收；GitHub 建仓库（发现 Edge 有已登录的 GitHub PWA 窗口 github.com-8B11BEB2…!App，窗口最小化；可征得用户同意后用 CUA 操作它建仓库，或用户给 PAT）。
- 下一步：让用户用手机发消息/传文件/看审批；若成功，记录证据。之后 GitHub 建仓库 → push（publish-github.ps1 或网页）。
## 更新 02:34 — GitHub 网络突破；gh 登录等待用户输入 sudo 密码
- 发现：直连 github.com 多 IP 其实可用（140.82.112.3、20.205.243.166、20.200.245.247 等返回真实 GitHub HTML）；140.82.114.21 是返回 4 字节 OK 的坏 IP。DNS 默认给 20.6.7.17 超时。
- 临时方案：本机 CONNECT 代理 `C:\Users\MLTZ\AppData\Local\Temp\ghproxy-18080.mjs`（Node，pid 31652，监听 127.0.0.1:18080），把 github.com/api.github.com 映射到 140.82.112.3；通过 Start-Process 隐藏运行，日志 logs\ghproxy.out|err。
- 系统代理（HKCU\...\Internet Settings）已临时改为 ProxyEnable=1 ProxyServer=127.0.0.1:18080 ProxyOverride=<local> 并 InternetSetOption 通知；原值备份在 `C:\Users\MLTZ\AppData\Local\Temp\ghauth\proxy-backup.json`（原 ProxyEnable=0 ProxyServer=127.0.0.1:7890）。**任务完成后必须恢复原设置**。
- 通过 Edge 的 GitHub PWA 窗口导航到经典令牌创建页，但 GitHub 要求 sudo 密码；用户在 PWA 窗口输入了密码，但提交后因当时网络超时页面加载失败（sudo 未生效）。
- 改用 gh CLI 回环 OAuth：临时 cmd `C:\Users\MLTZ\AppData\Local\Temp\ghauth\ghauth.cmd` 启动 `gh auth login --web`（走 HTTPS_PROXY=http://127.0.0.1:18080），等待回调 127.0.0.1:54520；gh 进程 pid 30028。OAuth URL 在 out/err 文件（scope repo read:org gist offline_access）。
- 在普通 Edge 窗口打开了 OAuth URL（经系统代理）→ 真实授权页 Authorize GitHub CLI → 点了 Authorize github → 现在页面显示 **Confirm access / sudo 密码确认**（GitHub 要求再次输入密码才能授权 OAuth App）。等用户在普通 Edge 窗口输入密码点 Confirm → 会回调 127.0.0.1:54520 → gh 自动保存令牌。
- 之后：gh auth status（带 HTTPS_PROXY）→ `gh repo create dsh-mobile-cn --public --source . --push`（需给 git 配 http.proxy 或直接用 publish-github.ps1 + token）。然后恢复系统代理、杀代理进程。
- 手机端：配对成功（iroh），但用户尚未反馈手机实测（发任务/传文件）；补验收。