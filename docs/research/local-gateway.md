# DSH「本地网关」自研可行性调研报告

> 调研日期：2026-12-31（Asia/Shanghai）  
> 调研对象：Windows 上的 DSH Desktop 0.4.0-rc.2（Electron 桌面壳 + 内置 dsh 运行时）  
> 性质：只读调研。未安装、启用、停用、修改任何插件、profile、系统设置或用户已有文件；只写本报告与 `docs/research/tmp-gw/` 下的临时包。  
> 证据目录：`D:/DSH/DSH手机版/docs/research/tmp-gw/`（npm pack 的 dsh-pocket 2.16.4、dsh-mobile 0.9.24 已解包）

## 0. 结论摘要（不超过 200 字）

可行但建议直接用 dsh-pocket 2.16.4（GPL-2.0）。自研 300–800 行只够原型：自起监听、Host/Origin 改回环、用 entry-url 的 token 换 cookie、PIN 登录、透传 WebSocket、托管 cloudflared。稳定要补 Safari 握手、端口变化、隧道自愈（核心约 3700 行）；宽松许可可参考 dsh-mobile。

## 1. 小白版解释：为什么要网关，它到底做什么

把 DSH Desktop 想成一台放在你电脑里的「只服务本机」的小店：

- **店门只开在本机回环地址**：每次启动，主机进程都用 `--host 127.0.0.1 --port 0` 启动，`0` 表示由操作系统随机分一个端口（本次是 55095，下次可能不同）。
- **门口有两道锁**：一是 Electron 桌面壳私有的 `dsh-desktop-session` 凭据（只存在于主进程与 Host 内存里，桌面窗口通过 `dsh-app://app/` 自动带上）；二是 DSH 通用的「启动 token 换 cookie」登录（任何浏览器只要拿到带 `?token=...` 的入口 URL，就能换到 `dsh-auth-*` cookie）。
- **门卫还查来源**：DSH 的 Connection 会检查 HTTP `Host`、`Origin`、`Sec-Fetch-Site`。只要是外域名（例如 `xxx.trycloudflare.com`）或跨站，就直接 403。实测确认，这不是猜测。

所以手机要访问，不能「直接把 55095 端口捅到公网」，中间必须有一个**本地网关**：

1. **前台（认证）**：给手机一个只有你知道的密码/PIN 登录页，登录后给手机发一个网关自己的 cookie。
2. **翻译（改写）**：把手机请求里的 `Host`/`Origin`/`Referer`/`Sec-Fetch-Site` 改写成「像是从本机 127.0.0.1:端口发出来的」，这样 DSH 的门卫才会放行。
3. **换票（上游认证）**：代表手机去拿 DSH 的启动 token，换成 DSH 自己的 `dsh-auth-*` cookie，并把 DSH 下发的 cookie 原样转给手机。
4. **通道（WebSocket）**：DSH 的实时数据走 WebSocket `/api/remote.mux`，网关要原样双向转发（不要自己拆包重组）。
5. **公网门（隧道）**：用 `cloudflared` 临时隧道（quick tunnel）把网关地址开到公网 HTTPS。

**核心判断：技术上完全可行，而且已有两个成熟开源插件就是这么做的（dsh-pocket、dsh-mobile）。但「能跑的原型」和「稳定的日常工具」差着数量级的工作量。** 详见第 5、6、7 节。

## 2. 已核实的环境与运行现场

### 2.1 版本与来源

| 项 | 核实到的值 | 证据 |
|---|---|---|
| DSH 桌面版 | `0.4.0-rc.2` | `$ASAR/package.json`（包名 `@deepseek-ai/dsh-desktop`） |
| 内置运行时 | `@deepseek-ai/dsh-desktop-runtime` 0.4.0-rc.2 | `$ASAR/dsh/package.json` |
| 容器运行时信息 | `desktop-runtime.json`：release.version=0.4.0-rc.2、hostProtocolVersion=5、nodeVersion=24.22.3、pnpmVersion=11.28.5、platform=win32、arch=x64 | `$ASAR/dsh/desktop-runtime.json` |
| dsh-pocket | `2.16.4`，`GPL-2.0`，npm 最近修改 `2026-12-30T13:41:36Z` | `npm view dsh-pocket ...`；已解包到 `tmp-gw/pocket/package/` |
| dsh-mobile | `0.9.24`，`Apache-2.0`，npm 最近修改 `2026-12-30T12:01:20Z` | `npm view dsh-mobile ...`；已解包到 `tmp-gw/mobile/package/` |
| 当前桌面 Host 进程 | PID 45856，命令行 `DeepSeek Harness.exe --expose-internals .../app.asar/dsh/node_modules/@deepseek-ai/dsh-desktop-host/lib/index.js ...` | `Get-CimInstance Win32_Process` |
| 当前监听 | `127.0.0.1:55095`（OwningProcess=45856） | `Get-NetTCPConnection -LocalPort 55095 -State Listen` |
| 当前桌面窗口载体 | Electron 主进程把界面加载为 `dsh-app://app/`（并非直接用浏览器打开 55095）；`main.js:27073` | `$ASAR/lib/main.js`（打包后的 Electron 主进程） |
| profile | `C:/Users/MLTZ/.dsh/profiles/desktop`；bundles 含 `@deepseek-ai/dsh-base`、`@deepseek-ai/dsh-web-app`、`@deepseek-ai/dsh-desktop-host` 以及用户插件；**没有** dsh-pocket / dsh-mobile | `profile/package.json` |
| cloudflared | 不在 PATH；`~/.dsh/dsh-pocket` 目录不存在 | `Get-Command cloudflared`；`fs.existsSync` |

缩写约定：下文 `$ASAR` = `C:/Users/MLTZ/AppData/Local/Programs/DeepSeek Harness/resources/app.asar`，`$PKG` = `$ASAR/dsh/node_modules/@deepseek-ai`。行号来自 asar 内文件实际内容（`fs.readFileSync` 解出）。

### 2.2 端口是怎么选的、每次启动会变吗？

**会变，每次启动随机。**

1. Electron 主进程生成桌面私有凭据并发给 Host 子进程（见 2.3）。
2. Host 子进程 `dsh-desktop-host/lib/index.js:786-800` 通过 `runProfile` 传入固定参数：`--no-open --host 127.0.0.1 --port 0`。
3. `dsh-host-webserver` 调用 `server.listen(0, ...)`（`src/index.ts:742-748`），随后 `listenedPort = server.address().port`；`get port()`（`475-478`）返回 OS 分配值；`getOrigin()`（`500-507`）返回 `http://127.0.0.1:<port>`。
4. 就绪后 Host 回报 `{type:"ready", url:"http://127.0.0.1:<port>/", injections}`（`dsh-desktop-host/lib/index.js:952-961`），Electron 校验 URL 必须是 `127.0.0.1` 根路径（`main.js:18162-18169`）。

当前 `55095` 是 45856 号进程这次分到的端口。**插件不能写死 55095 或 3080**，必须在运行时读 `ctx.webServer.port`（或 `getOrigin()`）。

### 2.3 启动凭据 / 登录凭据：两条独立的认证路径

#### A. 桌面私有凭据（Electron 主进程 ↔ 自己的 Host）

- Electron 主进程 `DesktopParentAuthentication`：`randomBytes(32).toString("base64url")` → 43 个字符的 secret（`main.js:17863-17898`），经私有 IPC 发送 `{type:"desktop-auth", secret}`；只有送过一次并成功后才返回 `readyCookie()` → `dsh-desktop-session=<secret>`（`main.js:17893-17897`）。
- Host 主入口安装接收器并严格校验格式 `^[A-Za-z0-9_-]{43}$`（`dsh-desktop-host/lib/index.js:695-740`）。
- `dsh-host-authentication-desktop/src/index.ts`：用 `readSecret()` 拿到 secret，注册 `connection:authentication` 验证器，只接受单个 `dsh-desktop-session` cookie 值等于 secret（`timingSafeEqual`；多个同名 cookie、格式错误都拒绝），成功后复用同一个 `owner` Peer。README 明确说凭据「绝不进入浏览器 Cookie 存储；renderer 只收到普通启动数据」。
- Host 自己启动后，也用它认证一次来拿 Peer，用于渲染 index 注入（`dsh-desktop-host/lib/index.js:948-953`）。
- Electron 窗口把界面加载为 `dsh-app://app/`（`main.js:27073`）；对非 `/assets/`、`/favicon.svg` 等的请求，经 `protocol.handle` 调 `forwardWebRequest(request, hostUrl, hostCookie)`（`main.js:27432-27441`、`22298-22329`）：删除原 `host/origin/cookie/sec-fetch-site`，设 `cookie: <hostCookie>` 再用 Node fetch 访问 Host。WebSocket 另有 `onBeforeSendHeaders`：仅主窗口、目标为 Host 的 ws、`Origin` 必须是 `dsh-app://app`，随后把 `origin` 改写成目标 origin、附上 `cookie`、设 `sec-fetch-site: same-origin`（`main.js:27475-27497`）。

