# DSH手机版 底座选型调研（base-options）

> 调研日期：2026-12-31（Asia/Shanghai）｜性质：只读调研——未安装、未启停、未修改任何 DSH 插件 / profile / 系统设置，也未启动任何会抢焦点的 GUI。
> 说明：本报告的“兼容性”是源码、README、CHANGELOG、package.json 与本机运行时清单核对后的证据和判断，**不等同于真机端到端验收**；凡本机未实测的，文末“未验证事项”单列。

## 0. 结论摘要（先看这里）

**首选底座：`dsh-mobile`（作者 saya-ch，npm 包 `dsh-mobile`，Apache-2.0，最新 0.9.24，2026-12-30 发布）。**

推荐理由（按对用户的重要性排序）：

1. **唯一明确写出支持 DSH `0.4.0-rc.2` 的候选**：其 `CHANGELOG.md` 的 0.9.23（2026-12-30）第一条就是“Add DSH `0.4.0-rc.2` to the 10-version rolling support window”，0.9.22 还专门修了“DSH 0.4 上的文件预览与分享”；当前最新 0.9.24 包含这些改动。
2. **安卓体验最完整**：有现成原生 Android APK（0.8.17，Android 10+，两种包：兼容版约 3.27 MB、iroh 完整版约 31.62 MB），不是“网页套壳”这么简单：配套手机触屏布局、配对、审批/提问卡片、附件与文件预览/分享、任务通知、连接诊断、设备管理、防火墙自动放行，都已由上游做好。
3. **真正可以 0 账号、0 服务器、0 月费跑起来**：不走付费托管。出门可用 iroh（加密直连 + n0 公共中继兜底，无需域名/端口/账号）或 cloudflared 快速隧道（无需注册/登录）；在家用局域网。免费通道的稳定性是第三方尽力而为，后面会用“预设 + 备用通道 + 自检”补强。
4. **许可证对二次开发最友好**：Apache-2.0 宽松许可，允许我们改、包装、做品牌，甚至以后闭源商业化；只需保留 LICENSE/NOTICE 与归属。相比 dsh-pocket 的 GPL-2.0（强传染）省很多事。
5. **项目活跃、社区在涨**：GitHub 1,191★ / 93 fork；近 7 日 npm 下载 10,402；插件与 App 都在 2026-12-30 有发布（插件 0.9.24、App 0.8.17、Windows 客户端 0.1.9）。
6. **有现成扩展接缝，方便我们做品牌与附加功能**：`/mobile` 对话式定制、`$DSH_HOME/mobile-access/` 下的 `mobile.css` / `mobile.js` / `extensions/`、`dsh.dataDirs` v2 备份白名单、插件公开设置与 RPC 接口，都是我们叠加自研代码的入口，不必改 DSH 源码。

备选与淘汰：
- **备选 1：`ds-harness-remote`**（MIT）——最省心、最像“成品 App”：原生安卓 + Web + 官方托管 Turn/Relay，P2P 优先，全程端到端加密；但**必须登录账号**（知乎/GitHub/Google/QQ 等），默认依赖作者托管的 `dsh.r2049.cn`，官方托管有“普通账号 / 会员”分级（中继单文件上传 20 MiB / 会员 100 MiB），自建最小 Server 需要自己的服务器 + coturn + 反向代理且完整 Server Web 不开源；兼容文档的验证基线写的是 `0.4.0-rc.1`，**没有明写验证过 0.4.0-rc.2**。如果用户以后愿意注册账号、且更看重“零配置稳定”，这是最佳替代。
- **备选 2：`@wenbin_wb/dsh-bridge`**（MIT）——特色是微信/QQ/飞书/Telegram Bot、远程工作区选择器和较细的安全门禁；2.18.0 起改用 DSH 0.4 原生移动布局并在 `0.4.0-rc.1` 上实测；但**没有自家 APK**（手机用网页/PWA），`0.4.0-rc.2` 没有明写验证，社区也小一档（272★）。如果“必须用微信/QQ 指挥”才值得换它。
- **不建议作底座：`dsh-pocket`**（GPL-2.0）——单包最简单、扫码同屏，但无原生 App/PWA；**没有任何 DSH 0.4 兼容证据**（CHANGELOG 最新只到 DSH 0.3 的连接层 polyfill）；README 明确写 Desktop 的 **advanced 模式**下手机访问白屏、需切回 compatibility；GPL-2.0 对“自己的仓库”二次开发限制大。
- **不建议作底座：`dsh-jiuling-remote-desktop`**（已装，MIT，1.0.56）——电脑端是“激活码 + 配对服务 + Cloudflare 隧道”的远程目录方案；**激活码由服务方提供、一台电脑一个**；GitHub 开源仓库自己写明“开箱不能直接用”，配对服务端不在仓库里（占位 `pair.example.com`），npm 包默认用的是真实服务 `pair.jiulingssh.xyz`（闭源服务）；手机端只是另一个 DSH 插件（`dsh-jiuling-remote-mobile` 1.2.105），**不是现成 APK**；公网只传文本，**不传文件内容**。用户机器上已有 2026-10-27 的配对记录，之后没在用；建议以后安装 dsh-mobile 时在用户同意下停用它，避免两个远程插件互相干扰。

**一句话给小白**：电脑上装 `dsh-mobile` 插件（官方插件页就能装），安卓手机装它家 0.8.17 的「完整版」APK；在家里用局域网扫码，出门先用 **iroh 直连**（不要让手机在 VPN/代理里，64 位手机装完整版 APK）或 **cloudflared 快速隧道**扫码；不需要租服务器、不需要账号；想要“永远不变的固定网址”以后再加 Cloudflare 账号和域名。

---

## 1. 调研范围、证据来源与本机环境核实

### 1.1 做了什么

- 用 `npm view <包> ... --json` 查 5 个包的版本、许可证、仓库、体积、依赖、peerDependencies、engines、bin 等。
- 用 `npm pack <包> --pack-destination D:\DSH\DSH手机版\docs\research\tmp-base` 下载并 `tar -xzf` 解包到 `docs\research\tmp-base\`（只写这个临时目录和本报告，未改用户已有文件）。
- 解包目录：`ds-harness-remote/`（0.6.13）、`dsh-mobile/`（0.9.24）、`dsh-pocket/`（2.16.4）、`wenbin-dsh-bridge/`（2.18.0）、`jiuling-remote/`（1.0.56）；另用 `codeload.github.com` 拉了 `ds-harness-remote` 仓库（12.5 MB 包）看 docs 与自部署说明、拉了 `dsh-pocket` 仓库看 CHANGELOG。
- 读过：各包 README、package.json、cordis.patch.yml、ds-harness-remote 的 `docs/compatibility.md` / `docs/installation.md` / `docs/remote-tools.md` / `apps/server/README.zh.md`、dsh-mobile 的 `CHANGELOG.md` 与 `README.md` 兼容/通道章节、dsh-pocket 的 `CHANGELOG.md`、dsh-bridge 的 `CHANGELOG.md` 等。
- 核对本机已装 `dsh-jiuling-remote-desktop@1.0.56`：解包 npm 包与已装文件做 SHA-256 对比；只读查看 `lib/pair.js`、`lib/index.js`、`lib/client.js` 文本；列出 `C:\Users\MLTZ\.dsh\dsh-remote` 的文件名/大小（**没有读任何 token/凭据内容**）。
- 用 GitHub API 查了各仓库的星标、fork、最近推送与 Release 资产；用 `curl -sIL` 对 APK 直链做只读 HEAD 校验（返回 200，未下载安装）。

### 1.2 本机环境（给兼容性判断打底）

| 项目 | 核实结果 | 证据 |
| --- | --- | --- |
| DSH Desktop 版本 | `0.4.0-rc.2` | `C:\Users\MLTZ\AppData\Local\Programs\DeepSeek Harness\resources\app.asar\dsh\package.json`：`@deepseek-ai/dsh-desktop-runtime` 0.4.0-rc.2；`node_modules/@deepseek-ai/dsh/package.json`：0.4.0-rc.2，`engines.node = ^24.22.3 \|\| >=26.13.1` |
| Desktop 内置运行时 | Node `24.22.3`，pnpm `11.28.5`，hostProtocolVersion `5` | `resources\app.asar\dsh\desktop-runtime.json` 的 `release.nodeVersion` / `release.pnpmVersion`；`resources\runtime\versions.json` 同为 node 24.22.3 / pnpm 11.28.5 |
| 关键运行时依赖 | cordis `4.3.0`、schemastery `3.21.0`、dsh-commands / dsh-host-webserver / dsh-llm / dsh-client-connection 均为 `0.4.0-rc.2` | 直接读 `resources\app.asar\dsh\node_modules\...\package.json`（Electron fs） |
| PATH 上的外部 Node | `v24.22.1`（npm `11.19.1`） | `node -v` / `npm -v`；注意它低于 dsh 包要求的 24.22.3，**所以脚本/命令别依赖外部 Node，应该用 Desktop 自带运行时** |
| Desktop 自带 CLI | `resources\runtime\cli\bin\dsh.cmd`；实测 `dsh --version` 输出 `0.4.0-rc.2` | PATH 里的 `D:\OpenClaw\npm-global\dsh.cmd` 只是转发到这个自带启动器（读文件可见） |
| profile | `C:\Users\MLTZ\.dsh\profiles\desktop`；`package.json` 的 bundles 已含 `dsh-jiuling-remote-desktop` 1.0.56，未含 dsh-mobile / ds-harness-remote / dsh-pocket / dsh-bridge | 只读 `package.json` 与 `cordis.patch.yml`；本轮未做任何修改 |

### 1.3 五个包的版本快照（npm 元数据 + GitHub，截至 2026-12-31 本次查询时）

| npm 包 | 最新版 | 发布/修改时间(UTC) | 许可 | npm 解包体积 | GitHub 星 / fork | 近 7 日 npm 下载 |
| --- | --- | --- | --- | --- | --- | --- |
| `ds-harness-remote` | 0.6.13 | 2026-12-27T17:23:51Z | MIT | 6,950,010 B（约 6.63 MiB） | 5,398 / 403 | 45,620 |
| `dsh-mobile` | 0.9.24 | 2026-12-30T12:01:20Z | Apache-2.0 | 12,880,665 B（约 12.28 MiB） | 1,191 / 93 | 10,402 |
| `dsh-pocket` | 2.16.4 | 2026-12-30T13:41:36Z | GPL-2.0 | 757,364 B（约 0.72 MiB） | 3,464 / 144 | 5,402 |
| `@wenbin_wb/dsh-bridge` | 2.18.0 | 2026-12-29T11:41:19Z | MIT | 8,776,892 B（约 8.37 MiB） | 272 / 15 | 2,721 |
| `dsh-jiuling-remote-desktop` | 1.0.56（本机也是） | 2026-11-06T09:21:27Z | MIT | 293,889 B（约 0.28 MiB） | 7★（仓库 `pht88888888/dsh-jiuling-remote-plugins`） | 349 |

> 下载量来源 `https://api.npmjs.org/downloads/point/last-week/<包>`；星标来源 `api.github.com/repos/...`（查询过程中一度触发了 GitHub 未认证 API 的 403 rate limit，脚本写更新检查时不要每次都打 API）。

