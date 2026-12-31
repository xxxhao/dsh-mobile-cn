# 第三方组件与许可说明（THIRD_PARTY_NOTICES）

> 本文件说明「DSH手机版」仓库及其脚本涉及的第三方项目。它是说明性清单，不是许可证全文；
> 许可证全文以各项目官方发布为准。本仓库**不包含**上游 dsh-mobile 源码，也**不重新分发**
> 上游的二进制（APK、iroh/cloudflared 等运行时组件）。

## 1. dsh-mobile（DSH Mobile）

- 版权：Copyright 2026 Guangqi Zhang
- 项目：https://github.com/saya-ch/dsh-mobile
- npm：https://www.npmjs.com/package/dsh-mobile（本外壳安装 0.9.24；最低 0.9.23）
- 许可证：**Apache License 2.0**
- 分发方式：不随本仓库分发；安装时由 DSH 自带命令行从 npm 安装到用户的 DSH profile，
  安卓 APK 由用户/安装脚本从上游 GitHub Release 下载。
- 保留：本仓库 `LICENSE` 为上游 Apache-2.0 原文完整副本；`NOTICE` 保留上游版权与归属。
- 上游自身的第三方组件说明（`THIRD_PARTY_NOTICES.md`、`FUNNEL_THIRD_PARTY_LICENSES.txt`、
  Android APK 内置 `assets/THIRD_PARTY_NOTICES.txt`）随上游 npm 包/APK 发布，以之为准。
  据上游通知（dsh-mobile 0.9.24 包内）：
  - 直接 npm 依赖（MIT）：@noble/hashes 2.4.0、bonjour-service 1.4.4、eventsource-parser 4.1.3、
    qrcode ^1.5.4、selfsigned ^5.5.0、ws 8.23.1、Zod 4.6.7；可选 peer：@deepseek-ai/schemastery。
  - 浏览器 Web Push：web-push 4.0.0（MPL-2.0），作为未修改的外部依赖使用。
  - Windows/Linux/macOS Funnel 辅助组件：基于 Tailscale tsnet v1.102.3（BSD-3-Clause），
    以可选 npm 包形式按平台安装。
  - Android App 运行时：Kotlin 标准库、AndroidX、Guava、ZXing（Apache-2.0），Sentry Android（MIT）等，
    详见上游 APK 内的 THIRD_PARTY_NOTICES。
  - 崩溃上报：Sentry（插件直接用 fetch 上报，无 SDK 依赖），上报内容以上游安全说明为准。

## 2. DeepSeek Harness（DSH）

- 仅作为运行期依赖（DSH Desktop 0.4.0-rc.2），**不在本仓库分发**，本仓库不含其源码或二进制。
- 其版权与许可证归 DeepSeek Harness 的权利人所有，请以其官方发布为准。

## 3. iroh（dsh-mobile-iroh sidecar）

- 由上游 dsh-mobile 插件在用户确认后按需下载，**本仓库不重新分发**。
- 据上游说明（dsh-mobile 0.9.24 的 docs/IROH.md）：电脑端固定 sidecar `dsh-mobile-iroh 0.1.0-alpha.3`
  （Windows x64 约 14.4 MiB），下载后校验 SHA-256。
- 上游 dsh-mobile 的 THIRD_PARTY_NOTICES 说明：Rust 传输层改编自 dsh-mobile-iroh（MIT，
  Copyright 2026 Guangqi Zhang），并保留 zexadev 的 MIT dsh-tether 归属；完整许可文本见上游
  `native/iroh-host/` 与上游发布包。具体版本与许可以上游说明为准。
- 默认中继使用 iroh/n0 公共服务（尽力而为、无 SLA）；中继只转发端到端加密流量，但能看到 IP、
  节点 ID 与流量大小。可选“DSH Mobile 中继（香港）”为维护者自建公益服务，默认不启用。

## 4. cloudflared（Cloudflare Tunnel）

- 由上游 dsh-mobile 插件在用户确认后按需下载，**本仓库不重新分发**。
- 许可证：Apache License 2.0（按上游 THIRD_PARTY_NOTICES 说明）；固定版本记录在上游
  `src/cloudflared-component.ts`，由插件校验大小与 SHA-256；启动时关闭自动更新。
- 快速隧道（quick tunnel）无需账号；使用 Cloudflare 服务仍受 Cloudflare 网站条款约束。
- 版本、许可以上游说明为准。

## 5. cpolar

- 可选组件；由上游插件在用户确认后按需下载，**不包含在本仓库**；使用 cpolar 受其服务条款
  （https://www.cpolar.com/tos）约束。免费版约 1 Mbps、地址会变；官方条款要求实名（以官网为准）。

## 6. FRP（frpc）与 Caddy

- 可选组件，均不由本仓库分发：
  - frpc 0.70.1：Apache-2.0（按上游通知）。
  - 托管 Caddy 组件：Caddy v2.11.7（Apache-2.0）+ caddy-dns/tencentcloud v0.4.3（MIT），
    为上游审核发布的固定组件。
- 以用户在上游面板实际安装的版本及其发布说明为准。

## 7. 安卓 APK

- 本仓库**不分发 APK 文件**；安装脚本/文档指向上游官方 GitHub Release：
  - 兼容版：https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17.apk
  - 完整版（含 iroh）：https://github.com/saya-ch/dsh-mobile/releases/download/android-v0.8.17/dsh-mobile-android-v0.8.17-iroh.apk
- APK 的第三方组件与许可随 APK 内的 `assets/THIRD_PARTY_NOTICES.txt` 发布，见上游说明。
- 上游正式 APK 使用固定签名，可与同一签名的旧正式版原位升级并保留配对。

## 8. 本仓库自研脚本与文档

- 安装器、守护、状态面板、诊断、预设与中文文档为本项目原创（Apache-2.0），
- 未复制上游源码；如未来需要修改上游代码，将保留其 Apache-2.0 归属与 NOTICE。