**结论：`dsh-desktop-session` 这个 secret 无法（也不应该）被网关拿去用——它不进 profile 文件，也不在浏览器里。**

#### B. 通用启动 token 登录（浏览器可用的那一条，网关会用它）

- 桌面 profile 的 bundles 里包含 `@deepseek-ai/dsh-web-app`；它的 `cordis.patch.yml:277-278` 挂载了 `@deepseek-ai/dsh-host-authentication-token`，`268-275` 挂载 `@deepseek-ai/dsh-client-connection`。`dsh-desktop-host` 的 patch 只额外插入了 `remote-config`，没有禁用 token 认证。
- token 插件在 `webserver/request` 中间件里拦截根路径带 token 的请求：`url.pathname === "/" && url.searchParams.has("token")`（`dsh-host-authentication-token/src/index.ts:96-106`），调用 `BrowserAuth.authorizeIndex`。
- 成功时：`res.writeHead(303, { location: "./", ... })` 并 `Set-Cookie`（`src/browser-auth.ts:425`、`447-458`）。
- cookie 名：`dsh-auth-` + `base64url(sha256(authority))`（`browser-auth.ts:189-190`）；`authority` 在 http 下就是 `Host`（含端口，`152-157`）。所以 **Host 方面端口一变，cookie 名就变**。
- cookie 属性：`Max-Age=...; Path=/; Expires=...; HttpOnly; SameSite=Strict`，只有监听器本身是 TLS 才追加 `; Secure`（`browser-auth.ts:254-255`）。当前桌面 Host 是纯 HTTP，所以 DSH 下发的 cookie **不带 Secure**——手机经 HTTPS 隧道进来时，网关可考虑在边缘补 `Secure`（进阶加固，见 5.4）。
- 入口 URL 由 `webserver/entry-url` 事件收集：`dsh-web-app/src/index.ts:231` 在就绪时 `ctx.emit(ctx.webServer, "webserver/entry-url", appRootUrl(), entries)`；token 插件监听该事件并 push `{label:"dsh web", url: auth.authenticatedUrl(baseUrl), open:true}`（`host-authentication-token/src/index.ts:200-201`）。该 URL 带 `?token=...`，在 Host 重启前可重复使用。
- 另有一条给 API 客户端用的匿名精确路由 `GET /connect`（`CONNECT_PATH`，`src/index.ts:108` 起；README 说明 `?token=...&interactions=answer|none` → 302 + API Cookie + Mux 目标），不是给页面浏览用的。

**实测证据：** 向 `http://127.0.0.1:55095/?token=invalid-token-xyz` 发 GET（Host=回环）得到 `401`，正文 `dsh web authentication required; reopen the URL printed by dsh web.` —— 证明当前桌面 Host 中 token 中间件确实在工作。

**新插件不要依赖 `ctx.connection.authenticatedUrl`**：在 0.4.0-rc.2 的 asar 里搜索，`authenticatedUrl` 只出现在 `dsh-host-authentication-token` 内部（`BrowserAuth`），`dsh-client-connection` 中已没有这个方法。可用的是公开事件 `webserver/entry-url`。

### 2.4 外部浏览器直连会被拒吗？——会（已实测）

`dsh-client-connection/src/api-request-trust.ts:113-150` 的 `isTrustedApiRequest`，对匹配到的所有路由（包括 `anonymous` 和 `required`）在验证凭据之前执行：

1. **Host 栅栏**：`Host` 必须能解析，且满足以下之一：回环（`localhost`、`[::1]`、`127.0.0.0/8`，`loopback-hostname.ts`）、等于监听器绑定的 IP 字面量（端口不限）、或匹配配置项 `trustedHosts`（`host:port` 精确，或只写 `host` 匹配任意端口）。不采信 `X-Forwarded-*` 或 `Origin`。
2. **跨站栅栏**：`sec-fetch-site: cross-site` 一律拒绝。
3. **Origin 栅栏**：若带 `Origin`，必须是当前 Host 的同一 authority（按 Origin 的 http/https 解析 Host 做 WHATWG 归一化）；`null`（沙箱 iframe、file:）拒绝；不带 `Origin` 时只要 Host 通过即可（curl 这类客户端因此能过来源检查——但还要过认证）。
4. 这套检查同样作用于 WebSocket upgrade（`webserver/authorize` 与 Connection 的 upgrade 准入）。

#### 本次只读探测结果（全部无凭据、GET/握手，不产生副作用）

| 探测 | 结果 | 解读 |
|---|---|---|
| `GET /`（默认 Host 127.0.0.1:55095） | `401` + 官方登录页（`<title>Connect to this Host</title>`，含 token 输入与 pairing 元素；CSP `default-src 'none'; script-src 'self' 'unsafe-inline'; ...`） | 未登录浏览器能看到登录页；该页来自 `dsh-client-remote-connection` 的匿名根路由（`src/index.ts:194-219`，CSP 在 208 行一致） |
| `GET /`，Host=`evil.trycloudflare.com`，Origin=`https://evil.trycloudflare.com` | `403 forbidden` | 外域 Host 被拒；即使 Origin 与恶意 Host 相同也不行 |
| `GET /`，Host=127.0.0.1:55095，Origin=`https://evil.trycloudflare.com` | `403 forbidden` | 回环 Host 也救不了不匹配的 Origin |
| `GET /`，Host=127.0.0.1:55095，Origin=`http://127.0.0.1:55095` | `401` 官方登录页 | 同源但没凭据 → 只是未认证 |
| `GET /?token=invalid...`，加 `sec-fetch-site: cross-site` | `401` 纯文本 `dsh web authentication required...` | 根路径 token 路由被触发；无效 token 拒绝 |
| `GET /api/remote.mux`（无 cookie，Host 回环） | `401 unauthorized` | API/WS 路由要求认证 |
| `GET /assets/index-B4LutSwI.js`、`GET /favicon.svg`（Host 回环） | `200`，`cache-control: no-cache` | 静态资源匿名可读，但仍要过来源检查 |
| WS `GET /api/remote.mux` Upgrade，Host=evil.trycloudflare.com，Origin=https://evil... | `403 Forbidden` | WebSocket 同样被 Host/Origin 栅栏拦下 |
| WS Upgrade，Host 回环，无 cookie，无 Origin | `401 Unauthorized` | 过了来源，但没过认证 |
| WS Upgrade，Host 回环，Origin=`http://evil.trycloudflare.com` | `403 Forbidden` | Origin 不匹配被拒 |

**结论：** 直接用普通端口转发或普通 `cloudflared tunnel --url http://127.0.0.1:55095` 把一个「浏览器」引到 55095 是行不通的（会被 403 挡在页面前）。只有「带正确 Host/Origin 改写 + 已有 DSH cookie」的代理才能通。

### 2.5 WebSocket / SSE / 资源路径

- **HTTP 一元 RPC**：挂在 prefix `/api` 上（`dsh-client-connection/src/api-path.ts`：`API_PATH = "/api"`；路由注册 `src/index.ts:124-134`，`auth: "required"`）。普通 fetch POST 走这里。
- **WebSocket**：唯一核心数据通道 `/api/remote.mux`（`dsh-api-gateway/src/stream-protocol.ts:8`：`REMOTE_STREAM_MUX_PATH`）。`dsh-api-gateway/README.zh.md` 说明：Client 插件激活时打开它；只接受文本消息；Host 每 `websocketHeartbeatIntervalMs`（默认 2 秒）发 Ping，连续两个周期无活动会终止连接；默认协商 `permessage-deflate` 压缩（≥1024 字符的 JSON 文本帧）。**所以网关最好做「原始字节透传」，不要自己终结/重发 WebSocket 帧**，否则要把压缩、ping/pong、分片都处理对。
- **SSE**：在 0.4.0-rc.2 的 asar 里全量搜索 `text/event-stream`，只命中对外 LLM/MCP 客户端和实验性 inspector；**DSH 自己的浏览器连接不用 SSE**（用 `/api/remote.mux`）。`dsh-host-webserver/src/index.ts:317` 明确 SSE 不参与 gzip 压缩。因此网关的核心要求「HTTP + WebSocket」已覆盖 DSH 本身；但对第三方插件可能用到的 SSE，代理应原样透传、不缓冲不压缩。补充：`dsh-mobile` 文档引用的 Cloudflare 官方限制称 **quick tunnel 不支持 SSE**，且最多 200 个并发进行中请求（`tmp-gw/mobile/package/docs/CLOUDFLARE_TUNNEL.md:19-21`）。
- **静态资源与页面**：`dsh-host-frontend-static` 占据 webserver 的回退席位：`/` 与配置的 index 需要 `required` 认证；其他文件 `anonymous`（但来源检查照做）。它在 HTML 中注入 `<base href="./">`（`src/index.ts` apply 部分）。插件自己的路由（如 `/plugins/...` 的 bundle、`/connect`、各 API 前缀）都工作在同一根路径下。**透明反向代理不需要重写资源路径**；这是 dsh-pocket/dsh-mobile 都采用「路径不变、只改头与认证」的原因。
- **CSP**：本次实测的未登录登录页带严格 CSP（来自 remote-connection）；应用首页是否带 CSP 由 `frontend-static` 决定——其源码未设置 CSP 头。因此注入脚本之类的手段在首页可行（dsh-pocket 正是这么注入 polyfill 的）。

