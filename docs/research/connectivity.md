# 免租服务器的公网连接通道调研

> 调研日期：2026-12-31 01:30–01:55（北京时间）｜适用：Windows 上的 DSH Desktop 0.4.0-rc.2 → 安卓手机在任意网络继续使用
> 调研方式：只读。没有安装/启停/修改任何 DSH 插件、profile、系统设置或用户已有文件；只写了本报告与 `docs/research/tmp-net/` 下的临时文件。所有临时启动的进程已清理。
> 一句话结论：**最省心的是 A（ds-harness-remote + 托管 dsh.r2049.cn，本机实测入口快、有 ¥0 免费档、端到端加密）；如果底座是 dsh-mobile，安卓首选 D（iroh，需完整版 `-iroh.apk`）；B（Cloudflare Quick Tunnel）本机 4 次申请地址全部失败（429/超时），不能当可靠方案；C（cpolar 免费）官方支持、官网可达，但 1 Mbps + 条款要求实名 + 临时地址会变，只适合备用。**

## 0. 给小白的一分钟版本

1. **不想折腾、今天就要用**：方案 A。在 DSH 里装 `ds-harness-remote` 插件 → 用知乎 / GitHub / Google / QQ 登录 → 手机（或另一台电脑）用同一账号登录，选这台电脑即可。不用买服务器、不用买域名、不用改路由器。
2. **用 dsh-mobile（安卓 App）**：先试 **iroh**（手机必须装文件名带 `-iroh.apk` 的完整版，安卓 10+）；不行再拿 **cpolar 免费版** 顶着（需注册、条款要求实名、1 Mbps 很慢、地址会变要重新扫码）。
3. **Cloudflare 快速隧道**：只适合临时测试；本机这次连地址都没申请到（详见 §3.B），不要把它写进给用户的正式路线。
4. **以后有了自己的域名**：Cloudflare 命名隧道是最稳的长期方案（需要 Cloudflare 账号 + 域名，域名通常要花钱）。
5. **什么时候该租 VPS 自建**：见 §4.3。简单说：免费渠道经常断/太慢、想要固定地址又不想实名或买域名、要给别人用、要传大文件或长期 7×24 稳定时，就该升级。

## 1. 评判标准与前提

- 用户前提：电脑是常开的 Windows，DSH 保持运行且电脑不休眠；手机是安卓，在外用 4G/5G 或别的 Wi-Fi 也要能连；不打算租服务器；用户是编程小白。
- 每个方案看 7 件事：① 要不要注册/实名/买域名 ② 国内能不能访问、大概多快 ③ 地址是否固定、重启后会不会变 ④ 限速/限额/稳定性 ⑤ 隐私：谁能看到流量和什么信息 ⑥ 电脑要不要多装软件 ⑦ 小白操作难度。
- 证据来源：可实测的就实测（命令行 + 日志，见 §5）；不能实测的（需要登录、装软件或手机）明确写「未端到端实测」，并给出官方文档/仓库原文依据。

## 2. 总览对比表