---

## 2. 五个候选逐个说清楚

### 2.1 `dsh-mobile`（saya-ch / Apache-2.0 / 0.9.24）——首选

**它是什么**：装在 DSH 里的“远程访问插件 + Android App”组合。电脑上跑一个网关（独立 HTTPS，默认监听 3443，上游是 DSH 的 Web 服务），手机用配对过的设备令牌连接，看到的就是同一份会话/工作区/工具。插件不修改 DSH 源码（其 `cordis.patch.yml` 注释原话）。

**源码结构（npm 包内）**：`lib/index.mjs` 约 1.49 MB（Host 网关主程序）、`lib/client.js` 约 1.97 MB（浏览器端 UI 与移动布局）、`lib/cli.js` 约 66 KB（`setup` / `purge` 等命令）、`lib/mobile-compat.js`、`lib/mobile-layout.js`、`lib/mobile-graph-follower.js`、`packages/question-fixes`（问题卡片兼容组件）、`packages/mobile-skill`（给 agent 的访问通道说明 skill）、`docs/` 20+ 篇中英文档、`apps/mobile/README.zh-CN.md`；**Android APK 不在 npm 包里，在 GitHub Releases 单独发布**。

**能力（README 核实）**：
- 同一份会话/工作区/消息/工具实时同步；触屏专用布局（会话抽屉、工具详情、设置、提问卡片、输入栏）；`/mobile` 对话式定制。
- 多远程通道：Tailscale Funnel、cpolar、cloudflared 快速/命名隧道、自建 FRP、自有反向代理、托管 Caddy、iroh；局域网单独一套。
- 配对与多设备：扫码/链接/密钥配对一次；设备管理、撤销；Android App 统一显示已配对电脑；同一 Origin 自动续期；地址/证书变化需重新配对。
- 移动端文件预览中复制路径、分享/保存文件；附件上传；原生任务通知（Android，独立通道，锁屏脱敏）；iPhone/iPad 主屏幕 PWA + 网页推送。
- 安全：局域网固定私有 CA、公开入口用受信任 HTTPS、凭据存 Keystore/设备令牌只发精确 Origin、第三方 WS 默认拦截；配对设备视为完全受信任，应像保管电脑一样保管手机。
- 一键诊断：检查版本、网关、网卡、防火墙、远程通道，生成脱敏报告；被拦的第三方插件连接可逐条放行。

**在 DSH Desktop 的安装方式（上游 README 明确）**：
1. 在应用的 **插件** 页面安装并启用 `dsh-mobile`（或通过官方插件管理从 npm 安装；不要手动往 profile 里塞依赖）。安装/更新后从应用菜单**正常退出并重新打开** Desktop，无需清会话或配对数据。
2. 打开左下角 **移动访问**，先在「局域网」或「远程访问」里配置通道。
3. 生成配对二维码，手机用 App 扫码（HTTPS 通道）或走 iroh 专用二维码（需完整版 App）。
4. Desktop 的 profile 由应用管理，README 明确说**不适用**给 Web 用的 `dsh plugin --profile web ...` 命令。

**账号 / Cloudflare / 托管依赖**：
- 不强制账号、不强制 Cloudflare：iroh 无需域名/端口映射/隧道账号；cloudflared 快速隧道无需注册登录；局域网更不需要账号。
- Cloudflare 账号只在用「cloudflared 命名隧道（固定域名）」时需要；cpolar 要 cpolar 账号 + Authtoken；Tailscale Funnel 要 Tailscale 登录与 Funnel 授权；自建 FRP 要已有 VPS；托管 Caddy 要域名 + 腾讯云 DNSPod 凭据 + 公网入站。
- 不依赖某一家“应用托管服务器”：没有注册中心/账号服务器；只用免费隧道/中继基础设施（iroh 默认 n0 中继、Cloudflare quick tunnel、cpolar 免费档等），各有带宽/限流/临时地址限制，没有 SLA。这正好符合“不租服务器”，但要把“免费通道尽力而为”如实写进我们的文档。

**手机端形态与 APK**：
- Android 原生 App：`dsh-mobile-android-v0.8.17.apk`（兼容版，3,273,644 字节，无 JNI 库，普通 Android 10+）与 `dsh-mobile-android-v0.8.17-iroh.apk`（64 位完整版，31,620,419 字节，含 arm64-v8a / x86_64 的 iroh 库）。来源：`apps/mobile/README.zh-CN.md` 的发布记录；README 顶部直链；本次 `curl -sIL` 两条直链均返回 200。
- 手机浏览器也可用（局域网自签证书需按指引信任；HTTPS 远程通道用公共证书）；iOS/iPadOS 用 Safari 主屏幕 PWA（Web Push，iOS 18.4+ 主屏幕）；没有原生 iOS 安装包；HarmonyOS 只有源码预览。
- App 与插件 0.6.2 起版本号独立，插件 0.9.24 不要求 App 同版本；App 不主动检查更新，0.7.5 起在设备列表设置里可手动「检查更新」。

**许可**：Apache-2.0（宽松，允许商用/闭源衍生；分发时保留 LICENSE、NOTICE、THIRD_PARTY_NOTICES 等归属信息；随包的 funnel 二进制品另有 `FUNNEL_THIRD_PARTY_LICENSES.txt`）。

### 2.2 `ds-harness-remote`（liguobao / MIT / 0.6.13）——最佳备选

**它是什么**：P2P 优先、端到端加密（Noise_IK_25519_ChaChaPoly_SHA256）的远程访问，支持 DSH 原生界面以及 Codex / Cursor / Claude Code 等 ACP 工作区；电脑当 Host，手机/Web/另一台电脑当 Client。

**源码结构**：npm 包 `dist/index.js`（约 5.94 MB 打包产物）、`dist/client.js`（约 938 KB）、`bin/ds-harness-remote.js`、`dsh-plugin.json`、`cordis.patch.yml`；GitHub 仓库是 monorepo（`apps/android`、`apps/browser`、`apps/ios`、`apps/harmony`、`apps/server`、`packages/plugin`、`packages/protocol`、`packages/p2p`、`packages/webrtc`、`packages/app-core`、`packages/client-core`、`packages/tui` 等，tarball 12.5 MB 压缩包）。

**能力**：远程打开工作区/会话、发消息、切模型、中断、处理审批；浏览/只读预览工作区文件；远程终端（默认开启，以 Host 用户身份运行，独立于 Agent 审批）；Remote Tools 默认注入 15 个 `remote_*` 工具（发现主机/会话、读历史、发送、等待、中断、上传/下载获准文件）；多客户端并发；跨设备模型共享；蜂巢协作（实验性，配 DSH Go）；第三方插件 RPC 集成。文件上传统计：LAN/直连 P2P 上限 1 GiB；TURN/Relay 普通账号 20 MiB、会员 100 MiB（Server 可通过 `DSH_SERVER_MAX_UPLOAD_BYTES` 覆盖）。

**在 DSH Desktop 的安装方式**：
- 图形界面：**扩展 / 插件管理 → 从 npm 安装 → 输入 `ds-harness-remote` → 重启 Desktop → 侧栏 Remote → 登录**。
- 命令行：`dsh plugin --profile desktop add -w ds-harness-remote`（用 Desktop 自带的 dsh 启动器；当前机器上就是 `resources\runtime\cli\bin\dsh.cmd`）。
- 说明：官方安装脚本 `scripts/install.sh` 只有 Linux（systemd，需 root）和 macOS，**没有维护 Windows 安装器**；Windows 用插件管理即可。

**账号 / Cloudflare / 托管**：
- **必须登录账号**（知乎 / GitHub / Google / QQ 等 OAuth）；Host 侧导出/设备身份绑定同账号。
- **不需要 Cloudflare 账号**。默认使用作者托管的 Server `https://dsh.r2049.cn`（亚洲以外可用 `https://ds-harness-remote.com`）；Host 主动连接 Server，无需公网 IP/端口映射；网络路径按 `LAN → P2P → TURN → Relay` 协商，TURN/Relay 只转发密文。
- 可自建 Server：`apps/server` 有最小自部署 Server（Docker 镜像 `ghcr.io/liguobao/ds-harness-remote/server:latest`），但**不包含完整 membership 与 Remote Web**，TURN 需自行部署 coturn，公网需 HTTPS 反向代理；官方 FAQ 明确“暂不考虑开源当前完整 Server Web”。也就是说**不租服务器就只能用作者的托管服务**（基础普通账号可用，会员是可选中继上传额度升级；价格页是 SPA，本次未取到具体价格，不能凭空判断）。