### 2.6 官方自带的「远程连接/配对」：存在，但在 Desktop 里不是开箱即用

- `@deepseek-ai/dsh-web-app` 的 patch（`cordis.patch.yml:403-404`）挂载了 `@deepseek-ai/dsh-client-remote-connection`。它实现了：二维码登录、私密登录链接、owner 审批的配对、独立的 Remote cookie、设备管理（README.zh.md 详述）。
- Host 端注入 `connection`、`connection:authentication`、`credentials`、`webServer`、`webApp`（`src/index.ts:72`），注册匿名根路由 `/` 来返回登录页/兑换 QR（`169` 起、`194-219`），以及匿名配对路由 `pairing/*`。上面的实测 401 登录页（标题 `Connect to this Host`、含 pairing 元素、CSP 与 `src/index.ts:208` 完全一致）证明**它在当前 Desktop Host 中确实已挂载**。
- 但它的部署判定在 `src/index.ts:321-336`：读取 `webApp.getAdvertisedUrl()`（`dsh-web-app/src/index.ts:207-208` 返回 `publicUrl ?? ctx.webServer.getOrigin()`）；Desktop 没有 `publicUrl`，因此公告地址是 `127.0.0.1:55095` → 返回 `availability: "unreachable-host"`（`localhost`/`[::1]`/`127.*` 都这样），`loginUrlAllowed` 取决于来源准入。README 也写明「Desktop 窗口隐藏此入口」。
- 因此：官方配对/二维码能力在 Desktop 里**没有可用的入口，也没有可被手机访问的公告地址**；`loginUrl()` 还是 owner-only Remote 方法。它能作为架构参考（并证明「一个网关插件可以为整个 Host 注册 owner 凭据提供者」的扩展点是官方也在用的），但不能指望它直接解决 Desktop 手机访问。
- （未验证的备选：在 Desktop profile 的 patch 里覆盖 `connection.trustedHosts` 与 `web-runtime.publicUrl` 指向固定隧道域名，并改用 named tunnel；再依赖 `remote-connection` 的登录/配对页。这需要改 profile 配置且与随机端口不匹配，本次未做、未测，不适合小白直接照做。）

## 3. dsh-pocket 2.16.4 架构拆解（GPL-2.0）

### 3.1 包与规模

- 单包插件；`package.json`：`main: lib/index.js`、`license: GPL-2.0`、`engines.node >= 22`、peer `@deepseek-ai/cordis ^4.0.1`，唯一运行时依赖 `qrcode`；`dsh.bundle.patch = ./cordis.patch.yml`，插入 id 为 `dsh-pocket` 的一行。`dsh.client` 注入若干客户端 UI 包，提供设置页「手机访问」与移动端适配（client 目录，编译后 `client/client.js` 约 184 KB）。
- Host 端代码量：`lib/index.js` 560 行、`service.mjs` 869 行、`proxy.mjs` 1560 行、`tunnel.mjs` 747 行、`web-rpc.js` 444 行、`settings.mjs` 287 行、`restart.js` 119 行、`ip.mjs` 25 行，共计 **约 4611 行 / 245 KB**（其中代理+隧道+服务+入口的核心是 3736 行）。可见「稳定」不是几百行能覆盖的。

### 3.2 如何拿到本机 webserver 地址/凭据

- `const inject = ["connection", "webServer"]`（`lib/index.js:27`）；上游端口直接取 `ctx.webServer?.port`（`333-339`），拿不到就报错不启动。上游 host 由 `ip.mjs` 的 `upstreamHost()` 给回环地址。
- **不注册到 DSH 自己的 webserver 上，而是另起一个代理 HTTP 服务器**（见 3.4）。
- **启动 token 解析器**（`lib/index.js:276-331`、`383-412`、`459-467`）：
  - 用 `ctx.on("webserver/entry-url", handler, { global: true })` 订阅；注释解释事件以 WebServer 为 subject 分发，不带 global 会收不到（`399-411`）。
  - 若缓存为空（插件加载晚于 WebApp 就绪，事件只发一次），主动 `ctx.emit(ctx.webServer, "webserver/entry-url", "http://127.0.0.1:<port>/", entries)` 触发一次收集（`394-397`）。
  - 遍历 entries 的 URL，取 `searchParams.get("token")`；缓存取最后一次；5 秒内不重复触发。
  - 旧版回退 `ctx.connection.authenticatedUrl`（仅当存在时；0.4.0-rc.2 已不存在）。
- 拿到 token 后怎么用见 3.3。

### 3.3 登录页与两层认证的实现

**网关自己的认证（前台）：**

- 密码（PIN）按 Host 分类：`classifyHost()`（`proxy.mjs:343-365`）把 loopback/私网/`.local` 视为 LAN，其他一切域名（含 trycloudflare 和自建隧道域名）视为 public（fail-closed）。public 用 `$DSH_HOME/dsh-pocket/token`，LAN 用 `$DSH_HOME/dsh-pocket/token-lan`；默认由密码学随机数生成 8 位数字 PIN，用户可自定义 8–64 位字母数字（`index.js:57-127`）。
- 登录页：`POST /pocket-login`（表单 action 见 `proxy.mjs:296`；处理见 `1047-1109`）；校验成功后 `302` 到 `/?dsh-pocket-auth=1`，并种 cookie `dsh_pocket_token`（`HttpOnly; SameSite=Lax; Path=/; Max-Age=30 天`，HTTPS 判断下可加 `Secure`；`proxy.mjs:143-150`、`594-597`、`1093-1099`）。cookie 值是 `sha256(PIN + ":" + sessionKey)`，`sessionKey` 是每次进程启动的随机 16 字节（`index.js:448`）——**DSH 重启后需重新输 PIN**。
- `?token=<PIN>` 也可登录（带限速），且会补种 cookie（`proxy.mjs:1150-1153`）。
- 限速：单 IP 60 秒内失败 ≥5 次锁 60 秒；全局 1 分钟内失败 >50 次锁 30 秒；登录成功清计数。`clientIp()` 优先 `cf-connecting-ip`（Cloudflare 隧道写入的真实 IP），否则 socket 地址，**不信任客户端 X-Forwarded-For**（`proxy.mjs:160-242`）。
- HTTP 与 WS upgrade 都跑同一套认证；受保护入口若拿不到 PIN 一律拒绝（fail closed）。

**转发到 DSH 时的认证（换票）：**

- 只对 `GET /` 且请求还没有 `dsh-auth-*` cookie 时，把 `?token=<launch token>` 加进上游 URL（`proxy.mjs:781-792`，调用点在 `1177-1191`）。上游 token 插件验证后 `303` 回干净的 `/` 并 `Set-Cookie: dsh-auth-<hash(authority)>`。
- 代理把 `Set-Cookie` 原样传回浏览器；同时从 Set-Cookie 里**学习**上游实际用的 cookie 名（`1203-1221`），并用 `dsh-auth-` + `base64url(sha256("127.0.0.1:<port>"))` 预计算候选名（`776-779`），用于判断“当前是否已有可用会话”。只保留当前一个名字：端口变了、旧名字要淘汰。
- 如果浏览器带着旧 cookie 访问首页得到上游 `401`（HTML 导航），代理 `303` 到 `/?dsh-pocket-auth=1` 强制重新走一次 token 握手（`1223-1245`）。
- **Safari 坑**：`http://IP` 源上 Safari 不保存 3xx 响应下发的 cookie，会导致「补 token → 303 → 浏览器没 cookie → 再补 token」死循环。dsh-pocket 的解法：把这次 `303` 改写成 `200` 的过渡页（保留 `Set-Cookie`，用 meta refresh 跳回 `/`）；并统计每个 IP 的握手次数，超过 3 次给提示页（`proxy.mjs:794-807`、`1251-1265`、`854-900`）。注释称这是 issue #91 的修复。
- 说明：dsh-pocket 代码与 README 面向 dsh web（注释常提 dsh >= 0.1.2-alpha），但在 0.4.0-rc.2 中它依赖的 `webserver/entry-url`、根路径 token 交换、`dsh-auth-*` cookie 名算法、`/api` 与 WebSocket 路径都仍然存在且实测吻合（见第 2 节）；**我们仍未安装它做端到端验证**，是否与 2.16.4 完全兼容需要后续冒烟测试。