| 方案 | 账号/实名/域名 | 电脑额外要装 | 地址是否固定 | 国内实测/参考 | 免费额度与限速 | 隐私（谁能看到什么） | 小白难度 | 建议 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **A** ds-harness-remote 托管 dsh.r2049.cn | 需第三方账号（知乎/GitHub/Google/QQ 等）；不用买域名；实名未核实 | ds-harness-remote 插件（npm 0.6.13）；不用另装隧道程序 | 固定入口 https://dsh.r2049.cn；账号下选自己的电脑 | 入口 200，0.06–0.77s；gw01–03（国内腾讯云）TLS ~0.72s | 有 ¥0 免费档；另有 Pro/付费线路（具体额度未取得）；带宽限额未公开 | Noise 端到端加密；服务端只见元数据（账号/设备/在线/连接时长/流量大小等），不能读内容；首次信任服务端 | ★☆☆☆☆ 很低 | **首选**（配合该底座） |
| **B** Cloudflare Quick Tunnel | 不需账号/实名/域名 | cloudflared（dsh-mobile 可自动安装） | 否，随机 `*.trycloudflare.com`，每次启动变 | 二进制可跑；**4 次申请地址全失败：429×3 + 超时×1**；未得到地址 | 官方定位测试用途；最多 200 并发在途请求；限流；无可用性保证；不支持 SSE | Cloudflare 边缘终结 TLS，可见明文；不是端到端加密；配对鉴权仍在 | 低（但地址变要重扫码） | 仅临时测试，不作正式方案（本次未通过） |
| **C** cpolar 免费版 | 需 cpolar 账号 + Authtoken；官方条款 2.2 要求实名；国内服务 | dsh-mobile 确认后自动下载 cpolar 组件到私有目录 | 否，免费随机 URL 子域名 / 随机 TCP；重启或 24h 内可能变 | 官网 200，0.15s；控制台 302，0.13s（未登录，未做通道实测） | 1 Mbps、随机 URL、HTTP/TCP、1 个在线进程、4 条隧道/进程、不限流量；超连接速率返回 429/断连；固定二级子域名要基础版 99 元/年（2 Mbps） | 免费版只标 HTTP/TCP；端到端 HTTPS 隧道是 Pro（149 元/年）功能；免费版服务商在 TLS 终结处可能见明文；配对鉴权仍在 | 中低（注册+实名+贴 Token） | 备选（慢、要实名、地址会变） |
| **D** iroh（dsh-mobile 完整版） | 无需账号、实名、域名、端口映射 | dsh-mobile 插件 + 固定 sidecar `dsh-mobile-iroh 0.1.0-alpha.3`（Win x64 ~14.4 MiB） | 无公网 URL，按电脑加密身份配对，不受域名更换影响 | 本机网络 relay.saya.work 200（TLS 1.01s）；dns.iroh.link 200（3.63s）；两个区域中继 200（1.6–3.7s）；未做真机端到端 | 默认 n0 中继免费；可选香港公益中继尽力而为无 SLA；不保证所有网络可通 | 端到端加密；中继只见 IP、节点 ID、流量大小；n0 发现服务见节点 ID/IP | 中（需装完整版 APK） | **dsh-mobile + 安卓首选** |
| **E** Tailscale Funnel / tailnet | 需 Tailscale 账号并授权 Funnel；开启 MagicDNS/HTTPS；不用买域名 | dsh-mobile 拉起 Tailscale 组件（手机不必装 Tailscale） | 是，设备固定 `*.ts.net` 域名 | tailscale.com 超时；login 302 1.20s；controlplane 302 1.03s；DERP 20 个里只有 2 个返回 200，其余不通/超时 | 仅端口 443/8443/10000、仅 TLS；带宽限制不可配置且未公布数值；官方要求 v1.38.3+ | 设备间 WireGuard 加密；Funnel 只走 TLS/HTTPS；控制面有账号/设备元数据 | 中高（国内可能需代理） | 国内直连不推荐作主力 |
| **F** Cloudflare 命名隧道 | 需 Cloudflare 账号 + 自有域名（NS 托管到 CF）；域名通常要钱 | dsh-mobile / 或自管 cloudflared（插件可管理） | 是，自有域名下固定主机名 | 本次未测试（无账号/域名）；官方文档与维护者参考：长期使用中最稳定 | 隧道本身免费（需确认 CF 政策）；域名年费；带宽受 CF 政策约束 | Cloudflare 终结 TLS，可见明文；配对鉴权仍在 | 高（买域名、改 NS、控制台建隧道、令牌/端口） | **有域名后的长期稳定首选**（不算纯免费） |
| **F** 樱花 SakuraFrp / OpenFrp / NATAPP 等公共 FRP | 都要账号；多数要实名；不用自己买域名 | dsh-mobile 不内置，需自己跑 frpc 配隧道 | 免费随机地址/端口，会变 | 未实测 | 樱花：限速 10 Mibps、2 条隧道、5 GiB/月（官网首页）；OpenFrp：12 Mbps、免费节点常超载（第三方）；NATAPP：1 Mbps、2 GB/月、2 条隧道（百科） | 免费公共节点运营者可能看到明文或篡改流量；仅 TLS 端到端可缓解；无 SLA | 高 | 不推荐给小白/正式用途 |

## 3. 逐项详解

### 3.A ds-harness-remote + 托管 dsh.r2049.cn（当前实测最省心）

**是什么/怎么用**
- ds-harness-remote 是一个 DSH 插件（npm 包名 `ds-harness-remote`，本次查到最新版 **0.6.13**）。电脑端作为 Host 主动连接它的托管服务器，不需要公网 IP、不需要在路由器开端口。
- 默认托管服务器：`https://dsh.r2049.cn`（README 第 113 行；非亚洲用户可用 `ds-harness-remote.com`）。登录后在一台设备上选在线的 Host，再选已有工作区或浏览远端目录即可打开。
- 客户端：浏览器打开 `https://dsh.r2049.cn`（复用原生 Harness 界面）、Android / HarmonyOS 原生 App（GitHub Releases）、iOS TestFlight（未公开发布）、其它装了同插件的 DSH 电脑。

**要准备什么**
- 在 DSH Desktop 的插件管理里从 npm 安装 `ds-harness-remote` 并重启；打开侧栏 **Remote** → 选择登录方式：**知乎、GitHub、Google、QQ 等**（README.zh 第 110 行）→ 另一台设备用同一账号登录并选这台电脑。
- 不用买域名、不用另装 cloudflared/frp 等隧道程序。手机可装官方 APK 或直接用浏览器。
- 本次没有安装/登录（只读原则），所以「登录流程是否顺畅、有没有短信/实名步骤」没有实测；只说文档写的是第三方账号登录。

**本机实测（2026-12-31 01:33–01:35，北京时间）**
- `Resolve-DnsName dsh.r2049.cn -Type A` → **42.192.51.230、106.54.25.233、122.51.106.45**（腾讯云国内 IP）。
- `curl https://dsh.r2049.cn/` → **HTTP 200**，证书校验通过（tls=0），总耗时 0.766s（其中 TLS 握手 0.750s；再测 0.061s）。`/app` → 200，0.061s。
- 页面 CSP 里列出的节点（官网自己声明的连接目标）：
  - `gw01.r2049.cn` → 106.54.25.233；`gw02.r2049.cn` → 122.51.106.45；`gw03.r2049.cn` → 42.192.51.230；根路径 404（API 节点正常现象），TLS 握手 0.71–0.75s。
  - `gw-global.r2049.cn` → 43.155.152.62（境外），0.87s。
  - `pro.r2049.cn` → 1.15.94.152，HTTP 200，0.07s；`dsh-admin.r2049.cn` → 122.51.16.22，HTTP 200，0.75s。
- 结论：从这台电脑的网络，官网、管理后台和主要国内网关节点都能快速连上；这比「能否真正传输会话」只是第一层，但至少排除了入口不通的问题。