**手机端形态与 APK**：
- Android 原生 APK：`dsh-remote-android-v0.6.13.apk`，88,939,669 字节（约 84.8 MiB）；Release 文字说明支持浅/深色、多主机、ACP、DS-Bot、文件卡片、Git Diff、远程终端；直链 HEAD 返回 200。
- 另有 Web 客户端 `https://dsh.r2049.cn/app`、浏览器扩展包 `dsh-remote-browser-v0.6.13.zip`、HarmonyOS 未签名 `.hap`、iOS TestFlight 内测（issue #20）。
- 还有第三方 Android「DSH Go」，内置远程协议，能在手机本机跑 DSH 或遥控电脑（非本报告必须项）。

**许可**：MIT（仓库另含 `LICENSE-hostc` 第三方许可文件；核心是 MIT）。

**为什么不是首选**：需要账号（隐私与可用性都依赖作者的身份服务）；官方托管有会员分级；自建要服务器和 coturn；`docs/compatibility.md` 的开发/验证基线是 `0.4.0-rc.1`（验证了 0.4.0-rc.1 的 Gateway 契约），**没写 0.4.0-rc.2**；Host 插件需要账号 membership，首次使用步骤比“装插件+扫码”多。若用户对免费通道稳定性不满意，它是最顺滑的升级路径。

### 2.3 `dsh-pocket`（shaobeichen / GPL-2.0 / 2.16.4）

**它是什么**：一个包、一个设置页，扫码后手机看到的就是电脑上的同一个 DSH 界面（移动端做窄屏适配，移植自 MIT 的 dsh-web-mobile）。

**源码结构**：`lib/index.js`（28 KB 插件入口）、`lib/proxy.mjs`（95 KB 反向代理）、`lib/service.mjs`（48 KB 服务生命周期）、`lib/tunnel.mjs`（36 KB cloudflared 管理）、`lib/web-rpc.js`、`bin/dsh-pocket.mjs`（CLI）、`client/`（设置页 + 移动端适配）。只有一个 npm 依赖 `qrcode`。

**能力**：局域网扫码（默认开，独立 8 位随机密码，可关）（`README.md` 特性表）；公网用 cloudflared 快速隧道（无需账号，地址每次重启变化）；命名隧道（需 Cloudflare 账号 + 自己域名，固定地址）或“不使用隧道”接自建反代；隧道每 20 秒探活 `/ready`，连续 3 次失败自动重建（快速隧道会换地址，需重扫）；gzip/brotli 压缩长 JSON；移动端适配、可选右边栏；文件浏览入口**依赖宿主提供 explorer 面板**，官方 DSH 未内置时自动隐藏。

**Desktop 安装与限制**：插件管理器装 `dsh-pocket`，设置页「手机访问」；README 的安装/更新命令写的是 `--profile web`（桌面版用插件页）。README 的「DSH Desktop」小节原文警告：桌面版扫码同屏可用、更新/重启由桌面版管理，但**桌面端 advanced 模式暂不支持手机访问（手机白屏）**，要切回 **compatibility** 模式重启。

**DSH 0.4.0-rc.2 证据**：**没有**。README 无 0.4 说明；`CHANGELOG.md` 最新到 2.16.4，涉及 DSH 版本的最新条目是 2.14.0 的“补齐 DSH **0.3** 连接层在旧版 WebView 缺失的 polyfill”，以及更早的 0.2.2 抽屉适配。对当前 DSH Desktop 0.4.0-rc.2 兼容性未知（且 0.4 已自带移动布局，与它自己的移动改写层是否叠加/冲突未经上游验证）。

**手机形态**：只有手机浏览器网页（无专用 PWA manifest 证据、无 APK、无原生通知）；不适配的旧浏览器可能有问题。

**账号 / Cloudflare / 托管**：快速隧道无需账号；命名隧道要 Cloudflare 账号 + 域名；不需要自己的服务器（除非自建反代）。

**许可与 GPL 影响**：`package.json` 的 `license` 是 `GPL-2.0`，`LICENSE` 是 GPL-2.0 全文（18,281 B）。注意 README 第 16 行的徽章 `alt` 写的是 MIT 但图片 URL 是 GPL-2.0——以 `package.json`/`LICENSE` 为准是 GPL-2.0。**GPL-2.0 是强传染的 copyleft**：若“DSH手机版”仓库修改/打包/再分发它的代码（或并入形成衍生作品），必须按 GPL-2.0 开源对应源码并提供许可通知，不能闭源商用（除非另行取得作者授权）。仅把它作为未修改的独立 npm 依赖调用，与“抄进自己仓库再发”不是一回事，但品牌化改造通常会被视为衍生。对用户这种“自己的 GitHub 仓库”可以接受 GPL，但会限制以后商业化；且它本身还有 0.4 兼容风险，所以不作首选。

### 2.4 `@wenbin_wb/dsh-bridge`（wenbin-wb / MIT / 2.18.0）

**它是什么**：DSH 多通道远程访问 + 安全门禁 + IM 机器人矩阵。

**源码结构**：`lib/index.js`（150 KB）、`lib/cloudflared-manager.mjs`（72 KB）、`lib/platform/`（会话/审批/文件摘要等桥接）、`lib/auth/`、`lib/security/`、`lib/qq|wechat|feishu|telegram/`（含打包进包的飞书 SDK 约 6.5 MB 等）、`client/`（设置面板与移动端兼容层）、`CHANGELOG.md`。

**能力**：局域网二维码 + 多网卡智能切换；Cloudflare 快速隧道（免登录）+ Token 固定域名（需 Cloudflare 账号与域名，免费）+ 自建 WebSocket 隧道（需 VPS）；远程工作区网页目录选择器（手机可用，PC 本机仍弹系统对话框）；安全认证（二维码 256-bit Token + 访问密码 + 独立管理员后台锁定 + 本机 127.0.0.1 特权 + 一键 reset-auth）；IM 机器人矩阵：微信 / QQ / 飞书 / Telegram（多工作区、会话持久化、流式输出、卡片审批、文件双向传输）；运维看板（CPU/内存/运行时间）、一键诊断、配置导出恢复、升级重启；通知/探测/保活等。

**DSH 0.4 证据（关键）**：`CHANGELOG.md` 的 v2.18.0（2026-12-29）写明：**移除插件自带的移动端 UI 改写层（BREAKING），改用 DSH 0.4 原生移动适配**；在“生产 DSH **0.4.0-rc.1** + 本版”实测移动端验收 8 通过 / 1 失败（2 条既有几何断言，0.3 时同值）；`host-family` 20/20、`settings-close` 80/0 等；并建议与 DSH 0.4.0-rc.1 搭配。**没有 0.4.0-rc.2 的实测记录**。另外 README 的兼容性表格仍只列到 `0.2.0-rc.2`，文档滞后于 CHANGELOG。

**在 DSH Desktop 的安装方式**：**设置 → 插件 → “+ 添加插件” → 输入 `@wenbin_wb/dsh-bridge` → 安装 → 重启 Desktop → 设置「远程访问」**；命令行 `dsh plugin --profile desktop add @wenbin_wb/dsh-bridge`。

**手机端形态与 APK**：手机网页 + PWA 全屏（README 说“手机网页、PWA 原生全屏应用”）；**没有自家原生 APK**；微信/QQ/飞书/Telegram 作为替代交互面。

**账号 / Cloudflare / 托管**：快速隧道免登录；固定域名要 Cloudflare 账号 + 域名（免费套餐即可）；自建隧道要 VPS；IM 要各平台账号/机器人凭据；不需要持续租服务器（除非用自建隧道/IM）。

**许可**：MIT。

**为什么不是首选**：没有 APK（纯 PWA 对小白仍绕一点）；只验证到 0.4.0-rc.1；社区较小；IM Bot 属于附加复杂度（安全面更大：微信/QQ/飞书凭据、后台管理员口令都要管）；对用户核心的“手机端发任务/看结果/审批/传文件”它够用，但 dsh-mobile 的安卓原生体验更直接。若用户以后强需求“微信/QQ 里直接审批”，可单独把 dsh-bridge 作为 IM 补充（与 dsh-mobile 同时装要小心端口/客户端改写冲突，需验证）。

### 2.5 `dsh-jiuling-remote-desktop`（已装 / MIT / 1.0.56）——是什么、要不要钱、能不能用

**是什么（package.json 原文）**：“DSH 远程目录（电脑端）：把本机 DSH 会话的事件流经 Cloudflare 隧道搬到手机，手机进入电脑目录并发起对话，公网只传文本。含激活码配对流程。” `version 1.0.56`，`license MIT`，`engines.node >=20`，`type module`，`dsh.bundle.patch = ./cordis.patch.yml`；`cordis.patch.yml` 只 insert 自己一行 `jiuling-remote-desktop`。包内 `lib/index.js` 约 201 KB、`lib/client.js` 约 27 KB、`lib/pair.js` 约 41 KB、`lib/qr.js` 约 21 KB。

**安装/运行逻辑（读 lib/client.js、lib/pair.js）**：
- 设为「第 1 步：准备环境」——下载约 55 MB 的 `cloudflared` 隧道组件（可重试，失败不影响激活码）；「第 2 步：填写激活码」——界面原文“**激活码由服务方提供，一台电脑用一个。填完会自动为这台电脑建好专属的隧道与域名**”。
- 填码后 `POST {PAIR_ENDPOINT}/pair/register`：激活码换这台电脑专属的 Cloudflare 隧道与令牌（服务端建隧道、建 DNS、下发隧道 token）；之后电脑端显示 6 位配对码（约 10 分钟有效），手机输入 6 位码完成配对，手机拿到 `accessToken`；解绑会通知服务端清理。
- `PAIR_ENDPOINT` 默认是 `https://pair.jiulingssh.xyz`（`lib/pair.js` 69–72 行），可用环境变量 `DSH_REMOTE_PAIR_ENDPOINT` 覆盖；代码注释自己说“配对服务端不在本仓库里（那是部署方自己的基础设施），所以开源版只能放一个 example.com 占位地址”，但 npm 发布包实际写入了真实地址 `pair.jiulingssh.xyz`。