### 3.4 独立反向代理：关键行为

`createPocketProxy()`（`proxy.mjs:968-1558`）用 `node:http.createServer` 监听 `0.0.0.0`，端口 `3081` 起顺延最多 10 个（`service.mjs:489-520`），默认 upstream 是 `127.0.0.1:<dshPort>`。核心点：

- **改头**：`loopbackAuthority()`（`proxy.mjs:655-682`）删除 hop-by-hop 头（`connection`、`keep-alive`、`te`、`trailer`、`transfer-encoding`、`upgrade` 等，以及 `Connection` 头点名的头），把 `Host` 设成 `<upstream host>:<port>`、`Origin` 设成 `http://<authority>`、`Referer` 改写到同 authority（协议也改 http）、`Sec-Fetch-Site: same-origin`。WS 握手时保留 `connection`/`upgrade`。**这正是绕过 2.4 节 Host/Origin 栅栏的“翻译器”。**
- **透明路径**：不改 URL 路径；只清理历史遗留的 `dsh-desktop-*` 查询参数（`stripDesktopMarkers`，`proxy.mjs:710` 起；新版已不用但旧书签可能带）。
- **HTML 注入**：若 `injectHtml` 存在且响应是未压缩的 `text/html`，在 `<head>` 后插入脚本（`1313-1341`）；为拿到未压缩 HTML，HTML 请求会把 `accept-encoding` 改成 `identity`（`1157-1162`）。桌面端注入 `DEFAULT_INJECT`（`crypto.randomUUID` polyfill + `__DSH_TRANSPORT__` 兼容 shim，`proxy.mjs:37-124`、`index.js:438-440`），用于让手机页面在非桌面外壳下正常启动。注入后的 HTML 禁缓存。
- **压缩**：未被注入的较大 `application/json` / `text/*` 响应由代理按客户端支持转成 br 或 gzip（`br` 质量 6）以省流量（`1342-1376`）；**SSE 不压缩、直接 pipe**；已有 `content-encoding` 的跳过。
- **WebSocket**：`server.on("upgrade")`（`proxy.mjs:1404-1534`）跑同一套 Host 策略与 PIN 认证；用 `loopbackAuthority(..., {keepUpgrade:true})` 改头后 `http.request` 到上游，上游 `upgrade` 事件来了就把原始 `101 Switching Protocols` + 上游响应头回写给客户端，然后 `socket.pipe(proxySocket)` 双向原样转字节；客户端握手时随带的首帧（`head`）在 `proxyReq.end()` 之前写给上游（`1522-1528`；否则 DSH mux 可能丢首帧）。处理半关闭（`end` 即 teardown）、上游 RST（`resetAndDestroy`）、双方 error，防止半开连接占满 DSH 槽位；并带一个只读帧、不发帧的心跳探测（`attachWebSocketHeartbeat`，30s 间隔）。
- **默认上游认证不依赖 cookie 名字固定**：由 3.3 的学习逻辑解决端口变化；这是 dsh-pocket 多次 bugfix（#185、#239 等）攒出来的。

### 3.5 如何起 cloudflared

`lib/tunnel.mjs`（747 行）是完整的隧道管理器：

- **找二进制**：优先 PATH 里的 `cloudflared`；否则找 `$DSH_HOME/dsh-pocket/bin/cloudflared.exe`（或手动放置的发布资产名）；否则从 GitHub Release 下载（Windows 是 `cloudflared-windows-amd64.exe`），支持多加速源（GitHub 直连、ghproxy.net、gh.ddlc.top、gh-proxy.com）与分段下载；macOS/Linux 优先清华 Homebrew bottle 镜像（`tunnel.mjs:124-515`）。
- **quick tunnel 启动命令**：`cloudflared --no-autoupdate tunnel --url http://127.0.0.1:<代理端口> --protocol http2 --metrics 127.0.0.1:<空闲端口>`（`tunnel.mjs:655-666`）；显式给 metrics 端口是为了探活自愈；**启动时剥离所有代理环境变量**（`cloudflaredEnv`，`96-107`），避免继承本机 HTTP(S)_PROXY 导致隧道数据面异常（README 中大量 1033/1016 故障的根因）。
- **从 stderr 读公网 URL**：正则 `https://(?!api.)[a-z0-9-]+.trycloudflare.com`（`tunnel.mjs:24`），排除 `api.trycloudflare.com`；说明 quick tunnel 每次重启 URL 都会变。
- **就绪/自愈**：轮询刚分配的 metrics 端口上的 `/ready`（`probeTunnelReady`，`tunnel.mjs:76` 起；`service.mjs:706-770`），默认每 20 秒一次，连续 3 次失败判定失联；连续 5 次重建后停手，稳定 10 分钟才重置重建次数；退避 5s→120s；启动有 30 秒宽限；考虑到 Cloudflare 429 限流，冷却 10 分钟并最多自动重试 3 次（`service.mjs` 顶部参数与 `checkTunnelHealth`）。
- **named tunnel**：`cloudflared --no-autoupdate tunnel --protocol http2 --metrics 127.0.0.1:<port> run`，令牌放在环境变量 `TUNNEL_TOKEN`（`tunnel.mjs:541-552`），域名固定；quick 每次就绪时轮换公网 PIN，named 不自动轮换（`index.js:470-480`）。
- **收尾**：`kill` 先 SIGTERM，3 秒未退再 SIGKILL（`tunnel.mjs:633-646`）；插件 `ctx.effect` 的 disposer 里 `await service.dispose()` 关闭代理与隧道（`index.js:553-556`）；启动中若已卸载有栅栏（`service.mjs:489-520`）。
- 桌面端：检测到 Electron（`process.versions.electron` / `ELECTRON_RUN_AS_NODE`）时**禁用插件内的更新/重启**（`index.js:356-364`），因为它们由桌面版自己管理。README「DSH Desktop」一节称桌面版扫码同屏正常可用，仅第三方 `dsh-plugin-desktop` 的 advanced 模式不支持。

### 3.6 它处理的边界情况（稳定性的真实成本）

从代码可数出的坑（每条都对应实际 bugfix / issue 注释）：

1. 插件加载晚于 `webserver/entry-url` 首次事件 → 主动 emit 兜底。
2. 事件 subject 隔离 → 必须 `{global:true}` 订阅。
3. WebApp 只发一次入口事件 → 兜底重取 + 5 秒节流。
4. 端口变化 → cookie 名含 authority 的 sha256 → 学习名 + 预计算名 + 401 重握手。
5. Safari 不存 3xx cookie → 200 过渡页 + 计数上限。
6. 失效旧 cookie 存在导致“看起来已登录” → 只有上游 200 才认为有效。
7. 上游 303/301 循环 → 只清根路径 token 注入；条件判断。
8. WS 半关闭、RST、handshake `head`、无活动检测。
9. 压缩与 HTML 注入冲突 → 对 HTML 请求 identity；SSE 不压缩。
10. `?token=` 穷举旁路（包括 WS upgrade 与查询参数）→ 统一限速；比较用常量时间。
11. 反向代理/隧道自身故障：`cloudflared` 进程在但隧道失效 → metrics `/ready` 自愈；429 冷却；代理环境变量剥离。
12. 客户端 IP：只信 Cloudflare 写入的 `cf-connecting-ip`，不信 XFF。
13. 配置错误 fail-closed（受保护 Host 没 PIN 时拒绝所有请求并告警）。
14. 子进程/服务器生命周期防泄漏（卸载竞态、游离监听、孤儿 cloudflared）。

这些加上 UI/设置/二维码/更新提示，就是 `4611` 行 Host 代码的来源。

## 4. dsh-mobile 0.9.24：更成熟但远不是「轻量网关」（Apache-2.0）