**免费吗？限额多少？**
- 官网 `/pricing` 页面脚本（`tmp-net/PricingPage.js`）里确认有 **¥0 免费档**（`pricing.free`、`pricing.freePeriod`，以及 `pricing.hostsFree`、`pricing.workshopsFree`、`pricing.dshWebFree` 等权益字段）。
- 仓库 `docs/network.md` 第 43 行提到「普通和 Pro 线路」，说明还有 Pro/付费线路（页面缓存也出现 `pro.r2049.cn`）。
- **准确数字没拿到**：免费档能建几台 Host、几个工作区、带宽多少，文案在前端多语言资源里，本次因为 GitHub API 限流 + 未登录，没有取得；不要向用户承诺具体额度。
- README 常见问题：「可以几台设备同时连同一个 Host？暂无限制，当前可以同时使用多设备并发连接，RPC 与数据流按连接隔离。」——这是服务/协议层面能并发，不等于免费套餐没有其他配额。
- 连接路径按 `LAN → P2P → TURN → Relay` 协商：优先 P2P 直连；不行走全球多 TURN 节点；再不行走加密 WebSocket Relay 兜底。免费档的带宽和稳定性没有 SLA 承诺，属第三方个人/社区托管服务，政策和可用性可能变。

**隐私与安全**
- 业务流量用 `Noise_IK_25519_ChaChaPoly_SHA256` 端到端加密：在 Client 加密，只有选定的 Host 能解密；服务端只中继密文，不保存会话明文或设备私钥。
- 服务端能看到的是控制元数据：账号与设备归属、deviceId、角色、显示名、公开身份公钥、在线状态、连接时间、connectionId、近似流量大小、网络候选等；看不到 Prompt、对话内容、工具输入输出、Workspace 路径和文件预览内容。
- 信任边界（官方文档 `docs/end-to-end-encryption.md` §2 自己写明）：首次授权和公钥分发依赖服务端——如果服务端被攻破/恶意，它能为同账号伪造新设备描述，让首次连接固定攻击者的公钥。也就是说「免服务器」的代价是信任这个托管服务；已有设备换钥检测只能防后续。
- 远程终端/审批仍在你的电脑上以 Host 用户身份执行；Workspace 选择器只返回目录元数据；远端文件预览只读。
- 小白难度：很低。注意手机 App 要从未知来源 GitHub Releases 安装；登录页用到知乎/Google 等，国内网络打开 Google 可能需代理（可选知乎/QQ）。

### 3.B Cloudflare Quick Tunnel（临时域名；本次实测失败）

**下载并核对的软件**
- 从 `https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe` 下载（重定向到 2026.12.2 发布），保存到 `tmp-net/cloudflared.exe`，大小 **56,006,800 字节**（与服务器 `Content-Length` 一致），`--version` 输出 `cloudflared version 2026.12.2 (built 2026-12-17T05:15 UTC)`。
- SHA-256：`6957105ACAF646BD45A85F651057BDE93738A7124DC41D6324F8ABFE530A7264`；Authenticode 签名 **Valid**，签发者 `CN="Cloudflare, Inc."`。
- 说明：dsh-mobile 面板里点「安装官方组件」会自动下载固定版本并校验；本次是为了实测手动下载，没有安装到 DSH。

**实测过程**
- 本地临时 HTTP 服务：`tmp-net/server.mjs` 监听 `127.0.0.1:18791`，本机 `Invoke-WebRequest http://127.0.0.1:18791/ping` 返回 `{"ok":true,"via":"cloudflared-quick-tunnel-test",...}`（记录在 `tmp-net/server.out.log`）——本地服务正常。
- 启动：`cloudflared.exe tunnel --url http://127.0.0.1:18791 --no-autoupdate --logfile <log>`，共 4 次：
  1. `tmp-net/cf.err.log`：先输出 `Requesting new quick Tunnel on trycloudflare.com...`，随后 **`quick tunnel provisioning failed with status 429`**。
  2. `tmp-net/cf-1.err`：同样 **status 429**。
  3. `tmp-net/cf-2.err`：同样 **status 429**。
  4. `tmp-net/cf-3.err`：**`failed to request quick Tunnel: Post "https://api.trycloudflare.com/tunnel": context deadline exceeded (Client.Timeout exceeded while awaiting headers)`**（请求超时）。
- **结果：4 次都没拿到 `*.trycloudflare.com` 地址，因此没有做「curl 公网地址返回 200」这一步，无法确认端到端可用。**
- 排除项：`curl https://www.cloudflare.com/` → 200（但 17.9s，很慢）；`curl https://api.trycloudflare.com/` → 405（GET 的正常状态），0.79s——Cloudflare 边缘与申请接口本身可达，失败在「申请临时隧道」这一步（429 = 被限流/拒绝；最后一次是超时）。原因可能是 Cloudflare 对这个出口 IP/网络做了 quick tunnel 配额限制，也可能是临时故障；本机无法进一步确认。
- 干扰项说明：本机 01:24:12 就存在一个 cloudflared 进程（PID 2496，命令行 `C:\Users\MLTZ\.dsh\dsh-remote\bin\cloudflared.exe tunnel --no-autoupdate --protocol http2 run`，是命名隧道，不是本次测试起的）。我**没有动它**；它是否和本次 429 有关（共用出口 IP 配额等）未知。

