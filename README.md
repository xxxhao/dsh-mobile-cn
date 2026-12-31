# DSH手机版

> 用手机远程使用电脑上的 DeepSeek Harness：发任务、看结果、审批、传文件。给编程小白准备的 Windows 一键安装外壳。

**一句话简介**：用三个步骤把电脑上的 DeepSeek Harness（以下简称 DSH）扩展到安卓手机——不用公网 IP、不用买域名、不用租服务器。

**适用人群**：家里的 Windows 电脑经常开着、想在安卓手机上继续用 DSH 的人；不想研究网络原理、希望装完扫码就能用的小白。

---

## 它是什么 / 不是什么

**它是什么**
- 一个基于开源项目 [dsh-mobile](https://github.com/saya-ch/dsh-mobile)（saya-ch，Apache-2.0）的**新手外壳**：提供 Windows 一键安装脚本、状态面板、脱敏诊断包、后台守护与登录自启、通道预设和中文文档。
- 负责替你：把 dsh-mobile 插件装进 DSH Desktop（通过 DSH 自带命令行，不手改配置）、下载并校验官方安卓 APK、引导你选通道。
- 手机端就是 dsh-mobile 的官方安卓 App（0.8.17），或手机浏览器打开的移动页面。

**它不是什么**
- **不重写远程协议、网关或手机 UI**——这些由上游 dsh-mobile 提供，我们只是把它变得好装、好选、好排查。
- **不需要租服务器、买域名或申请公网 IP**；电脑也不用改路由器。
- **不是 DeepSeek 官方产品**，是社区衍生作品；上游 dsh-mobile 也不是 DeepSeek 官方安卓应用。
- **电脑关机或 DSH 没运行时用不了**——手机连的是你电脑上的 DSH，不是云端。

## 功能亮点

- **安卓 App / 手机浏览器**都能用；在手机上看到同一份会话、工作区和消息，实时同步（能力由上游提供）。
- **发任务、看结果、审批、传文件**：在手机上继续电脑端的对话，处理提问/审批卡片，预览和分享文件。
- **多通道**：在家用局域网；出门首选 iroh 加密直连（打不通时自动走中继）；iroh 不行时用 cpolar 免费版备选；cloudflared 快速隧道只作兜底尝试（本机实测失败率高）。上游面板还带 Tailscale Funnel、自建 FRP、自有反向代理等，本外壳默认不替你配置。
- **新手外壳**：安装前预检、自动备份 profile、APK 下载与 SHA-256 校验、中文状态面板、一键生成脱敏诊断包、后台守护与自启、可回退的卸载。

## 工作原理（文字图）

```
手机 App / 手机浏览器（PWA）
        |
        +-- 在家：局域网 HTTPS（同一个 WiFi / 手机热点）
        +-- 出门（主）：iroh 端到端加密直连（打不通时走中继）
        +-- 出门（备）：cpolar 免费版（远程 HTTPS，地址可能变）
        +-- 仅尝试：cloudflared 快速隧道（临时随机 HTTPS 地址，本机实测申请失败）
        |
        v
DSH Desktop 里的 dsh-mobile 网关（默认本机 127.0.0.1:3443，设备配对后才能进入）
        |  回环代理
        v
DSH（DeepSeek Harness）的会话、工作区、消息和工具
```

> 提示：电脑端「移动访问」面板里的按钮和入口名称以上游 dsh-mobile 0.9.24 的实际界面为准，本文档中的名称按上游 README 整理，**待真机验证**。

## 前置条件

| 项目 | 要求 |
| --- | --- |
| 电脑系统 | Windows 10 / 11（x64） |
| DSH | DSH Desktop **0.4.0-rc.2**（本机基线；dsh-mobile 0.9.23 起声明支持 DSH 0.4 支持窗口） |
| 手机 | 安卓 10 及以上（App），或任意现代手机浏览器 |
| 电脑状态 | **保持开机、不休眠**，DSH 保持运行（网关跑在 DSH 进程里） |
| 网络 | 电脑能访问 npm 与 GitHub（首次安装、下载 APK/通道组件需要）；不需要公网 IP、不用改路由器 |

## 三步上手

### 第 1 步：在电脑上安装

双击项目文件夹里的 `install.cmd`；或者在 PowerShell 里运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

脚本会：检查环境 → 备份 DSH profile（到 `%LOCALAPPDATA%\DSH手机版\backups\时间戳\`）→ 用 DSH 自带命令行安装 `dsh-mobile@0.9.24` → 下载安卓 APK 并校验 SHA-256 → 打印下一步。只想检查、不改动任何东西时加 `-DryRun`（不写日志、不备份、不装插件、不下载）：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
```

### 第 2 步：重启 DSH，打开「移动访问」

从应用菜单**正常退出** DSH Desktop 再打开。然后在 DSH 里打开 **移动访问**（上游面板通常位于左下角），按场景选通道并生成二维码：

- 在家：选 **局域网**，点开启后点「生成配对二维码」。
- 出门（主方案）：选 **iroh**，先点「安装官方组件」等就绪，再点「生成 iroh 配对二维码」（或复制配对信息）。
- 出门（备选）：选 **cpolar**，点「安装官方组件」，按提示登录 cpolar 控制台取得 Authtoken，粘贴后保存并连接，再生成二维码（需注册 cpolar 账号，官方条款要求实名；免费版约 1 Mbps、地址会变）。
- 仅尝试：选 **cloudflared 快速隧道**，点「安装官方组件」，等就绪后生成配对二维码（本机调研 4 次申请地址均失败，不保证可用）。

> 入口名称和按钮文案以上游实际界面为准，**待真机验证**。

### 第 3 步：手机装 APK、扫码配对

- 安卓 10+ 手机安装上游官方 APK：日常推荐**完整版**（文件名带 `-iroh`，约 31.6 MB，支持 iroh，需 arm64-v8a/x86_64）；不支持 iroh 或较老的设备用**兼容版**（约 3.3 MB）。安装脚本会把 APK 下载到 `%USERPROFILE%\Downloads\DSH手机版\`（以脚本输出为准；`scripts\status.ps1` 的 `[APK]` 行可看到是否已下载）。
- 打开 App，选择「局域网访问」或「远程访问」（iroh 用 iroh 专用配对页），扫电脑上的二维码或粘贴配对码。
- 没有安装 APK 也可以用手机浏览器：在电脑面板点「复制配对链接」，在手机浏览器打开（iroh 不支持浏览器）。

## 选通道建议

**通道优先级：局域网（在家）→ iroh（出门，主）→ cpolar（出门，备）→ cloudflared 快速隧道（仅尝试）**。

| 优先级 | 场景 | 推荐通道 | 手机端要求 | 说明 |
| --- | --- | --- | --- | --- |
| 1 | 在家 / 同一 WiFi 或热点 | **局域网** | App 或浏览器 | 延迟最低，私有证书；离开这个网络就用不了 |
| 2 | 出门 / 任意网络 | **iroh**（主方案） | 安卓 10+、arm64-v8a/x86_64、**完整版 APK**（`-iroh.apk`） | 免账号、免实名；端到端加密，默认走 iroh/n0 公共中继，尽力而为、无 SLA；不支持浏览器/iOS/鸿蒙/32 位/兼容版；VPN、代理、校园网或企业网可能阻断，需真机验证 |
| 3 | 出门 / iroh 不通时 | **cpolar 免费版**（备选） | App 或浏览器 | 需注册 cpolar 账号（官方条款要求实名）；免费版约 1 Mbps、随机地址、重启后可能变；上游面板自带，本外壳不默认配置 |
| 4 | 仅尝试 / 临时 | **cloudflared 快速隧道** | App 或浏览器 | 免账号；地址随机、每次重连都可能变；官方定位测试用途、有限流、不支持 SSE；**本机实测 4 次申请地址全失败（3×429 + 1 超时）**，维护者称长期使用常断连——**不保证可用，不要当长期方案** |
| 以后可选 | 长期固定地址 | Cloudflare 命名隧道 | App 或浏览器 | 需 Cloudflare 账号 + 自己的域名（域名通常要钱）；维护者称长期最稳；本外壳暂不配置 |

**请记住**：免费通道没有 SLA，可能限流、变慢、断连或换地址；地址变化后需要在手机 App 里重新扫当前二维码（不需要清除 App 数据）。如果 iroh 在你的网络长期不通、又不满意 cpolar 的速度，可考虑整体换用 `ds-harness-remote`（另一个开源底座，需第三方账号登录，详见 [docs/常见问题.md](docs/常见问题.md)）。

## 日常命令

在 `DSH手机版` 文件夹打开 PowerShell，执行：

| 想做的事 | 命令 |
| --- | --- |
| 查看状态（只读，不显示令牌/配对码） | `powershell -ExecutionPolicy Bypass -File .\scripts\status.ps1` |
| 生成脱敏诊断包（排查问题时发给协助者） | `powershell -ExecutionPolicy Bypass -File .\scripts\doctor.ps1`（zip 在 `%LOCALAPPDATA%\DSH手机版\diagnostics\`） |
| 注册登录自启守护（后台保活，不弹窗） | `powershell -ExecutionPolicy Bypass -File .\scripts\register-autostart.ps1`（普通用户即可、不需管理员、不弹 UAC；优先创建当前用户的计划任务，无权限时自动改用启动文件夹快捷方式 `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\DSHMobileCN-Autostart.lnk`，隐藏运行 `watchdog.ps1`；移除加 `-Remove`，同时删除计划任务与启动快捷方式；只看不做加 `-DryRun`） |
| 卸载 | `powershell -ExecutionPolicy Bypass -File .\scripts\uninstall.ps1`（默认只移除自启项（计划任务和/或启动快捷方式）与守护；加 `-RemovePlugin` 才卸载插件；加 `-PurgeData` 才清理数据且先备份到项目 `backups\purge-时间戳`；加 `-DryRun` 只打印不执行；每步会确认，`-Force` 跳过确认） |
| 安装器参数 | `install.ps1 -DryRun` 只检查不改动；`-SkipPlugin` 跳过插件（只检查并下载 APK）；`-SkipApk` 跳过 APK（只检查并安装插件）；`-ApkVariant iroh`（默认，完整版）或 `compat`（兼容版）；`-Force` 即使已安装 dsh-mobile（≥0.9.23）也强制重装/升级到 0.9.24 |
| 只下载 APK | `powershell -ExecutionPolicy Bypass -File .\scripts\download-apk.ps1 -Variant iroh`（可选 `compat`、`-OutDir 目录`、`-DryRun`） |

**升级提示**：本外壳脚本**暂不自动升级**上游插件或 APK；升级与回滚方法见 [docs/更新与回滚.md](docs/更新与回滚.md)。

### 发布/同步到 GitHub（仅维护者，可选）

`scripts\publish-github.ps1` 只用于**维护者**把本仓库**已跟踪的文件**发布/同步到 GitHub（通过 GitHub REST API `api.github.com`，绕开本机 github.com 直连超时；默认仓库名 `dsh-mobile-cn`、公开；仓库已存在则追加一次提交）。普通使用者不需要运行它。

```powershell
$env:GH_TOKEN = 'ghp_xxx'   # 发布时临时提供，不要写进仓库/脚本/文档
powershell -ExecutionPolicy Bypass -File .\scripts\publish-github.ps1            # 正式发布/同步
powershell -ExecutionPolicy Bypass -File .\scripts\publish-github.ps1 -DryRun    # 先演练：只检查本地文件，不联网不推送
```

- 选项：`-Private` 建私有仓库、`-RepoName 名称`、`-Token`（不推荐，命令行会留历史）；令牌也可从环境变量 `GH_TOKEN` / `GITHUB_TOKEN` 读取，脚本不写入文件或日志。
- **令牌只在发布时临时提供一次，用完立即在 GitHub 设置里撤销；不要把令牌写进仓库、脚本或文档**，也不要提交凭据文件（脚本会做敏感文件自检，发现疑似敏感文件即中止）。
- 需要本机有 `git`（用于列出已跟踪文件）。

## 安全须知（务必读）

- **配对设备 = 完全信任**：配对后手机可以操作你电脑上的 DSH（发消息、审批、读写工作区文件等，权限范围与上游/DSH 一致）。不要把手机借给不可信的人。
- **二维码、配对链接、配对码、设备令牌都是钥匙**：不要截图发群、不要发给别人。配对码有有效期，过期重新生成即可。
- **手机丢了**：立刻在电脑端「移动访问 → 设备」里撤销该设备（上游说明：撤销会永久删除该设备记录，旧令牌随即失效）。
- **局域网只在可信网络开启**；不用远程访问时在面板里关掉。
- **APK 来源**：只用上游官方 Release（或本仓库 Release 的镜像，如提供）并核对 SHA-256；不要安装来源不明的安装包。
- **关于哈希预置**：仓库根 `apk-sha256.txt` 已填入 0.8.17 两个 APK 的 SHA-256 基线（2026-12-31 从上游 GitHub Release 资源经镜像下载、文件大小与上游 Content-Length 一致后在本机计算；上游 Release 未单独发布 `.sha256` 文件）。`scripts/download-apk.ps1` 会自动比对，不符即报错删除；若上游以后公布官方摘要，以官方为准并更新该文件。详见 [docs/安全说明.md](docs/安全说明.md)。
- **加密边界**：iroh 中继只转发端到端加密流量；局域网用私有证书；cloudflared / Cloudflare 入口在 Cloudflare 边缘终止 TLS（不是端到端加密）。完整说明见 [docs/安全说明.md](docs/安全说明.md)。

## 许可证与致谢

- 本项目以 **Apache License 2.0** 发布，见 [LICENSE](LICENSE)。
- 基于 [saya-ch/dsh-mobile](https://github.com/saya-ch/dsh-mobile)（Apache-2.0，Copyright 2026 Guangqi Zhang）衍生：保留上游版权与许可声明，详见 [NOTICE](NOTICE) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- DeepSeek Harness（DSH）仅作为运行环境依赖，不在本仓库分发。
- 上游运行时可能按需下载 iroh / cloudflared 等第三方组件，其版本与许可见上游说明；本仓库不重新分发这些二进制。
- 感谢 dsh-mobile 及其贡献者提供的开源工作。

## 目录结构

```
DSH手机版/
├─ README.md
├─ LICENSE  NOTICE  THIRD_PARTY_NOTICES.md
├─ install.cmd  install.ps1  apk-sha256.txt
├─ scripts/  common.ps1 download-apk.ps1 status.ps1 doctor.ps1 register-autostart.ps1 watchdog.ps1 uninstall.ps1 publish-github.ps1
├─ presets/  lan.md iroh.md cpolar.md cloudflared-quick.md
├─ docs/     使用手册.md 常见问题.md 安全说明.md 更新与回滚.md 架构决策.md 开发约定.md 项目章程.md 新手词汇表.md research/
├─ backups/  (运行脚本后生成，不入库)
├─ assets/   (可选)
└─ .gitignore
```

## 尚未验证（如实说明）

- 上游按钮/入口的中文名称按上游 README 整理，本机**尚未真机走完**；以实际界面为准。
- 手机 4G/5G 下 iroh 的实际连通与速度、cloudflared 快速隧道能否申请到地址（本机调研 4 次均失败）**待真机验证**。
- 安装器与各 PowerShell 脚本的完整流程**尚待本机真实验收**。
- dsh-mobile 0.9.24 搭配 DSH Desktop 0.4.0-rc.2 的端到端体验**待真机验收**。

更多问题请看 [docs/常见问题.md](docs/常见问题.md)，逐步教程请看 [docs/使用手册.md](docs/使用手册.md)。