- 包：`main: ./index.mjs`；`license: Apache-2.0`；依赖 `ws`、`qrcode`、`selfsigned`、`bonjour-service`、`web-push`、`eventsource-parser`、`@noble/hashes`；可选依赖含各平台 funnel sidecar（iroh）。
- **规模**：Host 侧 `lib/index.mjs` 是打包后的单文件，`36193` 行 / 约 1.46 MB；`lib/client.js` 约 32143 行 / 1.9 MB；另有 `mobile-layout.js` 等。它包含 Android App 协议、PWA、推送、7 种远程通道（iroh、cpolar、cloudflared quick/named、Tailscale Funnel、自有 FRP、Tailscale/自建反代/托管 Caddy 等）、TLS、设备配对、移动端布局、安全遥测（Sentry，可通过 `DSH_MOBILE_SENTRY_DSN=` 关闭）——不是单一「扫码网关」。
- 插件入口：`const inject = ["webServer", "commands", "connection"]`（`lib/index.mjs:33114-33120`）；`apply(ctx, config)` 在 `34057`。bundled patch 默认：`listenHost 127.0.0.1`、`listenPort 3443`、`allowedCidrs [127.0.0.0/8]`、`tls.mode disabled`、`initiallyEnabled false`（`cordis.patch.yml`）。即它默认也**另起独立网关监听**，不是复用 DSH 的 listener。
- 拿 upstream 地址：`resolveWebServerUpstreamOrigin(webServer)` 优先 `webServer.getOrigin()`，否则 `http://127.0.0.1:${webServer.port}`，并校验必须带显式端口、http、无路径凭据（`lib/index.mjs:33459-33469`）。
- 拿 upstream 登录 URL：`upstreamAuthenticatedUrl(ctx, upstreamOrigin)`（`lib/index.mjs:33194-33240`）：若 `connection.authenticatedUrl` 存在用它；否则 `ctx.emit(webServer, "webserver/entry-url", upstreamOrigin.origin, entries)`，在 entries 中找 `?token=`；也接受 Remote 的 token 链接。随后 gateway 用它换上游 cookie（注释 `33194-33211` 说明「没有 token URL 就是需要新 cookie，否则返回 upstream_unavailable，不能当无认证放行」）。
- 架构（README「工作原理」）：手机 → 局域网 HTTPS 或远程 HTTPS → 网关核心（Host face 做发现、配对、HTTPS、回环代理、扩展注册表；Client face 做移动布局）→ 回环代理到原生 DSH Web 与 Host。安全章节写明：移动网关以 DSH 本机操作者身份代理请求，支持普通插件路由的 `GET/HEAD/POST/PUT/PATCH/DELETE`，写请求仍校验配对 Session、精确 Origin 与 CSRF；没有配对的请求进不了 DSH。
- 配对模型（`packages/mobile-skill/references/pairing.md`）：一次性配对码由 32 字节随机数生成 43 字符 base64url，默认 120 秒（iroh 5 分钟），只在内存存 SHA-256 摘要+过期时间，**不写盘**；配对接口 `POST /mobile-access/auth/pair`（浏览器）与 `native-pair`（App）、`renew`、`logout`；设备记录存 `devices.json`（只存 token 的 sha256 摘要、90 天 TTL、默认最多 32 台）；session 8 小时；CSRF；失败 8 次/60 秒限速。
- 通道文档：`docs/CLOUDFLARE_TUNNEL.md:19-21` 记 Cloudflare 限制：quick tunnel 无可用性保证、最多 200 并发进行中请求、**不支持 SSE**；dsh-mobile 自己用 SSE 传递扩展变更/任务完成/在线设备撤销，quick 下退化为轮询。README 远程访问表称 quick tunnel 长期使用常断连，只宜临时/测试，长期建议 named tunnel 或其它通道。
- **可借鉴之处（Apache-2.0 允许带署名/许可声明复用）**：`upstreamAuthenticatedUrl` 的双路径 token 解析（含新 0.4.0 事件与旧 API）、配对码的一次性/哈希存储模型、`/mobile-access/auth/*` 的 cookie+CSRF 划分、WebSocket 路径白名单、TLS/原生信任。但它的 gateway 是编译后的大单文件，模块边界不清晰；直接摘取的部分有限。**它不是「更简单的网关实现」**；若要基于它改，等于接手一个 3.6 万行的工程。

## 5. 自研可行性判断

### 5.1 技术上可行吗？——可行

两个成熟插件都证明了同一套模式：

1. 在 DSH Host 进程里跑一个 Cordis 插件（能访问 `ctx.webServer`、`ctx.connection` 等）。
2. 用 `ctx.webServer.port` / `getOrigin()` 找到上游 loopback 地址（随机端口，不必硬编码）。
3. 通过 `webserver/entry-url`（`{global:true}` 订阅 + 可主动 emit）拿带启动 token 的入口 URL。
4. 自己起 `node:http` 服务器（别用 55095 这个只绑 loopback 的 listener）；HTTP + upgrade 都处理。
5. 把入站请求的 Host/Origin/Referer/Sec-Fetch-Site 改写成 loopback 同源；对根路径 `GET /` 在无 DSH cookie 时补 `?token=`；把上游 `Set-Cookie` 与响应原样转发。
6. 自己做 PIN/配对登录、cookie、限速（或注册到 DSH 的 `connection.authentication`，见下）。
7. 用子进程拉起 `cloudflared` quick tunnel 指向自己的端口，读 URL；或第一版让用户手动跑 cloudflared。

### 5.2 需要 hook 哪些 Cordis 服务/接口

| 目的 | 接口 / 事件 | 核实到的事实 | 证据 |
|---|---|---|---|
| 上游地址 | `ctx.webServer.port`（数字，绑定时才有）、`ctx.webServer.getOrigin()` | Desktop 传 `--port 0`；port getter 是 OS 分配值；getOrigin 在 bind 前抛错 | `$PKG/dsh-host-webserver/src/index.ts:475-507`；`dsh-desktop-host/lib/index.js:794-800` |
| 启动 token | `ctx.on("webserver/entry-url", handler, { global: true })`；必要时 `ctx.emit(ctx.webServer, "webserver/entry-url", baseUrl, entries)` | 事件由 webApp 就绪时发一次；token 插件把带 `?token=` 的 entry 推入 entries；0.4.0-rc.2 无公开 `connection.authenticatedUrl` | `$PKG/dsh-web-app/src/index.ts:231`；`$PKG/dsh-host-authentication-token/src/index.ts:200-201`；`dsh-host-webserver/src/index.ts:42-49` |
| 根路径换 cookie | 向上游发 `GET /?token=<启动 token>` | 上游返回 `303 Location: ./` + `Set-Cookie: dsh-auth-<b64url(sha256(authority))>=...; Max-Age; Path=/; HttpOnly; SameSite=Strict`（TLS 时才有 Secure） | `$PKG/dsh-host-authentication-token/src/browser-auth.ts:152-157,189-190,254-255,425,447-458` |
| 自己的认证（可选 A） | `ctx.connection.authentication.register(provider)`；`ctx.connection.createPeer({principal:{kind:"owner"}})` | 官方 Desktop/Remote 正是通过这个公开扩展点注册自己的 owner 认证；provider 同步返回 PeerScope 或 undefined | `$PKG/dsh-host-authentication-desktop/src/index.ts`；`dsh-client-connection/src/authentication.ts` |
| 自己的认证（可选 B） | 网关自己校验 PIN/cookie，只在代理层放行 | 不依赖 DSH 认证 provider，转发前注入/换取 DSH cookie（dsh-pocket 路线） | `tmp-gw/pocket/package/lib/proxy.mjs` |
| 生命周期清理 | `ctx.effect(() => () => { server.close(); kill tunnel; ... })` | 插件卸载/重载/进程退出必须回收 listener、socket、子进程 | dsh-pocket `index.js:553-556` |
| 本地 UI/RPC（可选） | `ctx.webServer.register()` 注册自家 `/...` 路由（只在 127.0.0.1 上） | 可用于设置页的 QR/状态读取；不能用于手机直连 | `dsh-host-webserver/src/index.ts:515-536` |
| 客户端界面（可选） | `dsh.client` 入口与客户端插件体系 | dsh-pocket 用它做设置页 | `tmp-gw/pocket/package/package.json` |

**不能/不要做的：**

- 不要试图改 Desktop 的启动参数（`--host/--port` 写死在 `dsh-desktop-host/lib/index.js:794-800`）；Cordis 插件也拿不到「配置 webServer 重新监听」的公开接口——`WebServer` 只在激活时监听一次。
- 不要指望在 `ctx.webServer.register()` 里加一个路由就能让手机从公网访问：那个 listener 仍绑 127.0.0.1，而且所有匹配路由都先过 Host/Origin 栅栏（`api-request-trust.ts:113-150`）。
- 不要复用 `dsh-desktop-session` secret（拿不到，也不应拿）；用启动 token 换 cookie 才是插件可用路径。

### 5.3 300–800 行能到什么程度？

| 范围 | 估计行数 | 能做到 |
|---|---|---|
| 最小原型（POC） | 300–500 | 独立 HTTP 监听；改写 Host/Origin/Referer/Sec-Fetch-Site；转发 HTTP；原始 pipe WS；根路径补 token 并由浏览器存 cookie；单一 PIN 登录 + HttpOnly cookie；`cloudflared` spawn + 从 stderr 取 URL。可验证「手机能打开、能聊天、能收实时流」。 |
| 可日常自用（未打磨） | 600–900 | 加上基本限速、错误页、退出/轮换 PIN、端口冲突顺延、安全清理、日志、正确的 WS 半关闭处理、配置项、`ctx.effect` 清理。 |
| 接近 dsh-pocket 的成熟度 | 约 3700（Host 端核心）+ 客户端 UI/设置 | 需要处理 3.6 节 14 类边界（Safari 握手、cookie 名变化与重学习、旧 cookie/重定向循环、WS head/half-open、隧道 metrics 自愈、429 冷却、下载多源、桌面检测等）。dsh-pocket 的 4611 行 Host 代码就是现实标尺。 |