**规则、限制与隐私（来自 dsh-mobile 文档及官方定位）**
- 快速隧道不需要账号、域名；每次启动随机分配 `*.trycloudflare.com` 地址，重启后地址变化、必须重新扫码配对。
- 官方定位为开发测试用途：无可用性保证、限流；dsh-mobile 文档补充：最多 **200 个并发在途请求**，**不支持 SSE**——扩展更新会退回定期检测，任务完成与在线设备撤销提醒可能延迟或收不到（撤销认证本身仍有效）。
- 维护者在中国大陆的长期体验：「长期使用中经常断连，原因尚未确认；只作临时或测试选择」。
- 隐私：Cloudflare 在边缘终止 TLS，能看到明文内容，不是端到端加密；dsh-mobile 自己的设备配对鉴权仍然挡在网关前面。
- 小白难度：如果成功，点按钮即可，很低；但地址一变就要重新配对。综合本机实测失败 + 官方「测试用途」定位，**不建议把 B 作为给用户的正式保底方案**；以后换网络/稍后重试可能能申请到，但不要依赖。

### 3.C cpolar 免费版（dsh-mobile 内置；慢 + 实名 + 临时地址）

**官方价格页（https://www.cpolar.com/pricing，页面 meta 修改时间 2025-12-21，本次 01:44 抓取）**
- **免费版 Free：永久免费、1 Mbps、随机 URL 二级域名、随机 TCP 端口、HTTP/TCP 隧道、1 个在线 cpolar 进程、4 个隧道/进程。**
- 基础版 Base **99 元/年**：2 Mbps，保留 3 个子域名，1 个在线进程，8 条隧道/进程。
- 专业版 Pro **149 元/年**：3 Mbps，可自定义域名，保留 5 个域名、2 个 TCP 地址，**端到端 HTTPS 隧道**，2 个在线进程，12 条隧道/进程。
- 商业版 204 元/年 3 Mbps；NAS 版 10/20 Mbps 600 元起/年起。所有套餐「不限制流量」、21 天退款保证。
- 速率限制：按「连接数/分钟」限制隧道端点入站连接；超出时 HTTP 返回 **429**，TCP/TLS 隧道连接会被直接关闭。

**注册与实名**
- 官方服务条款 https://www.cpolar.com/tos 第 2.2 条原文：「根据中华人民共和国相关法律法规的要求，您在使用本服务前，必须完成实名认证。未完成实名认证的用户，将无法使用本服务的全部或部分功能。」第 2.1 条提到注册需提供真实有效的手机号码、电子邮箱等。
- 价格页 FAQ：「1 个在线进程 = 一个邮箱账号可同时在一台电脑装 cpolar」。
- **矛盾提醒**：腾讯云开发者社区 2025-07-28 的一篇文章称 cpolar「无需实名」。本次没有注册，无法核实实际注册流程是否立即强制实名；对外说明建议按官网条款写「条款要求实名」，不要向用户保证完全免实名。

**本机可达性（仅网站）**
- `https://www.cpolar.com/` → HTTP 200，0.149s；`https://dashboard.cpolar.com/` → 302，0.128s；`https://i.cpolar.com/` → 302，0.273s；解析到 223.111.244.x（国内 IP）。
- 没有账号、没有安装 cpolar，**未做通道端到端实测**。

**dsh-mobile 里怎么用、坑在哪**
- 面板选 cpolar → 点「安装官方组件」（确认后下载到插件私有目录）→ 登录 cpolar 控制台复制 Authtoken → 粘贴并保存连接。手机不需要另装隧道 App。
- 免费临时地址可能在 DSH 或 cpolar 重启后变化；地址一变，已配对手机要重新扫码（App 不会把设备令牌发往未配对验证的新 Origin）。
- 想用固定二级子域名：账号需有保留资格（官方教程以基础套餐及以上为例），且当前要手动改 `cordis.patch.yml` 的 `cpolarSubdomain` 和 `cpolarRegion`（**必须保留该条目的完整 config**，写错/漏字段会导致整个 dsh-mobile 插件加载失败、面板消失，见 `dm-CPOLAR_SUBDOMAIN.md`）。这对小白是高风险操作。
- 维护者说明：免费方案有带宽与连接数限制；1 Mbps 对 DSH Mobile 的移动页面加载、WebSocket 长连接、历史同步体验会比较吃力。**只建议作为备用/轻量查看**。

**隐私**
- 免费版套餐只写「HTTP / TCP 隧道」，没有写「端到端 HTTPS 隧道」（那是 Pro 的卖点）。在 HTTP 隧道模式下，cpolar 在 TLS 终结处可能看到加密前的明文内容；所以它不是端到端加密。dsh-mobile 自己的设备配对鉴权仍然有效，能阻止陌生人直接操作，但不能让服务商看不到内容。
- 官方明确表示「技术中立」、不存储/编辑用户内容，但这是政策声明，不能替代加密。

### 3.D iroh（dsh-mobile 安卓完整版首选；免账号/免域名/端到端加密）