**开源性/自建**：GitHub 仓库 `pht88888888/dsh-jiuling-remote-plugins`（7★，MIT，最近推送 2026-11-10）有电脑端 `dsh-remote-desktop` 与手机端 `dsh-remote-mobile` 两个包；README 明确“**开箱不能直接用**”：依赖一个配对服务端（签发/校验配对码、分发 cloudflared），服务端**不在仓库里**；源码中是 `pair.example.com` 占位，要自建得准备域名 + Cloudflare 隧道 + 自己实现 `/pair/claim`、`/pair/register`、`/pair/release`、`/pair/cloudflared/:file` 等端点，并改配置。**官方完整配对服务是闭源/不在仓库的**。

**是否要激活码**：**要**（界面与注释都写明；“由服务方提供，一台电脑用一个”）。
**是否免费**：**无法从公开材料证实免费**——没有公开的价格页/许可说明；GitHub 仓库 MIT 只覆盖插件代码，不含服务端；npm 包本身 MIT 不等于服务免费。能确认的是：它开箱不是自足方案，必须向服务方获取激活码（通常意味着授权/商业分发，但是否收费、怎么收费本次没查到公开证据，不能替它下结论）。用户机器上 `C:\Users\MLTZ\.dsh\dsh-remote` 有 2026-10-27 17:23 的 `pair.json`（613 B）和 `token.txt`（64 B），以及 `mobile.json`（145 B）和 `bin` 目录，说明**此前已成功配对过**（本轮只列文件名/大小，未读凭据内容）；这证明用户曾经拿到过可用激活码，但不说明免费或长期有效。

**手机端形态**：手机端是另一个 DSH 插件 `dsh-jiuling-remote-mobile`（npm 最新 1.2.105，MIT，`package.json` 的 dsh 字段也是 bundle + web client），用途是在“选文件夹”流程里加「电脑」页签；它需要一个能装插件的 DSH 手机环境（或在 DSH Android 引擎里），**不是现成的独立安卓 APK**。第三方 `ohlygod/dsh-jiuling-remote-android`（3★，2026-10-24，最后推送）的 Release 只有 `dsh-jiuling-remote-android.tgz`（15,157 B），同样是 DSH 插件包而非 APK。

**能力边界（重要）**：电脑目录浏览、在电脑上开会话、把电脑实时事件文本流同步回手机、模型/预设列表跟随电脑；CHANGELOG 里有 `ask_user_question` 审批/提问卡片转发的修复记录；但**公网只传文本，不映射桌面，不传文件内容**（README 原话），因此“传文件”这一核心需求它不满足。

**DSH 0.4.0-rc.2 兼容性**：插件本身没有 0.4 兼容声明（最后发布 2026-11-06 早于 0.4 RC），`engines` 只写 node>=20，无 peerDependencies。但**本机实测线索**：已装文件与 npm 1.0.56 一致（`lib/pair.js` SHA-256 均为 `031002F2665E9742B4339B43AF591257BAFBB2E54A6C60312A265CE5158A6FA0`，`lib/index.js` 均为 `4BCACD10F6201244F60CE555EEEE14A1FE0275A8A9605518633A46C310855783`）；`C:\Users\MLTZ\.dsh\dsh-remote\desktop-debug.log` 直到 `2026-12-30T17:37:22Z` 还在记录 `session/event assistant/message` 订阅，说明它在当前 `0.4.0-rc.2` 上**能加载并监听会话事件**；但远程配对、审批、手机端渲染等未在本轮验收，不能当成“全面兼容”。

**结论**：保留现状可以，但不应该作为“DSH手机版”的底座。它不能传文件、需要激活码与服务方闭源配对服务、手机端不是现成 APK、无 0.4 承诺、社区非常小。以后装 dsh-mobile 后建议在用户同意下停用 `dsh-jiuling-remote-desktop`（或至少不启用它的远程接管），避免插件冲突；本轮未做任何启停。

---

## 3. 对照用户需求逐项对比

### 3.1 总表（★=好，△=可用但有前提，✗=不满足或风险大）

| 需求 | dsh-mobile | ds-harness-remote | dsh-bridge | dsh-pocket | jiuling |
| --- | --- | --- | --- | --- | --- |
| 安卓手机 | ★ 原生 APK 0.8.17（两种；Android 10+）+ 触屏布局 | ★ 原生 APK 0.6.13（88.9 MB）+ Web | △ 手机 Web/PWA 全屏，无 APK | △ 手机浏览器同屏，无 PWA/APK | ✗ 需手机侧 DSH 插件，无 APK |
| 任意网络、不租服务器 | ★ 免费通道多：iroh / cloudflared quick / cpolar 免费 / Tailscale Funnel / LAN | ★ 官方托管 P2P/TURN/Relay（基础账号可用；会员可选）；账号必填；自建需服务器 | ★ Cloudflare quick（免登录）/固定域名（账号+域名） | ★ cloudflared quick（免账号） | △ 依赖服务方配对服务 + Cloudflare 隧道；自建需服务器 |
| 发任务、看结果 | ★ 会话/工作区/消息/工具完整同步 | ★ 完整 DSH 界面 + ACP 工作区 + 远程终端 | ★ 完整 Web 界面 + IM Bot | ★ 同一 DSH 界面透传 | △ 目录+会话镜像，文本 |
| 审批 | ★ 提问/审批卡片 + 原生通知 | ★ 原生审批流 + Remote Tools | ★ 网页 + IM 卡片审批 | ★ 同一界面里审批 | △ 有 ask 转发（CHANGELOG） |
| 传文件 | ★ 附件、文件预览/分享/保存；上传受 DSH/通道限制 | ★ Remote Tools 上传/下载；LAN/P2P 1 GiB、中继 20/100 MiB | ★ 文件双向传输（Web/IM） | △ 依赖 DSH 界面上传；文件浏览需宿主 explorer 面板 | ✗ 只传文本，不传文件内容 |
| DSH 0.4.0-rc.2 | ★ 0.9.23 CHANGELOG 明确加入支持窗口；0.9.22 修 0.4 文件预览 | △ peer 接受 0.4 预发布；验证基线 0.4.0-rc.1，未明写 rc.2 | △ 0.4.0-rc.1 实测；未写 rc.2 | ✗ 无 0.4 证据；仅到 0.3；Desktop advanced 白屏 | ✗ 无 0.4 声明；本机仅“能加载”线索 |
| 小白安装难度 | △ 装插件 + 装 APK + 在面板选通道（选择多但都有引导/诊断） | △ 装插件 + 两端登录 + 装 APK（步骤更少但账号门槛） | △ 装插件 + 浏览器/PWA + 配安全 | ★ 装插件 + 扫码（最省步骤）但桌面 advanced 风险 | △ 激活码 + 下载组件 + 配对；手机侧还要 DSH 插件 |
| 二次开发许可 | ★ Apache-2.0（宽松） | ★ MIT | ★ MIT | ✗ GPL-2.0（copyleft） | ✓ MIT 插件，但服务端闭源/激活码 |
| 社区活跃度（本次） | 1,191★ / 1.04 万周下载 / 12-30 更新 | 5,398★ / 4.56 万周下载 / 12-27 更新 | 272★ / 2,721 周下载 / 12-29 更新 | 3,464★ / 5,402 周下载 / 12-30 更新 | 7★（仓库）/ 349 周下载 / 11-06 最后发布 |
| 免费 | ★ 完全开源免费，无会员 | △ 基础免费账号可用；会员可选（100 MiB 中继上传）；具体价格未核实 | ★ 开源免费（Cloudflare 免费） | ★ 开源免费 | ？ 激活码可能收费/授权，未见公开价格 |

### 3.2 逐项说明（把关键取舍讲透）

**1）安卓手机。** 只有 `dsh-mobile` 与 `ds-harness-remote` 有真正的原生 Android App，且两者都在本次实测直链 HEAD 200。`dsh-mobile` App 是 Android WebView 外壳打开插件提供的已认证 HTTPS 页面（同一份 DSH 前端 + 手机定制），但它是为手机设计的：触屏布局、扫码/密钥配对、多设备列表、原生后台任务通知、Keystore 凭据、文件分享等。`ds-harness-remote` App 是另一套原生客户端 UI（浅/深色、多主机、ACP、Git Diff、文件卡片、远程终端），体验更“App”。`dsh-bridge` 和 `dsh-pocket` 是手机浏览器/PWA；`jiuling` 需在手机上的 DSH 里装插件，不是普通小白能用的“下载 APK 就完”。

**2）任意网络/不租服务器。** 五家都不要求用户“自己租 VPS”才可用：
- `dsh-mobile`：iroh 用公共 n0 中继兜底；cloudflared 快速隧道由 Cloudflare 免费提供（地址随机、限流、官方定位开发测试）；cpolar 免费 1 Mbps；Tailscale Funnel 免费但有带宽限制；自建 FRP/自有反代/托管 Caddy 只是可选升级。**没有账号服务器，也没有会员墙**。
- `ds-harness-remote`：官方托管 `dsh.r2049.cn` 提供信令/TURN/Relay，基础普通账号可用（普通中继上传 20 MiB，会员 100 MiB）；Host 主动出站，无需公网 IP。自建 = 租服务器 + 装 coturn + 反代，且完整 Server Web 不开源。
- `dsh-bridge`：Cloudflare 快速隧道免登录；固定域名免费但要 Cloudflare 账号 + 自带域名；自建 WS 隧道要 VPS。
- `dsh-pocket`：Cloudflare 快速隧道免账号；命名隧道要 Cloudflare 账号 + 域名；完全不自建服务器。
- `jiuling`：配对服务 + Cloudflare 隧道都在服务方，用户不用自己租；但激活码与服务方绑定，自建要自己实现配对服务。