**判断：只写给自用/验证，300–800 行完全可行；要作为「稳定给小白用的产品能力」，自研至少要按 3000+ 行规模做，或者直接复用现有插件。** 另一个隐藏成本：没有自动化测试与真实场景矩阵（手机 Safari/Android、Cloudflare 隧道波动、DSH 重启/端口变化、DSH 版本升级），很难长期保持稳定。

### 5.4 自研必须知道的坑（按证据列出）

1. **启动 token 只在根路径交换、且只发一次入口事件**：事件订阅要 `{global:true}`，插件加载晚时需主动 emit；只对 `GET /` 且无 DSH cookie 时补 token，否则 303 循环（`dsh-pocket` `proxy.mjs:781-792`、`index.js:383-412`）。
2. **端口随机 → cookie 名含 authority hash → 重启后旧 cookie 名失效**：要么学习上游 Set-Cookie 名字，要么在 401 时强制重握手（`proxy.mjs:1197-1245`）。
3. **Safari 在 `http://IP` 源上不保存 3xx 响应 cookie**：需要 200 过渡页或强制 HTTPS 隧道（`proxy.mjs:794-805` 注释）。手机主流是 Safari，这条不能忽略。
4. **DSH 的 cookie 在纯 HTTP 上游下不带 `Secure`**（`browser-auth.ts:254-255`）：手机经 HTTPS 隧道访问时，网关可在外层 `Set-Cookie` 补 `Secure`（注意只在外部真是 HTTPS 时补；否则 LAN 直连会失效）。
5. **网关自己的认证必须与 DSH 的 Host/Origin 栅栏同等认真**：受保护 Host 拿不到 PIN 要 fail-closed；统一限速 HTTP 表单、`?token=`、WS upgrade 三条通道；常量时间比较；`clientIp` 若经 Cloudflare 用 `cf-connecting-ip`，不信任 `X-Forwarded-For`；`Host` 头可能被伪造（用不可伪造的 socket 来源给策略设下限）。dsh-pocket 的 `proxy.mjs:1015-1155`、`1404-1459` 可作对照。
6. **WebSocket 是原始字节流的精细活**：握手随带的 `head` 必须在上游 `end()` 之前写出；半关闭要立即双向销毁（`end` → teardown）；上游 `resetAndDestroy` 防僵尸；双方 error 监听防进程崩；DSH mux 默认 2 秒心跳 + permessage-deflate，用「透明 pipe」最稳（`proxy.mjs:1471-1533`；`dsh-api-gateway/README.zh.md`）。
7. **压缩**：SSE 不能压缩/缓冲；注入 HTML 需要 `accept-encoding: identity`；已有编码的响应别再压缩（`proxy.mjs:1157-1162, 1313-1376`）。
8. **cloudflared**：本机 PATH 无 cloudflared；dsh-pocket 会下载（Windows 版 56 MB 左右，多源）；`--no-autoupdate` 需放在全局位置；quick tunnel URL 每次重启变化且排除 `api.trycloudflare.com`；必须剥离代理环境变量；要监控 metrics `/ready` 做自愈；429 要冷却；子进程要 TERM→KILL 并随插件卸载清理。
9. **网络现实**：本次检查 GitHub release 最新为 `2026.12.2`，`cloudflared-windows-amd64.exe` 经 `github.com` 302 跳到 `release-assets.githubusercontent.com` 可达（HEAD 200，`content-length: 56006800`），`ghproxy.net` 镜像同样 200；但 `api.github.com` 本次被限流 403（`API rate limit exceeded`）。cloudflared 自动下载与自愈在你的网络下可能时好时坏，这也是 dsh-pocket 花大篇幅做多源下载与探活的原因。
10. **0.4.0-rc.2 核心无旧版 `desktop-browser-access` 门禁**：在 dsh 各包的 `lib/` 与 Electron `main.js` 中搜索 `decideDesktopBrowserAccess` / `desktop-browser-access` 均未命中（dsh-pocket 里的 403 提示页是给旧版/第三方 dsh-plugin-desktop 的兼容）；dsh-pocket 中检测第三方 Advanced 模式的逻辑与本版本无关。
11. **DSH 版本演进风险**：这整套做法依赖「非公开契约」的细节（事件名、根路径 token 交换、cookie 名算法、mux 路径）。DSH 一次升级改掉其中一项，自研网关、dsh-pocket、dsh-mobile 都要跟进；这是自研维护量的主要来源。

### 5.5 结论：自研 vs 直接用现成

- **如果目标是让 MLTZ 现在就能用手机访问**：直接用 **dsh-pocket**。它就是为这个场景写的，设置页集成、扫码、PIN、cloudflared、桌面检测都齐了；GPL-2.0 只约束「分发/修改后分发」，个人自用装插件没问题。唯一要做的是先在 0.4.0-rc.2 上做一次安装冒烟测试（本报告未安装验证）；若遇到兼容问题，给上游提 issue 或临时降级/换方案，比自研踩坑快得多。
- **如果目标是「DSH手机版」产品要自己掌控网关**：不要从 300–800 行起步就当成品。建议路线：① 先做 300–500 行 POC 验证链路（1–2 天）；② 决定许可证路线后复用成熟实现：要宽松许可 → 参考/摘取 dsh-mobile（Apache-2.0，带 NOTICE/许可声明）；能接受 GPL 或只是内部用 → 直接 fork dsh-pocket 的思路甚至代码（GPL-2.0 传染性只在你分发时约束；内部自用/修改不对外分发义务较轻，但分发必须开源同许可）；③ 测试矩阵覆盖 iOS Safari、Android Chrome、DSH 重启换端口、隧道断线、弱网；④ 自研「可日常」预算 2–4 周而不是一个周末。
- **dsh-mobile 不是「更简单的实现」**：它 3.6 万行 Host 代码、自带多通道/配对/推送/移动布局/Sentry；可以作为配对安全模型与 multi-channel 的参考，但作为「自研起点」反而更重。若你在意 Apache-2.0，可只参考它的 `upstreamAuthenticatedUrl` 与配对码设计（一次性、只存摘要、限速、CSRF），自己写轻量版本；这是唯一比较现实的「借它来简化」的方式。

## 6. 方案对比一览

| 方案 | 许可 | 上手/安装 | 自研/维护量 | 主要风险 | 适合 |
|---|---|---|---|---|---|
| **dsh-pocket 2.16.4** | GPL-2.0 | 最低（安装后在设置页操作；二维码/隧道自动） | 0（跟随上游更新；必要时提 issue/自己维护 fork） | 依赖未公开契约；GPL；需实测 0.4.0-rc.2；cloudflared 自下载在弱网可能失败 | **首选**：个人/小白立即使用 |
| **dsh-mobile 0.9.24** | Apache-2.0 | 中（更多配置/通道，初始关闭；需开启并配对） | 0（大项目，更新频繁） | 体量大、功能多、间接面大；带 Sentry 遥测（可关）；Host 代码 3.6 万行 | 需要多通道/App/PWA；或要 Apache-2.0 代码参考 |
| 自研轻量插件（300–800 行） | 自定 | 高（要自己写 UI、配置、文档） | 长期维护高（DSH 升级敏感） | Safari/端口/cookie 名/WS/隧道等边界；安全责任全在自己 | POC、学习、或产品早期自控路线 |
| 官方 remote-connection + token 登录 | DSH 自带 | Desktop 下不可直接用（公告地址 loopback → unreachable-host；设置入口隐藏） | 0.1（可能要改 profile 配置，但不可移植） | 随机端口 + 无 publicUrl 的失配；改 profile 有风险 | 仅作参考；Web profile 下配合 named tunnel 可考虑（未验证） |

## 7. 若自研：最小技术方案草图

### 7.1 总体结构

```
手机浏览器 / PWA
   │  HTTPS (可选：局域网 http://电脑IP:3081)
   ▼
cloudflared quick tunnel  (spawn 子进程；或由用户手动运行)
   │  http://127.0.0.1:3081
   ▼
+----------------------------------------------------+
| 网关插件（运行在 DSH Desktop Host 进程内）            |
|  A. Auth：PIN 登录页 / cookie / 限速 / 轮换          |
|  B. proxy：改头 Host,Origin,Referer,Sec-Fetch-Site  |
|  C. upstream auth：entry-url token → DSH cookie     |
|  D. tunnel supervisor：cloudflared + 探活            |
+----------------------------------------------------+
   │  Host/Origin = http://127.0.0.1:<随机端口>
   ▼
DSH Host WebServer 127.0.0.1:<随机端口>（0.4.0-rc.2 自带）
   - token 插件：根路径 ?token= → 303 + dsh-auth-* cookie
   - /api/* 一元 RPC（HTTP POST）
   - /api/remote.mux（WebSocket：2s ping + permessage-deflate）
   - 前端静态资源 / 插件 bundle（多数匿名，但仍过来源检查）
```