**官方文档要点（dsh-mobile 仓库 main 分支，当前插件版本 0.9.24，`docs/IROH.md`）**
- iroh 用加密直连（打不通时走中继）代替公网域名和隧道账号：手机先找到电脑的加密身份，再把流量送回本机网关；不需要域名、端口映射或另一套 HTTPS 隧道。
- 电脑端支持：Windows x64、Linux x64、macOS x64/arm64（不支持 Linux arm64、Windows arm64）。插件 0.7.0 起整合，固定 sidecar **`dsh-mobile-iroh 0.1.0-alpha.3`**；Windows x64 约 **14.4 MiB**，按平台下载并校验 SHA-256。本次查到 npm `dsh-mobile` 最新版 **0.9.24**。
- 客户端：**Android 10+，装完整版 `-iroh.apk`（仅 arm64-v8a / x86_64）**，或 Windows 客户端（win-x64）。**不支持**：iPhone/iPad（含 PWA 与 iOS 源码外壳）、HarmonyOS、所有手机/桌面浏览器、32 位 Android、普通兼容版 APK（没有原生库，只保留原有 HTTPS 连接）。
- iroh 通道下暂时**没有**：后台任务提醒、任务岛实时进度、桌面小组件、同电脑局域网↔远程自动切换、设备列表后台可达性检测（未连接时没有隧道可探测）。这些在其它远程通道（cpolar/Cloudflare 等）仍可用。
- 使用步骤：移动访问 → 选 iroh → 点「安装官方组件」→ 打开远程开关等「就绪」→ 点「生成 iroh 配对二维码」→ 手机完整版 App 的 iroh 流程扫码（或复制配对信息粘贴到 App 的 iroh 配对页）。

**中继与额度**
- 默认中继：**iroh / n0**（免费公共中继 + `dns.iroh.link` 发现）。可选「DSH Mobile 中继（香港）」`https://relay.saya.work/`——维护者自建的单区域公益服务，**尽力而为、无可用性 SLA、默认不启用**；也可填自定义 https 域名中继（最多 8 个，不接受 IP 字面量）。配置了中继时，所选中继与 n0 同池按 RTT 竞速，不是「优先/回退」。
- 香港中继要开 **UDP 7842（QAD）** 才能参与竞争；如果只有 443 HTTPS，n0 的 QAD 探测会更早成功，香港中继几乎不会被选中。带 relay 字段的描述符需要 App 0.8.15+；旧版 App 请用默认 n0 配对。
- 不需要账号、不需要实名、不需要域名、不经过第三方隧道服务商。

**本机网络探测（只测服务器可达性，未做真机端到端）**
- `curl https://relay.saya.work/` → **HTTP 200**，TLS 1.009s（IP 179.236.111.47）。
- `curl https://dns.iroh.link/` → 200，3.632s（IP 49.13.207.244）——较慢。
- `curl https://use1-1.relay.iroh.network/` → 200，3.703s；`https://aps1-1.relay.iroh.network/` → 200，1.630s。`relay.iroh.network` 无法解析（不是实际默认中继主机名，忽略）。
- 结论：从本机网络能解析并连上 iroh 的发现服务和多个区域中继，但延迟 1–4 秒偏慢；P2P 能否打洞成功、手机 4G/5G 下的实际体验必须装上后在真机验证。

**隐私**
- 中继只转发端到端加密流量，能看到 **IP、节点 ID、流量大小**，看不到内容；TLS 仍是在手机/客户端与电脑网关之间端到端终止。
- n0 发现服务会看到节点 ID 和 IP。没有中心账号，也就不存在「服务端首次分发公钥」的信任问题（配对信息里带电脑身份）。
- 小白难度：中。免注册是一大优点；但手机必须装完整版 APK（不能用兼容版/浏览器），要按 iroh 专用流程扫码。对安卓用户值得首选尝试；对 iPhone/鸿蒙/浏览器用户不适用。
- 风险：官方明确不是保证连通的加速线路；校园网、企业网、VPN、代理和运营商网络都可能影响；香港中继是个人公益无 SLA；两端实际网络必须自行验证。

### 3.E Tailscale Funnel / tailnet（需要账号；本机网络数据面大多不通）

**是什么/怎么用（dsh-mobile 内置）**
- 面板选 Tailscale Funnel → 点「启用远程访问」→ 在打开的官方页面登录 Tailscale 并允许 Funnel → 返回 DSH 等就绪 → 生成配对二维码。手机不需要另外安装 Tailscale。
- 需要 Tailscale 账号（常见第三方账号登录，如 Microsoft/Google/GitHub 等）并授权 Funnel；每次开启受账号/网络策略影响。

**官方要求与限制（Tailscale Docs「Tailscale Funnel」，经搜索摘要核对；本机直连 tailscale.com 超时，未打开原页面全文）**
- 需要 Tailscale **v1.38.3 或更新**、tailnet 开启 **MagicDNS**（以及 HTTPS 证书）。
- 只能监听 **443、8443、10000** 三个端口，且只支持 **TLS**；同一端口不能再被其它 Serve/Funnel 占用。
- **带宽限制不可配置**（non-configurable bandwidth limits，官方未公布具体数值）。
- 公开入口只对「当前允许的节点/端口」有效；任何知道地址的人都能访问到你的网关登录页，但 dsh-mobile 仍要求配对凭据。
- 地址：每个设备在 tailnet 下固定的 `*.ts.net` 域名，不用自己买域名；位置固定，重启不变（前提是 tailnet/设备名不变）。

**本机网络实测（2026-12-31 01:44，北京时间）**
- `https://tailscale.com/` → **连接超时**（20.006s，无 IP 返回）。
- `https://login.tailscale.com/` → 302，1.196s（IP 192.200.0.116）；`https://controlplane.tailscale.com/` → 302，1.032s（IP 192.200.0.103）；`https://pkgs.tailscale.com/` → 200，0.558s（IP 13.33.183.44）。
- DERP 探测 `derp1..derp20.tailscale.com`：**只有 `derp9`（200，1.30s）和 `derp10`（200，2.27s）返回 200**；其余 18 个全部失败（很多是快速失败，derp4/7/8 等 8 秒连接超时）。
- 解读：登录页/控制面域名能通一点，但 Tailscale 的数据中继（DERP）大部分从本机网络连不上——这正是 Funnel/tailnet 用来打洞和兜底中继的基础设施；**国内直连大概率不稳，往往需要代理**。
- 维护者参考（dsh-mobile README）：Tailscale Funnel「实际可用性取决于网络」「自用网络常需代理辅助，仍可能连接失败；并非所有用户都需要代理」。