**3）发任务/看结果/审批/传文件。** 这四件事，`dsh-mobile`、`ds-harness-remote`、`dsh-bridge` 都覆盖；`dsh-pocket` 是“同屏”，所以 DSH 界面本身有的它都有，但文件浏览依赖宿主 explorer 面板（官方 DSH 未内置时入口隐藏），且没有原生通知/App；`jiuling` 只传文本、不传文件，直接不满足“传文件”。
- 需要强调：`dsh-harness-remote` 的“文件预览”是只读的，不能写/删/上传/执行；**上传/下载是单独的 Remote Tools 能力（默认开启）**；`dsh-mobile` 的附件/预览/分享在 0.9.22 专门修了 DSH 0.4 上的问题。

**4）DSH 0.4.0-rc.2。** 见第 5 节表与证据。只有 `dsh-mobile` 在 CHANGELOG 里明确点名 `0.4.0-rc.2`；`ds-harness-remote` 和 `dsh-bridge` 只明确到 0.4.0-rc.1/0.4 系列；`dsh-pocket` 没有 0.4 记录；`jiuling` 没有 0.4 声明。考虑到用户是小白、不该当测试员，把“上游明确承诺支持当前版本”作为首选条件。

**5）小白安装难度。** 表面步骤：`dsh-pocket` 最少（装插件→扫码）；但 0.4 的 Desktop advanced 模式白屏、无 App、GPL 让总风险最大。`ds-harness-remote` 也简单（装插件→两端登录→装 APK），但 OAuth 账号+可能的会员/网络问题；`dsh-mobile` 的难在“通道选择多”，好在上游已经把局域网自动配置、Windows 防火墙自动放行、连接诊断、二维码、更新提示做进面板；**我们的自研价值正是把选择变简单（预设+一键检查+守护）**。`jiuling` 最麻烦且不满足文件需求。

**6）开源与二次开发。** 许可证排序（对“自己的仓库”友好度）：Apache-2.0（dsh-mobile）≈ MIT（ds-harness-remote、dsh-bridge）> GPL-2.0（dsh-pocket）。Apache-2.0 还带明确专利授权；MIT 最简单。若我们只是“提供安装器/守护/文档/状态面板”，不复制上游源码，则自研部分可自由选许可（建议 Apache-2.0 或 MIT），但要在仓库/发行物保留上游 LICENSE 与 NOTICE；如果直接 fork 上游插件源码，dsh-mobile 要保留 Apache-2.0 与 NOTICE，最好也保持 Apache-2.0；dsh-pocket 则必须 GPL-2.0。

**7）社区与维护。** 本次快照：`ds-harness-remote` 最大社区（5.4k★）且更新到 12-27；`dsh-pocket` 3.46k★ 更新到 12-30；`dsh-mobile` 1.19k★ 但更新最勤（12-30 同一天插件 + App + Windows 客户端）；`dsh-bridge` 272★；`jiuling` 极小。选 dsh-mobile 不是因为它最大，而是因为它**对当前 DSH 版本最明确、移动端最完整、许可最适合二开**。

---

## 4. 首选 `dsh-mobile` 的落地设计

### 4.1 在 DSH Desktop（0.4.0-rc.2）上的安装步骤（给小白）

1. 打开 DSH Desktop，进入 **插件**（插件管理）页面，搜索/输入 `dsh-mobile`，点击安装并启用。
   - 也可以在已关闭 Desktop 的情况下，用桌面自带 CLI：`"C:\Users\MLTZ\AppData\Local\Programs\DeepSeek Harness\resources\runtime\cli\bin\dsh.cmd" plugin --profile desktop add dsh-mobile`（我们未来安装器会用这条并做备份/校验；**不要**用 PATH 里外部 npm 的 `dsh` 去手动改 profile）。
2. 从应用菜单**正常退出并重新打开** DeepSeek Harness（不要直接杀进程，避免 profile 损坏）。
3. 左下角打开 **移动访问**：
   - 在家：点击 **开启局域网访问**（Windows 会自动放行防火墙）→ **生成配对二维码**。
   - 出门：选 **iroh**（点「安装官方组件」→「生成 iroh 配对二维码」）或用 **cloudflared 快速隧道**（点「安装官方组件」→ 等“远程访问已就绪”→ 生成二维码）。
4. 安卓手机安装 APK：
   - 普通手机/没有 iroh 需求：`https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17.apk`（兼容版，约 3.27 MB）。
   - 要用 iroh 的 64 位手机（绝大多数现代安卓）：`https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17-iroh.apk`（约 31.62 MB，含 arm64-v8a / x86_64 库）。
5. 手机打开 App → 选「局域网访问」或「远程访问」→ 扫二维码/输入配对码 → 即可发任务、看结果、审批、传文件。
6. 以后 App 在设备列表设置里手动「检查更新」；插件更新由 DSH 插件页或我们的安装器处理，更新后重启 Desktop。

### 4.2 手机端形态与 APK 是否现成可下

- 现成 APK **可下**：0.8.17 两种（兼容版 / iroh 完整版），本次用 `curl -sIL` 验证 README 中两条链接均返回 HTTP 200（只 HEAD，未保存 APK）。Android 10 及以上。
- 兼容版不含 JNI 库，适合旧机/32 位/不需要 iroh 的用户；完整版包含 arm64-v8a 与 x86_64 iroh 原生库，iroh 只能用于 Android 完整版（且不支持浏览器/iOS/HarmonyOS/32 位）。
- 除了原生 App，手机浏览器也可用；iPhone/iPad 用 Safari 主屏幕 PWA + 网页推送（iOS 18.4+ 主屏幕）。
- 文件预览/分享、附件、审批卡片、任务通知都由上游 App/插件提供，不需要我们自己写安卓 App；**v1 不必 fork APK**，在自家 Release 镜像一份官方 APK + SHA-256 即可（Apache-2.0 允许再分发，保留 LICENSE/NOTICE）。

### 4.3 免费通道选择表（不租服务器）

| 通道 | 账号/域名 | 费用 | 适用 | 代价/风险 |
| --- | --- | --- | --- | --- |
| 局域网 | 无 | 免费 | 在家/同一 WiFi/手机热点 | 不在同一网络就用不了；Windows 防火墙自动配 |
| **iroh**（建议出门默认预设） | 无 | 免费（默认 iroh/n0 公共中继） | 任意网络；安卓 64 位完整版 + 电脑装组件 | 不支持浏览器/iOS/兼容 APK；中继尽力而为、无 SLA；VPN/代理可能阻断；需真机验证 |
| cloudflared 快速隧道 | 无 | 免费 | 临时/验证/不装 iroh 的备用 | 地址随机、重启/重连变化；官方定位测试用途、有限流；维护者称长期使用常断连；不支持 SSE，即时通知有限制 |
| cpolar 免费 | cpolar 账号 + Authtoken | 有免费档（约 1 Mbps，以官网为准） | 需要账号的备用 | 带宽/连接数/稳定性受限；免费地址可能变 |
| Tailscale Funnel | Tailscale 登录 + Funnel 授权 | 免费 | 已有 Tailscale 的用户 | 实际可用性取决于网络，国内常需代理；有带宽限制 |
| cloudflared 命名隧道 | Cloudflare 账号 + 自己的域名 | Cloudflare 免费套餐即可（域名本身可能收费） | 想要固定地址/最稳的长期方案 | 需注册 + 域名；本次不要求 |
| 自建 FRP / 自有反代 / 托管 Caddy | VPS / 域名 / DNSPod | 要租服务器/买域名 | 高级用户/以后扩展 | 本轮不采用 |

**结论**：MVP 预设两个：**iroh（64 位完整版）**优先，**cloudflared 快速隧道**兜底；在家用局域网。不要向小白承诺“永远不掉线”——免费通道没有 SLA，我们的状态面板/诊断/切换指南要诚实说明，并给出以后升级固定域名（Cloudflare 命名隧道）的路径。

### 4.4 “DSH手机版”仓库在 dsh-mobile 之上要写的自研代码

**定位**：我们的仓库不是重写远程协议，而是**“一键安装器 + 常驻守护/自启 + 状态面板 + 预设 + 品牌化中文文档 + 更新检查 + 官方 APK 镜像/校验 + 售后诊断”的轻量外壳**。上游负责协议、网关、TLS、配对、手机 UI、APK。**默认不 fork 上游插件源码**（减少维护量），只通过官方 CLI/插件页、公开配置/扩展接缝与只读状态文件集成；只有非改不可时才 patch 上游并保留 Apache-2.0 归属。

建议仓库结构（供后续实现参考）：