### 7.2 模块与接口（建议）

| 模块 | 职责 | 关键接口 | 估计行数 |
|---|---|---|---|
| `index`（插件入口） | `inject: ["webServer"]`（如走 token 路线；走 provider 路线再加 `connection`、`connection:authentication`）；读取 `webServer.port`；启动/注销网关与隧道；`ctx.effect` 清理 | `ctx.webServer.port` / `getOrigin()`；`ctx.on("webserver/entry-url", fn, {global:true})`；`ctx.emit(ctx.webServer, "webserver/entry-url", base, entries)` | 80–120 |
| `config/settings` | 端口、绑定地址、PIN/自定义、隧道模式(named token)、cloudflared 路径；存 `$DSH_HOME/<plugin>/`（权限 0600） | 配置文件或 DSH 配置行 | 60–100 |
| `gateway-server` | `node:http.createServer` + `server.on("upgrade")`；端口冲突顺延；连接追踪 | `http.request` 上游；`socket.pipe` 原始透传 | 150–250 |
| `proxy-rewrite` | hop-by-hop 清理；Host/Origin/Referer/Sec-Fetch-Site 改写；路径清理（若兼容旧 `dsh-desktop-*` 参数）；响应流式回写 | `rewriteHeaders(headers, upstream, {keepUpgrade})` | 60–100 |
| `auth` | PIN 校验、cookie 签发/验证（HMAC-SHA256 或 sha256(PIN:sessionKey)）、会话 key、限速（IP + 全局）、登录页 HTML、退出/轮换 | `POST /__gw/login`、`GET /__gw/logout`、`GET /__gw/healthz` | 150–250 |
| `upstream-auth` | 缓存启动 token；对上游根路径注入 `?token=`；学习 `Set-Cookie` 中 `dsh-auth-*` 名称；401 强制重握手（含 303→200 过渡页，若需支持 http://IP 的 Safari） | `getLaunchToken()`、`maybeInjectToken(url, method, cookieHeader)`、`learnAuthCookieName(setCookie)` | 100–160 |
| `tunnel` | 找/下载 cloudflared（v1 可先手动）；spawn；读 URL；metrics `/ready` 探活；自动重启与 429 冷却；卸载清理 | `startQuickTunnel()` / `startNamedTunnel()` / `stop()` | 150–300（精简版） |

> 合计（精简可自用）：约 700–1100 行。不含设置页 UI（可先只做最小设置行或环境变量）。

### 7.3 网关路由设计（监听 0.0.0.0:3081 或 127.0.0.1:3081）

| 方法/路径 | 认证 | 行为 |
|---|---|---|
| `GET /__gw/login` | 匿名（但要过 Host 白名单与限速） | 返回极简登录页（纯内联 HTML/JS，`Cache-Control: no-store`，CSP `default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'`） |
| `POST /__gw/login` | 匿名 + 限速 | 读取表单 `pin`（大小上限 1KB）；常量时间比较；成功 `Set-Cookie: gw_session=<HMAC(token)>; HttpOnly; SameSite=Lax; Path=/; Max-Age=...; [Secure]`，`303` 到 `/`；失败返回登录页并统一限速计数 |
| `GET /__gw/logout` | 需要网关 cookie | 清除 cookie（可选轮换 PIN）；`303` 到登录页 |
| `GET /__gw/healthz` | 匿名 | `{ok:true}`，不含任何敏感信息 |
| 其余 HTTP（含 `/api/*`） | **必须**网关 cookie | 校验失败：HTML 导航返回登录页（200）或 401；XHR/fetch 返回 `401 application/json`。通过后按 7.4 转发 |
| WebSocket upgrade（任意路径，含 `/api/remote.mux`） | **必须**网关 cookie（握手前校验） | 失败直接写 `HTTP/1.1 401 Unauthorized` 后销毁 socket；通过后原始透传（见 7.5） |

**Host 白名单**：网关自己也要限制允许的外部 Host（如 `127.0.0.1`、局域网 IP、`*.trycloudflare.com`、你配置的命名隧道域名）。未经校验的 Host 直接 403（防止 DNS rebinding/伪造 Host 绕过策略）。

### 7.4 认证流程（时序）

```
首次：
手机 ── GET https://xxx.trycloudflare.com/ ─▶ 网关：无网关 cookie → 登录页
手机 ── POST /__gw/login (pin) ─▶ 网关：校验通过，Set-Cookie gw_session，303 /
手机 ── GET / (带 gw_session) ─▶ 网关：校验 OK；上游 cookie 里没有 dsh-auth-* 或已过期
   网关 ── GET http://127.0.0.1:P/?token=<启动token> (Host/Origin=loopback) ─▶ DSH
   DSH ── 303 Location: ./ ; Set-Cookie: dsh-auth-<hash>=<signed> ─▶ 网关
   网关 ── 303 (或 200 过渡页) + 原样 Set-Cookie ─▶ 手机（浏览器存下 dsh-auth-*）
之后：
手机 ── GET /assets/..., POST /api/xxx, WS /api/remote.mux（带 gw_session + dsh-auth-*）
   网关：校验 gw_session；改头为 loopback；原样转发（含 dsh-auth-* cookie）
   DSH：Host/Origin 检查通过（loopback 同源）→ token 插件校验 dsh-auth-* → 正常服务

重启后（端口变 P → P2）：
手机仍带旧 dsh-auth-<hash(P)>，新端口期待 <hash(P2)> → 上游 401
   网关识别“HTML 根导航 401” → 强制重新走上面的 token 握手 → 拿到新 cookie
```

- 关键点：**启动 token 只出现在网关→上游的 URL 上**，不要出现在手机浏览器地址栏/历史里；手机只认网关自己的 PIN/cookie。
- 如果选择「provider 路线」（更短）：插件注入 `connection:authentication`，启动时 `const peer = ctx.connection.createPeer({principal:{kind:"owner"}})`，`register({ authenticate(req){ ...校验自己的 cookie... return peer } })`；手机只带网关签发的 `gw_session` cookie，上游 DSH 直接认它，无需 launch token 与 `dsh-auth-*` 换票。**代价**：你把自己的认证器挂进 DSH 的 owner 认证链，cookie 校验/过期/吊销/peer 生命周期全要自己负责；任何校验 bug 都等于 owner 权限。建议仅在 POC 后评估，首选 dsh-pocket 的 token 路线。

### 7.5 WebSocket 透传要点

- 用 `http.request({host, port, method:req.method, path, headers: rewrote, agent:false})`；在 `proxyReq.on("upgrade", (res, proxySocket, proxyHead) => ...)` 里向客户端写出 `101` + 上游响应头，再双向 `pipe`（`end:false`）。
- 上游握手响应前客户端可能已发首帧（在 `head` 中）：先 `proxyReq.write(head)`，再 `proxyReq.end()`。
- 不要自己解析/重发 WebSocket 帧（mux 默认 permessage-deflate + 2 秒 Ping；透明字节流让这些端到端生效）。
- 双方 `error` 都要监听；任一端 `close`/`end` 都强制销毁另一端（对上游可用 `resetAndDestroy`）；跟踪所有 socket，关闭服务时逐个销毁（Node `server.close` 不含已升级 socket）。

### 7.6 cloudflared 接入（精简版）

第一版可以**不内置下载与管理**，只做：

- 配置项 `tunnel.mode = "off" | "external" | "quick" | "named"`。
- `external`：用户自己运行 `cloudflared --no-autoupdate tunnel --url http://127.0.0.1:3081`（或 named tunnel），把 URL 填回插件设置；网关只负责本机代理 + PIN。**这能把自研行数砍掉约 150–300 行，也避开下载源/网络问题**；缺点是要用户手动复制 URL。
- `quick`（进阶）：用 `child_process.spawn(bin, ["--no-autoupdate","tunnel","--url","http://127.0.0.1:3081","--protocol","http2","--metrics","127.0.0.1:<freePort>"], {env: cleanEnv, stdio:["ignore","pipe","pipe"]})`；从 stderr 匹配 `https://(?!api.)[a-z0-9-]+.trycloudflare.com`；`/ready` 探活 + 退避重启（参照 dsh-pocket `tunnel.mjs`）；`ctx.effect` 里 kill。`cleanEnv` 删除 `HTTP_PROXY/HTTPS_PROXY/ALL_PROXY/NO_PROXY` 等代理变量。
- `named`：`cloudflared --no-autoupdate tunnel --protocol http2 --metrics 127.0.0.1:<port> run`，`TUNNEL_TOKEN` 仅放 env；固定域名长期更稳；不要在日志/状态里回显 token。
- **不要**让 cloudflared 指向 55095（会 403）；必须指向网关自己的端口。

### 7.7 推荐落地节奏（自研）