**隐私与难度**
- Tailscale 节点间是 WireGuard 端到端加密；Funnel 公网入口强制 TLS/HTTPS；控制面掌握账号/设备在线元数据。Funnel 流量经 Tailscale 边缘时的具体可见性本次未核实（官网不可达），不做绝对保证。
- 难度中高：要登录、授权，国内网络可能还得配代理；对小白不友好。**结论：不作为国内直连的主推方案**；如果用户网络本来就能顺畅用 Tailscale（或有代理），它至少地址固定、不用买域名。

### 3.F 其它免费内网穿透/中继（以及升级选项）

**1) Cloudflare Named Tunnel（命名隧道，固定域名）——有域名后的长期稳定首选**
- dsh-mobile 内置：面板选 cloudflared → 切到「命名隧道」→ 填公网域名、本机转发端口（默认 3444，与 Cloudflare 配置的 Service 一致）、连接器令牌。也可用自备反向代理模式接管已有 cloudflared。
- 前置条件（`dm-CLOUDFLARE_TUNNEL.md`）：① 一个已接入 Cloudflare 的域名（NS 必须指向 Cloudflare 分配的名称服务器，通常几分钟到 24 小时生效）② 能管理域名和 Tunnel 的 Cloudflare 账号 ③ 已安装 cloudflared 组件。
- 地址固定、重启不变，已配对设备继续可用；维护者参考：「已长期使用的通道中最稳定；有账号和域名可优先尝试」。
- 费用：隧道本身免费，但域名通常要年费（具体看注册商；Cloudflare Registrar 也非免费）。对「完全不花钱」的用户不成立，但比租服务器便宜很多。
- 隐私：Cloudflare 在边缘终结 TLS；配置文档用 HTTP 回环后端（127.0.0.1:3444）→ Cloudflare 能看到明文内容；设备配对鉴权仍在。
- 小白难度：高（买域名、改 NS、控制台建隧道、复制令牌、填端口；扫码还要注意必须在 App 的「远程」入口扫，否则会提示无效二维码）。

**2) 樱花 SakuraFrp（官网 https://www.natfrp.com/，国内 FRP 服务）**
- 官网首页（本次 web_fetch，01:45 左右）普通用户额度：**隧道限速 10 Mibps、隧道数量 2 条、每月流量 5 GiB**，每日签到可获取免费流量；主打不限流量/免备案等宣传。
- 第三方项目 neutrino 的文档（读取日期 2026-12-24）称：需在网站完成实名认证，费用约 1 元；免费账号 2 条隧道（其中中枢使用 1 条）。
- **不是 dsh-mobile 内置通道**：dsh-mobile 的 FRP 模式面向自建 frps（需要自己的 VPS/域名或公网 IPv4）；要用樱花得自己跑 frpc 配 HTTP/TCP 隧道，再让手机访问它给的公网地址。速度比 cpolar 免费版好（10 Mibps），但需要实名和折腾。
- 风险：第三方节点能看到未加密流量（若末端只到 HTTP 隧道）；公共 FRP 服务可能限速、封禁、停服；本次未实测。

**3) OpenFrp（https://www.openfrp.net/，国内 FRP 服务）**
- 第三方项目 neutrino 的文档（读取日期 2026-12-24）：免费账号带宽 12 Mbps，免费服务器高峰期常超载；注册需完成实人验证。官网本次抓到的是产品介绍页，未独立核实额度数字。
- 同样不是 dsh-mobile 内置通道，需要自己跑 frpc；未实测；风险同公共 FRP。

**4) NATAPP（natapp.cn）**
- 百度百科词条：用户需完成实名认证；免费隧道面向个人开发者测试，支持 HTTP/TCP/UDP，随机域名/端口，**带宽 1 M、免费版流量 2G/月、每个用户 2 条免费隧道**，且不定期强制更换域名/端口。
- 不是 dsh-mobile 内置通道；未实测；不推荐给小白作为日常方案。

**5) 免费公共 FRP 节点 / 其他（花生壳等）**
- 网上能找到「免费 frp 服务器」，但都是别人的机器：随时限速、关停、换端口，没有 SLA；运营者可能看到或篡改未加密流量（除非你自己在端到端套 TLS）。把能操作你电脑的 DSH 接口交给来路不明的公共节点风险很高，**不建议**。
- 同类国产服务（如花生壳/Oray）通常也需实名、免费档限速（本次未逐一核实）。

**6) 自己租 VPS 自建（升级项，需花钱）**
- dsh-mobile 支持「自建 FRP」（Ubuntu/Debian + systemd，需 SSH 密钥登录，不支持密码登录；可一键部署或手动，证书/端口见文档）以及「自有反向代理 / 托管 Caddy」（需要域名 + 公网入站）。dsh-mobile 文档提醒：中国大陆 VPS 上未备案域名可能被云厂商拦截，可用公网 IPv4 模式。
- ds-harness-remote 仓库也提供最小自建 Server（`apps/server`，含 WebRTC LAN/P2P/TURN 协调与加密 Relay；TURN 需自备 coturn；暂不支持托管 Remote Web 的完整体验）。
- 优点：地址固定、带宽可控、不受第三方免费政策影响、隐私/合规更可控；缺点：要花钱、要运维、要自己保证安全（HTTPS、配对、设备撤销、VPS 加固、及时更新）。