```
DSH手机版/
├─ README.md                  # 小白三步上手 + 截图 + 安全提醒
├─ LICENSE                    # 建议 Apache-2.0（或 MIT）；不并入 GPL 代码
├─ NOTICE / THIRD_PARTY_NOTICES.md   # dsh-mobile (Apache-2.0) 等归属
├─ install.cmd / install.ps1  # 双击一键安装/修复（PowerShell 5.1 兼容）
├─ scripts/
│  ├─ preflight.ps1           # 检查系统/DSH 版本/已装远程插件/端口/网络
│  ├─ install-plugin.ps1      # 备份 → 官方 dsh.cmd plugin add dsh-mobile@0.9.24 → 验证
│  ├─ download-apk.ps1        # 下载官方 APK + SHA-256 校验（镜像兜底）
│  ├─ watchdog.ps1            # 守护：只保活/崩溃重启，不抢焦点
│  ├─ register-autostart.ps1  # 任务计划程序：当前用户登录时启动守护
│  ├─ status.ps1              # 状态快照/红绿灯（中文）
│  ├─ update.ps1              # 查 npm/GitHub 更新 → 备份/回滚
│  ├─ doctor.ps1              # 端口/证书/通道/插件导入日志诊断 + 脱敏打包
│  └─ uninstall.ps1           # 只删自家任务/文件；上游数据需明确确认
├─ presets/                   # 预设：lan / iroh / cloudflared-quick
│  └─ *.md, *.json            # 首版以步骤+建议值为主，不盲改上游内部文件
├─ panel/                     # 可选：127.0.0.1 小状态页/托盘菜单
├─ theme/                     # 可选：Brand mobile.css / logo（上游扩展接缝）
├─ docs/                      # 新手手册、FAQ、安全、备份恢复、更新制度
└─ .github/workflows/         # 打包 zip、校验、Release 镜像 APK/组件（带 SHA-256）
```

**（1）一键安装器 `install.ps1` / `install.cmd`**
- 兼容 Windows PowerShell 5.1（不用 `??`、`?.` 等新语法；中文用 UTF-8 或加上 `[Console]::OutputEncoding`）。
- 预检：Windows 10/11 x64；定位 `%LOCALAPPDATA%\Programs\DeepSeek Harness\resources\runtime\cli\bin\dsh.cmd`；用 Desktop 自带运行时（不依赖 PATH 上的 node，因为本机 PATH node 24.22.1 低于 DSH 的 24.22.3）；`& dsh.cmd --version` 应为 0.4.0-rc.2 或已在支持窗口内；检查 `dsh-mobile` 最低版本 ≥0.9.23（首选 0.9.24）。
- 备份：`%USERPROFILE%\.dsh\profiles\desktop\package.json`、`cordis.patch.yml` 到带时间戳的 `backups/`（只备份，不修改别的东西）；记录当前已装插件版本、现有远程插件（jiuling）状态。
- 安装：优先调用桌面自带官方 CLI（`dsh.cmd plugin --profile desktop add dsh-mobile@0.9.24`）或明确引导到插件页；**不要**手工编辑 `package.json` 依赖；若 Desktop 正在运行且 CLI 要求先退出，提示用户从应用菜单正常退出后再装（或先装后重启）。装完校验 `optimized profile node_modules/dsh-mobile/package.json` 的版本与关键文件存在。
- 冲突检查：检测到 `dsh-jiuling-remote-desktop`、`ds-harness-remote`、`dsh-pocket`、`dsh-bridge` 等其他远程插件时，明确提示“多个远程插件可能抢同一端口/改写界面”，建议先停用其它远程插件（**必须用户确认，不自动卸载/改动**）。
- APK：根据用户选择下载兼容版或 iroh 完整版；优先 GitHub Release 官方链接，失败切我们 Release 镜像；校验 SHA-256（上游 Release 附 `.sha256`；我们的镜像同时发布校验文件）；校验失败就删文件重下并报错。
- 结束语：打印下一步（打开 移动访问 → 选预设 → 生成二维码 → 手机安装 APK）并可选自动打开 `mobile-access` 面板对应的 DSH 设置（不要抢焦点、不要弹未请求的窗口）。

**（2）常驻守护 / 开机自启**
- 背景：`dsh-mobile` 的网关跑在 **DSH Desktop 进程内部**（没有独立上游守护进程）；用户“电脑常开不关”时，电脑休眠/重启后需要保证 DSH Desktop 在后台可用。
- 方案：Windows **任务计划程序**（当前用户、登录时触发、最高可用权限按需、无窗口）运行 `watchdog.ps1`；watchdog 每 30–60 秒检查 DSH Desktop 进程与本地 3443 端口；日志写 `%LOCALAPPDATA%\DSH手机版\logs`；崩溃（非用户主动退出）时以**最小化/托盘**方式重启 Desktop，带指数退避；用户主动退出时不强行拉起。
- 关键验收：重启/开机后不弹窗、不抢焦点、不重复启动多个 Desktop；若 Desktop 不支持无焦点启动，就退化为只做保活提示，不用弹 GUI 的方式硬拉。**不要把“守护”写成第二个 DSH 服务/替换服务器**——Desktop 的 `desktop` profile 由应用管理，避免与官方进程抢锁/端口。
- 卸载/停用：`uninstall.ps1` 只删除任务计划 + 我们的脚本 + 我们的日志；不自动删 `%USERPROFILE%\.dsh\mobile-access\` 上游数据（要删需单独确认并先备份）。

**（3）状态面板 `status.ps1`（+ 可选 127.0.0.1 小页面/托盘）**
- 一屏中文“红绿灯”：DSH Desktop 是否运行（进程/PID）、DSH 版本、`dsh-mobile` 插件版本/有无更新、网关端口 3443 是否监听、当前远程通道类型（读 `%USERPROFILE%\.dsh\mobile-access\setup.json` 的公开字段）、已配对设备数量（读 `devices.json` 只统计条数，绝不打印令牌）、iroh/cloudflared 组件是否安装、最近一次错误摘要（读日志并脱敏）。
- 参考：上游 `cordis.patch.yml` 显示 `setupFile = dshHomePath('mobile-access/setup.json')`、`stateFile = dshHomePath('mobile-access/devices.json')`、`controlFile = dshHomePath('mobile-access/control.json')`、`customCssFile` / `customScriptFile`；`README` 说 `$DSH_HOME/mobile-access/` 存放设置、证书、设备、自定义文件。我们的状态脚本**只读**这些文件；写配置优先走面板/公开接口，不直接改内部 JSON。
- 也可以把“状态卡片”做成 `mobile-access` 扩展或独立 `127.0.0.1` 页面（不占 3443/3080 端口、不启动替代 DSH 服务）；首版 PowerShell 控制台足够，避免过度工程。

**（4）配置预设**
- 预设文件 + 文档：`lan`（在家：同 WiFi，扫码即用）、`iroh`（出门首选：无账号、直连/中继兜底，必须装 iroh 完整版 APK）、`cloudflared-quick`（兜底：无账号、临时地址、经常断要接受）。
- 每个预设写清楚：手机端要哪种通道、电脑端点哪些按钮、需要等什么状态、失败先看哪条诊断、有什么限制。首版由安装器/状态脚本**引导**完成，不靠脚本盲写上游 `setup.json`；等实测稳定后再把已验证的字段做成自动配置（带 schema 版本与备份）。
- 以后可选 `cloudflared-named`（Cloudflare 账号 + 域名，固定地址，最稳）预设；不默认开启，也不替用户注册。

**（5）品牌化文档**
- 用中文写“小白三步”：① 双击 `install.cmd`；② Desktop 左下角「移动访问」选通道并生成二维码；③ 手机装 APK 扫码。配截图/动画（截电脑面板，不要截任何含真实配对码/令牌的画面）。
- 必写章节：`为什么不用租服务器/不用买账号`、`iroh 与 cloudflared 快速隧道怎么选`、`手机丢了/换手机怎么撤销设备`、`电脑重启/睡眠后怎么恢复`、`更新与回滚`、`备份与卸载（哪些删、哪些留）`、`常见错误 1033/1016/白屏/一直重连`、`安全边界（能操作你电脑 DSH，配对设备=完全信任）`。
- 归属：保留上游 dsh-mobile 的 LICENSE、NOTICE、THIRD_PARTY_NOTICES、FUNNEL_THIRD_PARTY_LICENSES，并在 README 写明“基于 saya-ch/dsh-mobile（Apache-2.0）”，不要伪装成原创协议。
- 可选 `theme/`：通过上游 `/mobile` 或 `mobile.css`/`mobile.js` 做“DSH手机版”标题/Logo/中文文案（上游支持 `extensions/` 扩展，纯改样式不改核心）；上游升级可能改变类名，主题要可选、可回退。

**（6）更新检查**
- 数据源：npm `https://registry.npmjs.org/dsh-mobile/latest`（或 `npm view dsh-mobile version`）拿插件版本；GitHub Releases（通过 `https://github.com/saya-ch/dsh-mobile/releases` 或 `releases/download/...` 的稳定链接，**避免高频调用未认证 api.github.com**——本次已遇到 403 rate limit）拿 App 版本（`apps/mobile/release.json` 只是包内快照 0.8.17，App 更新要查 Release/README）与发布说明。
- 逻辑：本地记录已安装插件版本 + DSH 版本 + App 版本；发现新插件版本 → 先看 CHANGELOG 是否新增了“支持/移除 DSH 版本”与 breaking 变化 → 备份 profile → 询问用户 → 调用官方 `dsh.cmd plugin --profile desktop update dsh-mobile`（或插件页更新）→ 重启 Desktop → 自检（版本、端口、插件导入日志）；失败可回滚到备份并用 npm 指定旧版本重装。
- 时不自动静默跨大版本升级；每周检查一次即可；提示里写明“上游更新可能带来兼容性变化”。

**（7）其它值得写的小功能**
- `doctor.ps1`：一键打包脱敏日志（Desktop 日志、`dsh-mobile` 导入错误、`mobile-access` 状态摘要、端口占用、防火墙规则、DSH/插件版本），方便小白发给维护者；绝不打包 `token`、`pair.json`、证书私钥。
- `repair.ps1`：重装/修复插件（先备份）、重下 APK、重启任务；`backup.ps1`：备份 `mobile-access` 与 profile 的 `package.json`/patch（加密/提醒含敏感数据）。
- 我们自己的 Release：镜像官方 APK + SHA-256、打包脚本 zip；GitHub Actions 里只用官方 Release 链接，不自己构建 APK（省签名/维护）。
- 冲突检测与“切换底座”接口：把后端命令（装什么包、状态文件在哪、启动哪个通道）做成适配器；以后若要切到 `ds-harness-remote`，安装器/守护/文档不用重写。