1. **第 1 天**：最小 HTTP 代理 + 改头 + launch token 注入 + PIN 登录；用浏览器 + curl 验证根页面和 `/api` 可用。
2. **第 2 天**：WebSocket 原始透传（`/api/remote.mux`）；验证手机能实时刷新；补 WS 半关闭/错误清理。
3. **第 3 天**：外部 `cloudflared` 手动隧道；手机蜂窝网络实测；加 HTTPS 下 `Secure` cookie 与 Host 白名单。
4. **之后**：Safari 过渡页/握手重试、cookie 名学习、限速、PIN 存储/轮换、日志脱敏、`ctx.effect` 清理、桌面端检测；最后才做 quick tunnel 自动下载/自愈。
5. **最后**：对照 dsh-pocket 的 14 条坑逐项写测试；或者直接切换到 dsh-pocket。

## 8. 证据索引（便于 lead 抽查）

### 8.1 DSH asar（0.4.0-rc.2）

- `$ASAR/lib/main.js`：`17863-17898`（DesktopParentAuthentication 生成 43 字符 secret、readyCookie）、`18162-18169`（isOwnedHostUrl 限 127.0.0.1 根路径）、`27073`（窗口加载 `dsh-app://app/`）、`27156-27166`（存 ready cookie/url）、`27432-27441`（`protocol.handle` 转发）、`22298-22329`（forwardWebRequest：Origin 必须 `dsh-app://app`，去 host/origin/cookie/sec-fetch-site，加 cookie）、`27475-27497`（WS 请求头改写）、`27452-27459`（boot 返回 `streamBaseUrl`）。
- `$PKG/dsh-desktop-host/lib/index.js`：`695-740`（接收并校验 43 字符 secret）、`742-810`（main；`--no-open --host 127.0.0.1 --port 0` 在 `794-800`）、`948-961`（挂 DesktopAuthentication、自认证、上报 ready URL/注入）。
- `$PKG/dsh-host-webserver/src/index.ts`：`42-49`（entry-url 事件定义）、`475-478`（port getter）、`500-507`（getOrigin）、`515-536`（register/registerUpgrade）、`742-748`（listen）。
- `$PKG/dsh-host-webserver/README.zh.md`：路由匹配、auth 策略、SSE 不压缩、upgrade 规则。
- `$PKG/dsh-client-connection/src/api-request-trust.ts:113-150`（isTrustedApiRequest）、`152-163`（Origin 同 authority 判定）；`src/index.ts:97`（trustedHosts 配置）、`124-134`（/api 路由 required）；`src/authentication.ts`（provider 注册与顺序校验）；`src/loopback-hostname.ts`。
- `$PKG/dsh-host-authentication-desktop/src/index.ts`（只认 `dsh-desktop-session`、timingSafeEqual、owner peer）；README.zh.md（凭据不进入浏览器/不写 profile）。
- `$PKG/dsh-host-authentication-token/src/index.ts:96-106`（根路径 token 中间件）、`108`（/connect）、`200-201`（entry-url 贡献）；`src/browser-auth.ts:152-157,189-190,254-255,425,447-458`（authority、cookieName、属性、303）。
- `$PKG/dsh-web-app/cordis.patch.yml:205-214`（webserver 行）、`222-230`（web-runtime）、`268-279`（connection + authentication-token）、`403-404`（remote-connection）。`src/index.ts:207-208`（getAdvertisedUrl）、`221-242`（entry-url、print/open）。
- `$PKG/dsh-client-remote-connection/src/index.ts:72`（inject 列表）、`129`（webserver/request）、`169-193`（匿名根路由）、`194-219`（登录页/readRoot）、`208`（CSP）、`221-231`（tokenLoginUrl）、`321-336`（deployment：loopback → unreachable-host）。`README.zh.md`（二维码/配对/链接）。
- `$PKG/dsh-api-gateway/src/stream-protocol.ts:8`（`/api/remote.mux`）；`README.zh.md`（Ping 2s、permessage-deflate、流复用）。
- `$PKG/dsh-client-connection/src/api-path.ts`（`API_PATH = "/api"`）；`$PKG/dsh-host-frontend-static/src/index.ts`（回退席、index required、assets anonymous、`<base href="./">`）。
- `$ASAR/dsh/desktop-runtime.json`（release 字段）；`$ASAR/package.json`（desktop 版本）。

### 8.2 npm 包（临时解包，可复查）

- dsh-pocket 2.16.4：`tmp-gw/pocket/package/`：`package.json`、`cordis.patch.yml`、`lib/index.js`（560 行）、`lib/service.mjs`（869）、`lib/proxy.mjs`（1560）、`lib/tunnel.mjs`（747）、`lib/web-rpc.js`（444）、`lib/settings.mjs`（287）、`README.md` 的「安全/DSH Desktop/架构」章节。
- dsh-mobile 0.9.24：`tmp-gw/mobile/package/`：`cordis.patch.yml`（默认 127.0.0.1:3443 / initiallyEnabled false）、`lib/index.mjs`（36193 行；`33114-33120` inject、`33194-33240` upstreamAuthenticatedUrl、`33459-33469` upstream origin、`34057-34068` apply）、`docs/CLOUDFLARE_TUNNEL.md:19-21`（quick tunnel 限制）、`packages/mobile-skill/references/pairing.md`、`README.md`（远程访问/工作原理/安全）。
- tarball 本身：`tmp-gw/dsh-pocket-2.16.4.tgz`、`tmp-gw/dsh-mobile-0.9.24.tgz`。

### 8.3 本次命令输出摘录

- `npm view dsh-pocket name version license repository.url dist.tarball description --json` → 2.16.4 / GPL-2.0 / shaobeichen/dsh-pocket。
- `npm view dsh-mobile ... --json` → 0.9.24 / Apache-2.0 / saya-ch/dsh-mobile。
- `Get-NetTCPConnection -LocalPort 55095 -State Listen` → `127.0.0.1 55095 45856`；`Win32_Process` → `DeepSeek Harness.exe --expose-internals ...\dsh-desktop-host\lib\index.js ...`。
- `where cloudflared` → 不在 PATH；`C:/Users/MLTZ/.dsh/dsh-pocket` 不存在。
- HEAD `https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe` → 302 到 `.../releases/download/2026.12.2/cloudflared-windows-amd64.exe` → 302 到 `release-assets.githubusercontent.com/...` → HEAD 200（`content-length: 56006800`）；`ghproxy.net` 镜像 HEAD 200 同大小；`api.github.com/.../releases/latest` 本次 403（rate limit）。
- 本机 HTTP/WS 探测结果详见 2.4 节表格（只读、无凭据、无副作用）。

## 9. 未验证 / 局限（请 lead 注意）

1. **没有安装或启用 dsh-pocket 2.16.4 / dsh-mobile 0.9.24**（硬性只读要求）。它们的「与 DSH 0.4.0-rc.2 兼容」是根据源码路径与 README 推断的，**必须由实际安装者做一次冒烟测试**（打开设置页 → 开代理 → 手机扫码 → 发一条消息 → 刷新/重启 Host 后重连）。
2. 没有真正发起「合法 token 换 cookie」流程（只在无凭据状态下验证了 401/403/200 行为），以免触碰登录态；因此 token→cookie→WS 全链路依赖 dsh-pocket 的成熟实现与源码吻合度，是「高置信推断」而非端到端实测。
3. 没有运行 cloudflared、没有用手机浏览器实测、没有在局域网/蜂窝网络之间切换测试；cloudflared 相关只验证了下载地址可达。
4. 没有修改 profile/cordis 配置，所以「官方 remote-connection + trustedHosts + publicUrl」的备选路线未验证，仅指出其失配点。
5. 没有评估第三方已安装插件 `dsh-jiuling-remote-desktop`（profile 里有 1.0.56）是否已提供类似远程能力——本任务未涉及；但它与本次自研/选型可能有关，建议 lead 留意。
6. 行数统计基于解包后的 npm 包与 asar 源；打包/压缩风格会让行数略有差异，但量级可靠。

---

**给决策者的三句话：**

1. 手机访问 DSH Desktop 的正确形态就是「独立反向代理 + PIN 配对 + 改写为回环来源 + 启动 token 换 cookie + 透明 WS + 隧道」，这不是猜测，而是 DSH 自身源码与两个成熟插件共同验证的架构。
2. 300–800 行足够做出能演示的原型，但不足以覆盖桌面随机端口、Safari、cookie 重学习、WS 边界、隧道自愈等稳定性面；成熟实现的核心量级是 dsh-pocket 的 3700 行（Host 端）而不是几百行。
3. 要现在能用 → 先用 dsh-pocket（GPL-2.0，实测 0.4.0-rc.2 后）；要把网关作为自有产品 → 明确许可证路线（Apache-2.0 的 dsh-mobile 只有参考价值、体量过大；GPL 的 dsh-pocket 可参考/复用但注意传染性），按第 7 节蓝图分阶段自研并列出 3.6 节清单做回归测试。