## 4. 推荐顺序与升级时机

### 4.1 推荐顺序（综合考虑小白友好、国内网络、零成本、隐私）

1. **首选：A ds-harness-remote + 托管 `dsh.r2049.cn`**。理由：安装/使用步骤最少（插件 + 第三方账号登录）；本机实测官网和国内网关入口可快速访问（0.06–0.77s）；有 ¥0 免费档；端到端加密且服务端只中继密文；入口地址固定；无需自建服务器/域名/隧道程序。代价：要信任这个第三方托管服务（首次公钥分发依赖它）、需要账号登录、免费额度/长期 SLA 未公开承诺。
2. **如果底座选 dsh-mobile，安卓首选：D iroh（完整版 APK）**。理由：唯一不需要注册账号、不需要实名、不需要域名、平台也不抽成的通道；端到端加密；本机到发现服务和中继域名都能连通（1–4s 偏慢但可用）。代价：手机必须装 `-iroh.apk` 完整版（只能用 arm64-v8a / x86_64，安卓 10+）；iPhone/鸿蒙/浏览器用不了；部分 Android 通知/便利功能缺失；必须真机验证实际网络。
3. **备选（dsh-mobile 的保底）：C cpolar 免费版**。理由：插件内置、官网国内可达、开通路径简单。注意：1 Mbps 慢；官方条款要求实名；免费地址会变要重新扫码；免费版非端到端 HTTPS 隧道。仅作 iroh 不行时的兜底/临时查看。
4. **有域名后的长期稳定首选：F Cloudflare 命名隧道**。维护者长期体验最稳、地址固定；但需 Cloudflare 账号 + 域名（域名要钱）+ 较高配置门槛。
5. **不推荐国内直连：E Tailscale Funnel**。本机实测 20 个 DERP 只通 2 个、主站超时；需代理才可能稳定，违背「小白开箱即用」。
6. **不推荐正式使用：B Cloudflare Quick Tunnel**。本次 4 次申请全失败（429 ×3、超时 ×1）+ 官方定位测试用途 + 地址随机会变 + SSE 不支持。只可临时碰运气。
7. **不主推：公共免费 FRP（樱花/OpenFrp/NATAPP 等）**。不是 dsh-mobile 内置方案、多数要实名、有隐私与稳定性风险；适合愿意折腾的技术用户。

### 4.2 按最终底座怎么选

- **若底座定为 ds-harness-remote**：对外主推 A；README/安装器里只保留「登录 → 选电脑」流程；提醒用户托管服务是个人/社区项目，重要时可切自建最小 Server 或 VPS。
- **若底座定为 dsh-mobile**：主推 **D iroh（安卓完整版 APK）**；备选 **C cpolar 免费版**（写明要实名、1Mbps、地址会变）；在文档里把「有自己域名后可上 Cloudflare 命名隧道（最稳）」列为升级路线；**不要给小白默认推荐 B（快速隧道）或 E（Tailscale Funnel）**；若面板自动勾选/默认快速隧道，安装文档应建议先试 iroh/cpolar。

### 4.3 什么时候该升级为租 VPS 自建（或买域名 + 命名隧道）

出现以下任一情况，就应该从免费方案升级：
- **体验明显不够用**：日常加载/同步经常超时或重连（例如 cpolar 1 Mbps 扛不住历史/会话页面；Quick Tunnel 申请总 429；Tailscale/免费中继常不通）。
- **要稳定 7×24 和可预期 SLA**：免费服务随时可能改政策、限流、关停；不想每天担心能不能连。
- **想要固定地址/固定域名，但不想被要求实名或依赖随机临时地址**。
- **隐私/合规要求提高**：不愿意让第三方账号、第三方中转服务看到连接元数据，更不愿意让 cpolar 免费版/Cloudflare 在 TLS 终结处看到明文内容；希望自己掌控服务器。
- **使用规模变大**：多台手机/电脑、家人或团队一起用；并发多；需要传较大文件、跑长会话；对带宽/延迟有要求。
- **一句话判断**：当免费方案开始影响你每天正常使用，或你对稳定和隐私的在意程度超过「每月一份 VPS 的钱」时，就该租 VPS 自建（或买域名 + Cloudflare 命名隧道）。
- 升级路径参考：dsh-mobile「自建 FRP」（有 Ubuntu/Debian + systemd 一键部署，需 SSH 密钥）或「自有反向代理 / 托管 Caddy」（需域名和公网入站）；ds-harness-remote 自建最小 Server（`apps/server`，需自备 TURN/coturn）。租 VPS 后仍要做：HTTPS 证书、扫码配对、定期更新、设备撤销、VPS 防火墙加固。

## 5. 实测记录与复现证据