### 4.5 可直接复用、不要重造的清单（dsh-mobile 已经做好）

- **协议与传输**：网关反向代理、DSH Web 跟随/端口探测、WebSocket 长连接、gzip 压缩、慢链路恢复。
- **安全**：私有 CA/HTTPS 证书、局域网隔离、设备配对码、二维码、设备令牌/续期/撤销、Keystore/精确 Origin、第三方 WS 拦截。
- **通道**：iroh 组件与配对、cloudflared 快速/命名隧道、cpolar、Tailscale Funnel、自建 FRP、自有反代、托管 Caddy、Windows 防火墙自动配置。
- **手机端**：Android App 壳（WebView、原生文件选择/保存/分享、任务通知、后台连接、设备列表、检查更新）、移动触屏布局、提问/审批卡片、输入栏/附件、文件预览/分享、`/mobile` 定制与 `mobile.css/js` + `extensions/` 机制、iOS PWA/Web Push、Windows 客户端。
- **运维**：连接诊断、组件版本/下载/校验、端口占用提示、插件内更新检查、数据备份白名单（`dataDirs` v2）。
- **文档**：上游 20+ 篇通道/安全/排障文档（中英），我们只做“小白入口 + 中文精选 + 品牌页”，深层排障直接链接上游。

### 4.6 建议实施顺序

1. MVP（先让用户用起来）：一对一安装说明 + `install.ps1`（检查/备份/装插件/下 APK/校验）+ 状态脚本 + 2 个预设（iroh、cloudflared 快速）+ 一页中文手册。
2. 稳定版：任务计划守护/开机自启 + 更新检查/回滚 + 诊断打包 + 品牌主题 + 修复/卸载脚本。
3. 增强：预设自动配置（只在验证过字段后）、状态小网页/托盘、APK 镜像 Release、后续按需支持 Cloudflare 命名隧道。

---

## 5. `dsh-mobile` 在 DSH `0.4.0-rc.2` 上的兼容性证据与风险

### 5.1 证据清单（均已核实）