**环境（2026-12-31 01:30 左右）**
- OS：Windows；DSH Desktop **0.4.0-rc.2**；运行时：`C:\Users\MLTZ\AppData\Local\Programs\DeepSeek Harness\resources\app.asar\dsh`；profile：`C:\Users\MLTZ\.dsh\profiles\desktop`。
- `node -v` → **v24.22.1**（D:\OpenClaw\nodejs）；`npm -v` → **11.19.1**；`curl.exe --version` → **curl 8.16.0 (Windows) libcurl/8.16.0 Schannel**。
- `npm view ds-harness-remote version` → **0.6.13**；`npm view dsh-mobile version` → **0.9.24**（dist-tags：latest 0.9.24、alpha 0.1.0-alpha.36）。
- 本机 desktop profile 的 `package.json` 的 bundles 里没有 `ds-harness-remote` 也没有 `dsh-mobile`（本次未安装任何东西）。
- 本机已存在的 `C:\Users\MLTZ\.dsh\dsh-remote\`（含 bin/cloudflared.exe、token.txt 等）和 PID 2496 cloudflared（01:24:12 启动，`tunnel --no-autoupdate --protocol http2 run`）是调研开始前就在运行的东西；**本次没有读取其中凭据文件、没有动这个进程**。

**关键命令与结果**
```powershell
# A: 托管入口与网关可达性
Resolve-DnsName dsh.r2049.cn -Type A   # 42.192.51.230 / 106.54.25.233 / 122.51.106.45
curl.exe -s -o NUL -w "%{http_code} %{time_total}" https://dsh.r2049.cn/   # 200 0.766s（再测 0.061s）
# B: cloudflared
tmp-net\cloudflared.exe --version   # cloudflared version 2026.12.2 (built 2026-12-17T05:15 UTC)
tmp-net\cloudflared.exe tunnel --url http://127.0.0.1:18791 --no-autoupdate --logfile tmp-net\cf.log
#   → Requesting new quick Tunnel on trycloudflare.com... → quick tunnel provisioning failed with status 429
# C/E: 官网与控制面
curl.exe https://www.cpolar.com/        # 200 0.149s
curl.exe https://www.cpolar.com/pricing # 200（免费版 1 Mbps 等，见 tmp-net/cpolar-pricing.html）
curl.exe https://tailscale.com/         # 超时（20s）
curl.exe https://login.tailscale.com/   # 302 1.196s
# D: iroh 中继/发现
curl.exe https://relay.saya.work/               # 200 TLS 1.009s
curl.exe https://dns.iroh.link/                 # 200 3.632s
curl.exe https://aps1-1.relay.iroh.network/     # 200 1.630s
```

**证据文件（都在 `D:\DSH\DSH手机版\docs\research\tmp-net\`，临时文件，可删）**
- Cloudflare 原始日志：`cf.err.log`、`cf.log`、`cf-1.err`/`cf-2.err`/`cf-3.err`、`cf-1.log` 等；本地测试服务：`server.mjs`、`server.out.log`；官方二进制：`cloudflared.exe`。
- 上游文档原文：`dsh-mobile-README.md`（README，92,286 字节）、`dm-IROH.md`、`dm-CLOUDFLARE_TUNNEL.md`、`dm-CPOLAR_SUBDOMAIN.md`；`ds-harness-remote-README.md`；完整仓库解压在 `dsr-src/ds-harness-remote-main/`（含 `docs/end-to-end-encryption.md`、`docs/network.md`、`docs/server.md`、`docs/README.zh.md`、`docs/PRIVACY.md`）。
- 官网抓取：`cpolar-pricing.html`、`hosted-root.html`、`hosted-app.html`、`hosted-main.js`、`PricingPage.js`、`i18n-jzQtZI7I.js`。
- 说明：GitHub API 匿名额度（60 次/小时，共享出口 IP）在 01:33 左右耗尽，后续仓库文件改用 codeload 压缩包（`dsr.tar.gz`，13,140,523 字节）解压获取；`web_fetch` 访问 tailscale.com 超时，Tailscale 要点改用 web_search 摘要 + 本机 curl。

**清理**
- 我启动的本地 Node HTTP 服务（PID 40808，端口 18791）已 `Stop-Process` 停止；端口 18791 已无监听；我启动的 cloudflared 临时进程均已在结束/失败后退出。
- 结束时本机仅剩调研开始前就存在的 cloudflared 进程（PID 2496），未触碰；其余 node 进程启动时间均早于本次调研。后台任务 `pwsh-25613288cf814c38`（续传 cloudflared）已 completed。

## 6. 未验证事项与风险声明

- 本次**没有安装**任何方案（ds-harness-remote、dsh-mobile、cpolar、Tailscale、iroh sidecar 均未安装/启用），也没有用真实手机做端到端测试。因此 A/D/E/F 的结论是「官方文档/仓库 + 域名与端点可达性」层面的核实；**B 做了完整尝试但失败（429/超时）；C 只核实到官网与定价/条款**。
- 所有价格、套餐、条款、免费额度以 2026-12-31 本次抓取为准，可能变化；特别是托管服务免费档的限额没有公开准确数字，不要写死进用户文档。
- cpolar 的实名要求：官网服务条款明确写必须实名，但存在第三方教程称「无需实名」，两者矛盾；本次未注册验证，建议按「条款要求实名」预期，实际以注册流程为准。
- 第三方账号登录（知乎/GitHub/Google/QQ）的网络可达性未逐一测试；国内网络直接登录 Google 可能需要代理，可选知乎/QQ 等。
- 公共免费 FRP 服务（樱花/OpenFrp/NATAPP/花生壳等）的额度来自官网首页、百科或第三方文档，未实测其当前实际可用性与隐私政策；不建议作为给用户的主方案。
- 任何「免费隧道」都意味着流量经过第三方；端到端加密只保护内容，连接元数据（谁在何时连了谁、大致流量）仍可能被服务方看到。租 VPS 自建可减少这类第三方依赖，但不是零风险，仍需做好自身安全。