| # | 证据 | 位置/原文要点 |
| --- | --- | --- |
| 1 | **CHANGELOG 明确点名 0.4.0-rc.2** | `dsh-mobile/package/CHANGELOG.md` 的 `## 0.9.23 - 2026-12-30` 第 33 行：“Add DSH `0.4.0-rc.2` to the 10-version rolling support window (retiring `0.3.0-rc.3`). Avoid remounting General settings rows during Cordis plugin unload, tolerate `NOT_LIVE` alongside `INACTIVE_EFFECT` only on fallback remounts, and roll back staged grouped rows safely if late activation fails (#620, #621).” 当前最新 `0.9.24 - 2026-12-30` 包含之。 |
| 2 | **0.9.22 修了 DSH 0.4 上的文件预览/分享** | `CHANGELOG.md` 第 43 行：“Restore file preview and sharing on DSH 0.4. The viewer reads the Host's file argument format, resolves relative paths against the current Session directory and rejects malformed remote Host IDs...”；说明上游有在 0.4 上做实际适配与回归。 |
| 3 | **版本号不拦截安装/启动** | `README.md` 兼容性章节（约 544–547 行）：插件保留 DSH 宿主依赖声明，但不只凭 DSH 版本号拦截安装或启动；升级 DSH 后遇到移动端异常先更新插件并核对验证范围；版本号可安装不等于所有功能自动兼容。 |
| 4 | **peerDependencies 与本机运行时对齐** | `dsh-mobile/package/package.json`：`engines.node ^22.19.0 \|\| >=24.0.0` → Desktop 内置 24.22.3 ✓；peer（全部 optional）：`@deepseek-ai/cordis ^4.0.1` → 本机 4.3.0 ✓；`@deepseek-ai/schemastery >=3.18.1 <4.0.0` → 3.21.0 ✓；`@deepseek-ai/dsh-client-connection`、`dsh-commands`、`dsh-host-webserver`、`dsh-llm` 均为 `*` → 本机都有 0.4.0-rc.2 ✓；`react ^19.3.0`（本次未在 runtime node_modules 直接查到 react 包，DSH 0.4 官方前端使用 React 19 由 ds-harness-remote 兼容文档可间接佐证，标记为待实测）。 |
| 5 | **bundle 接入方式与 DSH 0.4 兼容** | `package.json` 的 `dsh.bundle.patch = ./cordis.patch.yml`；`dsh.client.platform = web`，inject 5 个 client 模块；`dsh.dataDirsVersion = 2`。`cordis.patch.yml` 插入 `mobile-access`（`inject: [webServer, connection]`、默认 `initiallyEnabled: false`、`listenHost 127.0.0.1`、`listenPort 3443`、`tls.mode disabled`、`allowedCidrs [127.0.0.0/8]`）、`dsh-ui-fixes`、`dsh-mobile-skill` 三个条目。 |
| 6 | **代码里对 0.4 API 变更的适配** | `lib/client.js` 81–85 行注释：DSH `0.4.0-alpha.2` 给资源地址增加可选 `?host=<hostId>`（非本机执行宿主的文件）；8225–8229 行：`session/page` 在 DSH 0.3.0-rc.3 弃用、`session/events` 引入，**DSH 0.4.0-alpha.1 移除 `session/page`**；代码同时识别 `/api/session/page` 与 `/api/session/events`。 |
| 7 | **运行时核实** | `resources\app.asar\dsh\package.json` 为 0.4.0-rc.2；`desktop-runtime.json` 的 `release.version 0.4.0-rc.2`、`nodeVersion 24.22.3`、`pnpmVersion 11.28.5`；`dsh.cmd --version` 实测输出 `0.4.0-rc.2`；`desktop profile` 当前未装 dsh-mobile，所以无本机运行证据。 |
| 8 | **上游对 Desktop 安装的说明** | README 快速开始：官方 DSH Desktop 在 **插件** 页安装并启用 `dsh-mobile`，打开 **移动访问**；Desktop 的 profile 由应用管理，不适用 `--profile web` 命令；更新后从应用菜单正常退出并重开 Desktop。 |

### 5.2 风险点与缓解（按严重度）

1. **只验证到“加入支持窗口”，不等于万无一失**：0.4.0-rc.2 是 2026-12 的 RC，dsh-mobile 0.9.23 才加入支持，0.9.24 是次日小修。必须在用户机器上做一轮真机验收（见 5.3）。缓解：安装器锁定 `>=0.9.23`、首选 `0.9.24`；每次更新前备份、更新后自检。
2. **上游与 DSH 0.4 原生移动布局可能叠加/冲突**：dsh-bridge 的 2.18.0 曾因“插件自己的移动 UI 改写层与 DSH 0.4 原生移动适配冲突”而直接移除其覆盖层；dsh-mobile 仍带自己的移动布局/兼容层（`mobile-layout.js`、`mobile-compat.js`）。虽然 dsh-mobile 在 0.9.23 明确支持 0.4.0-rc.2，仍需真机确认抽屉/输入栏/设置/文件预览等没有重复或错位。缓解：验收清单 + 必要时临时关闭自定义主题/定制。
3. **免费通道没有 SLA**：上游 README 自己写明：cloudflared 快速隧道“长期使用中经常断连…只作临时或测试选择”；iroh 不支持 iPhone/iPad、HarmonyOS、浏览器、兼容版/32 位；默认 n0 中继尽力而为；可选的香港中继单区域、无 SLA；cpolar 免费 1 Mbps；Tailscale Funnel 实际可用性依赖网络。缓解：预设 iroh 优先、cloudflared 快速兜底、LAN 在家；状态面板一键诊断；文档如实说明；以后可升级 Cloudflare 命名隧道（需账号+域名）。
4. **安装/更新时第三方组件下载可能慢或失败**：dsh-mobile 在面板确认后从 GitHub Releases 下 cloudflared / frp / caddy / iroh（`lib/index.mjs` 中可见 `github.com/cloudflare/cloudflared/releases/...`、`github.com/fatedier/frp/releases/...`、`github.com/saya-ch/dsh-mobile-iroh/releases` 与 caddy 组件 URL）；本机实测 raw.githubusercontent 会被重置，但 github.com 发布资产（APK）HEAD 200，故走 GitHub Releases 的下载应可用但可能慢/受代理影响；`dsh-mobile-funnel-win32-x64@0.9.0` 是 npm 可选依赖（Tailscale sidecar，约 22.5 MB）。缓解：安装器提前下载/校验/缓存；失败重试、提示挂代理或从我们 Release 镜像下载组件；Windows 上避免 TUN 代理干扰 cloudflared（上游文档也提醒）。
5. **已知插件导入问题**：README 提到若仍提示 `dsh-mobile-question-fixes: failed to import`，检查安装日志，可能是组件解析问题，单纯重启不一定解决。缓解：我们的安装器捕获日志、检查 `cordis.patch.yml` 的 `./packages/question-fixes/lib/index.mjs` 相对路径解析；装完做启动自检。
6. **已有其它远程插件冲突**：用户 profile 已启用 `dsh-jiuling-remote-desktop`；dsh-mobile README 排障提到第三方远程插件（如 `dsh-remote-web-ui`）不能共用远程通道/配对码，诊断会提示“第三方远程插件”。缓解：安装器检测并提示用户在同意下停用其他远程插件；先不要同时启用两套远程访问。
7. **Windows 防火墙/权限与开机自启**：dsh-mobile 的局域网模式会在 Windows 自动配防火墙；可能需要管理员权限（安装时 UAC 一次）。我们的守护/自启必须避免每次开机弹 UAC/抢焦点；如果 Desktop 必须以普通权限运行，就不要用最高权限任务。缓解：在真机上测开机、重启、休眠恢复、用户主动退出四种场景。
8. **上游快速迭代**：0.9.23→0.9.24 只隔约 1 小时（同日）；插件更新频繁会带来行为变化。缓解：安装器固定版本、用户确认后升级、保留上一版本/回滚；不要把自动更新做成静默。
9. **许可证归属**：Apache-2.0 要求保留 NOTICE/许可；如果改动上游文件要标注变更；随包 `FUNNEL_THIRD_PARTY_LICENSES.txt`、`THIRD_PARTY_NOTICES.md` 要保留。缓解：我们的仓库放 NOTICE 并随 Release 附带上游 LICENSE。
10. **Node 版本边界**：Desktop 内置 24.22.3 满足 dsh-mobile 的 `>=24`；PATH 外部 Node 24.22.1 也满足 dsh-mobile，但不满足 DSH 自身 `^24.22.3`（见 1.2）。我们的脚本只用 Desktop 自带 CLI/运行时。

### 5.3 建议的验收清单（后续本机实测；本轮未做）

- 安装：从干净的 Desktop（先备份 profile）装 `dsh-mobile@0.9.24`，重启后检查插件加载无 `failed to import`；检查 `移动访问` 面板出现。
- 局域网：开启后生成二维码 → Android 完整版 App 扫码配对 → 看到电脑上的现有会话/工作区 → 发一条消息看流式结果 → 触发一次审批/提问卡片并作答 → 上传一张图片/文件 → 预览/分享一个工作区文件 → 断网重连。
- 远程：分别用 **iroh**（手机流量/不同 WiFi，电脑装组件，完整版 APK 扫码）与 **cloudflared 快速隧道**（备用）完成同样流程；记录延迟、断线重连、VPN/代理下的表现；先不要用 cloudflared 快速做主用承诺。
- 推送通知：Android App 任务完成/待输入提醒（锁屏脱敏）；iPhone PWA Web Push 可选验证。
- 守护/自启：重启/休眠恢复/崩溃后 watchdog 是否恢复且不抢焦点；用户主动退出不强行拉起；卸载后任务计划与自身文件清理、上游 `mobile-access` 数据保留。
- 更新/回滚：模拟插件新版本提示，备份 → 更新 → 验证 → 回滚。
- 冲突：确认停用 `dsh-jiuling-remote-desktop` 后无配对码/设置入口冲突（先征得用户同意，本轮未动）。

---

## 6. 如果首选不合适：备选切换建议

- **用户愿注册账号 + 更看重稳定省心**：换 `ds-harness-remote`。它的主机、客户端、协议都开源（MIT），Android APK 与 Web 端现成；代价是账号 + 作者托管服务（免费/会员分级），以及 `0.4.0-rc.2` 未明写验证（但 peer 上限覆盖）。我们的安装器/守护/文档/状态面板可做成后端适配，不必把仓库押死在一个插件上。
- **用户强需求在微信/QQ 里审批**：可评估 `@wenbin_wb/dsh-bridge` 作为补充或替代；MIT；0.4.0-rc.1 已实测，无 APK；PWA 方案；需要平台账号并接受更复杂安全面。
- **不建议**：为了“单包简单”选 `dsh-pocket`（GPL-2.0 + 无 0.4 证据 + Desktop advanced 白屏 + 无 App）；为了“已经装了”继续用 `dsh-jiuling-remote-desktop` 当底座（激活码+闭源配对服务+只传文本不传文件+无 APK）。

---

## 7. 未验证事项与后续待办

1. 本轮全部为只读调研：**没有安装/启动/停用任何插件，没有改 profile/系统设置，没有启动 GUI，没有下载/安装 APK**；`curl -sIL` 仅验证 APK 直链可达（返回 200）。
2. 没有做 `dsh-mobile` 在本机 0.4.0-rc.2 上的端到端实测（安装、配对、iroh/cloudflared、审批、文件、通知、守护），兼容性结论来自上游 CHANGELOG/源码/peer 版本对照；这是下一步实施阶段必须做的。
3. `ds-harness-remote` 的会员价格页 `https://dsh.r2049.cn/pricing` 是前端单页应用，本次未取到数字；只能确认“普通账号可用、会员中继上传 100 MiB（普通 20 MiB）”。没有看到它“必须付费才能用”的证据，也不宣称其完全免费。
4. GitHub 未认证 API 本次出现 403 rate limit；星标/下载量是 2026-12-31 查询快照，之后会变；APK 大小取自 dsh-mobile 自己的 `apps/mobile/README.zh-CN.md` 发布记录（0.8.17），本次未重新下载核对字节数（只 HEAD 200）。
5. `dsh-mobile` 的 peer `react ^19.3.0` 没有在本机 runtime `node_modules` 根下直接找到 react 包（DSH 可能打包在 client 模块内）；属于上游声明范围，实际运行需验收确认。
6. `jiuling` 是否收费/激活码价格没有公开来源；没有读 `pair.json`/`token.txt` 内容，只根据存在性判断本机曾配对；它在 0.4.0-rc.2 上能加载并订阅日志，但手机端/审批/路径未验收。
7. 没有测试 Windows 任务计划守护是否影响 DSH Desktop 的聚焦/托盘行为；需要在实现阶段专门验证（用户明确要求不抢焦点）。

---

## 8. 证据索引（关键文件与命令）

- 解包根目录：`D:\DSH\DSH手机版\docs\research\tmp-base\`
  - `dsh-mobile/package/CHANGELOG.md:33`（0.4.0-rc.2 加入支持窗口）、`:43`（0.9.22 DSH 0.4 文件预览/分享）、`:7`（0.9.24 2026-12-30）
  - `dsh-mobile/package/README.md:544-547`（兼容性声明）、`:260-296`（通道与限制）、`:152-160`（快速开始/Android/PWA/Windows 客户端）
  - `dsh-mobile/package/package.json`（0.9.24、Apache-2.0、engines、peerDeps、dsh.dataDirsVersion 2）
  - `dsh-mobile/package/cordis.patch.yml`（mobile-access / dsh-ui-fixes / dsh-mobile-skill）
  - `dsh-mobile/package/lib/client.js:81-85`、`:8225-8229`（0.4 API 适配注释）
  - `dsh-mobile/package/apps/mobile/README.zh-CN.md`（Android 10+、0.8.17 两个 APK 的大小/签名/版本记录）
  - `ds-harness-remote/package/docs/compatibility.md`（0.4.0-rc.1 基线；peer 范围；Node 要求）
  - `ds-harness-remote-repo/ds-harness-remote-main/docs/installation.md`（安装方式；无 Windows 安装器）
  - `ds-harness-remote-repo/ds-harness-remote-main/apps/server/README.zh.md`（自建最小 Server；20/100 MiB；TURN 需 coturn；完整 Server Web 不开源）
  - `ds-harness-remote-repo/ds-harness-remote-main/docs/README.zh.md`（登录、客户端、E2E、Remote Tools/终端、安全边界）
  - `ds-harness-remote-repo/ds-harness-remote-main/docs/remote-tools.md`（Remote Tools 默认开启，上传/下载）
  - `dsh-pocket/package/README.md:152-155`（Desktop / advanced 模式白屏提示）、`dsh-pocket-repo/dsh-pocket-main/CHANGELOG.md:56`（2.14.0 DSH 0.3 polyfill；无 0.4 记录）
  - `wenbin-dsh-bridge/package/CHANGELOG.md:7-49`（v2.18.0 0.4 原生移动布局、0.4.0-rc.1 实测）
  - `jiuling-remote/package/lib/pair.js:69-72`（默认 `https://pair.jiulingssh.xyz`，可用 `DSH_REMOTE_PAIR_ENDPOINT` 覆盖）；`lib/client.js:590`（激活码由服务方提供，一台电脑一个）；`lib/client.js:464`（约 55 MB 隧道组件）
  - `jiuling-remote/package/cordis.patch.yml`（insert `jiuling-remote-desktop`）
  - `jiuling-remote/package/package.json`（1.0.56、MIT、node>=20、描述含激活码配对流程）
- 本机运行时证据：`C:\Users\MLTZ\AppData\Local\Programs\DeepSeek Harness\resources\app.asar\dsh\package.json`、`...\desktop-runtime.json`、`...\node_modules\@deepseek-ai\dsh\package.json`、`resources\runtime\versions.json`、`resources\runtime\cli\bin\dsh.cmd`。
- 本机 profile：`C:\Users\MLTZ\.dsh\profiles\desktop\package.json`、`cordis.patch.yml`（只读）。
- 已装 jiuling：`C:\Users\MLTZ\.dsh\profiles\desktop\node_modules\dsh-jiuling-remote-desktop\`（与 npm 1.0.56 的 `lib/pair.js`、`lib/index.js` 哈希一致）；数据目录 `C:\Users\MLTZ\.dsh\dsh-remote\`（只列文件名/大小；未读凭据）。
- 本次查询到的 GitHub 仓库：`liguobao/ds-harness-remote` 5,398★（pushed 2026-12-30T16:25:57Z，MIT）；`saya-ch/dsh-mobile` 1,191★（pushed 2026-12-30T12:02:48Z，Apache-2.0）；`shaobeichen/dsh-pocket` 3,464★（pushed 2026-12-30T13:28:10Z，GPL-2.0）；`wenbin-wb/dsh-bridge` 272★（pushed 2026-12-30T12:24:13Z，MIT）；`pht88888888/dsh-jiuling-remote-plugins` 7★（pushed 2026-11-10，MIT）；`ohlygod/dsh-jiuling-remote-android` 3★（pushed 2026-10-24）。

---

*报告完。所有命令与版本号均为 2026-12-31 本次调研实际读取/查询所得；如有更新，以各项目最新发布与用户机器实测为准。*
