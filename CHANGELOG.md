# Changelog

All notable changes to **Mac解锁助手（MacOverseas）** are documented in this file.

## [1.3.3] - 2026-12-21

### 更新内容
- **全链路 4 道防呆刹车，彻底防止 macOS 27.3+ 国行千问桥接用户误点「Apple 智能」一路进恢复模式关 SIP**：
  - **首页 1 号位动态状态清晰分流**：27.3+ 国行尚未选路时，「Apple 智能」瓷砖状态显示 **`海外差 N 步`**（`ja`: `海外 残N件` / `en`: `Global · N left`），与 3 号位蓝色 **`免 SIP 可用`** 一眼拉出反差；一旦免关 SIP 千问桥接健康运行，1 号位自动切换为灰色 **`✓ 桥接无需`**（与 3 号位 `✓ 外区无需` 镜像对仗）并移出「交给 AI 全搞定」海外待办，点击仅提示当前走桥接无需解锁并保留「打开 Siri」与「仍要切海外版」退路。
  - **对比卡防误关 + 3 格弹窗明示代价**：修复「两条路线怎么选？」对比卡一打开即写入已读的漏口，改为仅在用户真正点选左/右路线按钮后记录；27.3+ 国行未选路用户点进 1/2 号位 3 格弹窗时，副标题明确提示「仅用免 SIP 桥接换 Siri 模型无需点此项，选左侧即可」，右侧按钮直白标示 **`进恢复模式解锁`**（不再显示易误导的「软件内直接搞定」）。
  - **恢复模式 3 步弹窗关机前急刹车 + AI 交接提示词兜底**：在 `csrutil enable --without kext` 恢复模式 3 步引导页为 27.3+ 国行用户增加全宽直通按钮 **`只想给 Siri 换模型？无需关 SIP，点此改用免 SIP 桥接`** 一键拉回桥接页；同步在全量/精简「交给 AI 全搞定」提示词叮嘱本机 AI 助手先确认路线，切勿盲目带用户进恢复模式。
- **解锁完成后新增一键打开对应软件功能（Closes #28）**：
  - 所有已变绿（`已可用`）的场景弹窗主按钮由纯关闭的「好的」升级为直达对应应用/设置的原生启动入口——**`打开 Apple News`**（直接调用 `/System/Applications/News.app` 绕过聚焦搜索不到 Apple News 的限制）、**`打开苹果地图`**、**`打开天气`**、**`打开 Apple TV`**、**`打开 Siri`**、**`打开 ChatGPT`**（已装桌面版且非桥接模式时）及 **`打开 iCloud 设置`**，并在 Apple News 提示句中补充聚焦搜不到可直接一键启动的说明。
- **正式发布 `v1.3.3`（build 11）**：升级 `Info.plist` 与 `Sources/NetworkProber.swift` 至 `1.3.3`（build `11`），运行 `swift Tools/make-download-btn.swift` 同步刷新中/日/英三语 `v1.3.3` 液态玻璃下载主按钮（`assets/btn-download{,-ja,-en}.png`）与三语 `README` 下载直链和 SHA-256 校验命令。

### 修改内容
- `Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/CompanionCore.swift`、`Sources/main.swift`：新增 `LaunchTileStatus.overseasRemaining` / `.bridgeCovered`、`ScenarioLaunchTarget` 与 `availableLaunchTarget`、对比卡仅选路写已读、3 格弹窗 `进恢复模式解锁` 与恢复模式弹窗 `免 SIP 桥接` 急刹车、AI 交接提示词 27.3+ 路线前置确认，以及已可用弹窗一键打开系统应用/设置。
- `Tests/LaunchpadTests.swift`（`HIGH-RISK`）：补齐 27.3+ 国行全链路防误入 SIP（未选路态、误关对比卡防绕过、3 格弹窗、恢复模式急刹车跳桥接、桥接运行后 `桥接无需`、AI 交接提示词）及 Issue #28 全 7 场景一键启动与中/日/英三语零截断像素单测。
- `Info.plist`、`Sources/NetworkProber.swift`、`assets/btn-download{,-ja,-en}.png`、`README.md`、`README.ja.md`、`README.en.md`、`CHANGELOG.md`：升版至 `1.3.3`（build `11`）、重渲三语下载按钮图并同步发版文档。

### 原因与踩坑
- 复盘 27.3+ 国行新手路径发现 3 处误入 SIP 的真实漏口（对比卡误关即永久放行、1 号位 3 格弹窗按钮名为「软件内直接搞定」、恢复模式引导页无折返桥接入口，且装完桥接后 1 号位仍亮橙色诱惑点进）；同时社区 Issue #28 反馈解锁 Apple News 后 Spotlight 经常搜不到软件，直接在「已可用」弹窗升级主按钮为直启 `/System/Applications/News.app` 等原生应用，零 UI 膨胀一步到位。

### 验证方式
- 运行 `swift Tools/make-download-btn.swift`、`node --check docs/engine.js docs/app.js docs/rules.generated.js`、`bash build.sh /tmp/MacOverseas-v1.3.3-verify.app`、`bash Tools/package.sh /tmp/MacOverseas-v1.3.3-release` 与 `python3 Tools/loop/audit_repo.py --ci` 全量通过。

---

## [1.3.2] - 2026-12-21

### 更新内容
- **正式发布 `v1.3.2`（build 10）正式版并撤除千问桥接公开测试公告**：升级 `Info.plist` 与 `Sources/NetworkProber.swift` 至 `1.3.2`（build `10`），运行 `swift Tools/make-download-btn.swift` 重渲中/日/英三语 `v1.3.2` 液态玻璃下载主按钮（`assets/btn-download{,-ja,-en}.png`），同步三语 `README` 版本徽章、Universal 2 DMG 下载直链与 SHA-256 校验命令，并撤除三语 `README` 顶部千问桥接「公开测试版」横幅（完成全量 P0/P1 安全与稳定性加固后正式转正）。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`assets/btn-download{,-ja,-en}.png`、`README.md`、`README.ja.md`、`README.en.md`、`CHANGELOG.md`：升版至 `1.3.2`（build `10`）、撤除公开测试公告、重渲三语下载按钮图并同步发版文档。

### 原因与踩坑
- 遵循 `L-003` 发版一致性防线，在升版同轮重渲三语 `@3x` 下载按钮并核验 `Info.plist`、`NetworkProber.swift`、三语 `README` 与 3 份 Release 附件（`.dmg` / `.zip` / `SHA256.txt`）完全一致。

### 验证方式
- 运行 `swift Tools/make-download-btn.swift`、`node --check docs/engine.js docs/app.js docs/rules.generated.js`、`bash build.sh /tmp/MacOverseas-v1.3.2-verify.app`、`bash Tools/package.sh /tmp/MacOverseas-v1.3.2-release` 与 `python3 Tools/loop/audit_repo.py --ci` 全量通过。

---

### 更新内容
- **新增 macOS 27.3+ 国行萌新「两条 AI 路线怎么选」按需对比引导（零首次启动强弹、三语防截断）**：
  - **严格零打扰触发条件**：新增 `LaunchpadState.shouldOfferAIRouteGuide`，仅对 **Apple Silicon + macOS 27.3+ 国行千问轨且尚未安装千问桥接或 `RegionSpoof`** 的新机启用（海外机、macOS 15–26、Intel 与已配置用户完全不可见）。
  - **首页轻量入口 + 首点 AI 瓷砖一次对比**：保持首页零启动弹窗直达；在状态胶囊右侧紧贴展示轻量 **「路线怎么选？」/「ルート比較」/「Compare Routes」** 入口（同步收进「更多 `…`」菜单），且萌新首次点击 **Apple 智能 / ChatGPT 扩展 / Siri 使用任何模型** 任一瓷砖时弹出一次 **544×326 液态玻璃二选一对比卡**（清晰对比「推荐 · 免关 SIP 千问换任意模型」与「进阶 · 恢复模式全套海外解锁」的收益、代价及可随时经「安全回退 `⌘0`」互换），点选后直达对应配置流程，后续点击不再重复打扰。

### 修改内容
- `Sources/LaunchpadLogic.swift`：新增 `LaunchpadState.shouldOfferAIRouteGuide`。
- `Sources/GlassUI.swift`：`GlassBadgePill.update` 返回计算后的目标宽度以便右侧胶囊零抖动精准对齐。
- `Sources/main.swift`：新增首页按需 `routeGuideButton`、更多菜单入口、`showAIRouteGuideModal(originScenario:)` 三语二选一对比卡与 `seenAIRouteGuideV13` 单次触发持久化。
- `Tests/LaunchpadTests.swift`（`HIGH-RISK`）：新增首页胶囊显隐/防重叠、首次点击 AI 瓷砖弹对比卡、二次点击直达、选路跳转及中/日/英三语像素宽度零截断回归单测。
- `CHANGELOG.md`：记录本轮萌新路线引导功能与验证方式。

### 原因与踩坑
- 在 macOS 27.3+ 国行 Mac 上，首页同时展示「Apple 智能（海外轨差 4 步）」「ChatGPT 扩展」与「Siri 使用任何模型（免 SIP 可用）」，新手容易误以为要全部点绿而把两条互斥路线混装；采用「零首次强弹 + 首次点击 AI 瓷砖弹二选一对比卡」既守住 `v1.2.1` 零骚扰弹窗品味，又能让新手一步选对路线并明确随时可逆。

### 验证方式
- 运行 `bash build.sh /tmp/MacOverseas-routeguide-verify.app`（26 项核心/JS + 10 项 QwenBridge + 全量 Launchpad 三语零截断 UI 单测 + Universal 2 验签）与 `python3 Tools/loop/audit_repo.py --ci` 全量通过。

---

### 更新内容
- **全量发布前高危隐患修复与千问桥接生产级加固（4 项 P0 阻断 + 全用户核心 P1 + 千问桥接全量 P1 加固）**：
  - **P0-1 `/private/etc/hosts` 零擦空与原子锁写**：`QwenBridgeHostsBlock` 改用无损字节读取（UTF-8 失败自动降级 ISO-Latin-1，绝不再以 `?? ""` 清空非 UTF-8 hosts），兼容 CRLF 行尾并仅移除成对 `BEGIN...END` 块防孤立标记删光尾部；`QwenBridgeMain` 重写 `writeAtomic` 为 POSIX `open(..., O_EXCL|O_NOFOLLOW)` + `fsync` + 目录 `fsync` 并加 `flock` 锁；同步修复旧 CDN 还原脚本 `grep -v || true` 吞错截空 `/etc/hosts` 的风险。
  - **P0-2 杜绝 3 条跨厂商/跨中转 API Key 泄漏链**：`QwenBridgeConfig.resolvedImageTarget()` 与 `mergedPreservingSecrets()` 协议层严禁跨厂商/跨 Host 复用或继承旧 Key；`QwenBridgeClientKeyStore` 改用 POSIX `0600` 原子写入且 `.custom` 严格按 `custom|<normalizedURL>` 隔离；千问弹窗切换服务商/自定义中转 URL 时不再把旧密钥发往新地址，跨厂商绘图强制使用对应厂商独立 Key 并保留 `imageBaseURL`。
  - **P0-3 防浏览器 `no-cors` CSRF 后台盗刷额度**：`QwenBridgeOrchestrator` 对 `/v1/sessions/...`、`/gateway/oauth2/token` 与 `/gateway/oauth2/revoke` 拒绝携带 `Origin`、非 `none` `Sec-Fetch-Site` 或非 JSON `Content-Type` 的跨站 POST（返回 `HTTP 403`）。
  - **P0-4 流式与透传超时并发安全**：`StreamingSSEDelegate` 与 `handleStreaming` 全路径收口 `closed`/`didEmit`/`sseStream` 锁状态杜绝超时竞态与双 HTTP 头；`QwenDirectPassthrough.exchangeRawTLS` 仅在干净收完时返回正文（超时丢弃半包返 502）并设 16 MiB 上限。
  - **千问桥接生产级 P1 加固**：本地免手机 OAuth 禁用功能时严禁透传阿里服务器（改为本地 SSE 提示）；生图外部 URL 下载新增严格 `https://` + 私网/回环/DNS/重定向 SSRF 拦截与 12 MiB 流式限流；LaunchDaemon 分离 I/O 与工作并发限流队列、增设 15s 读超时与客户端断连取消上游请求、SSE 收到首行释放 `rawBuffer`、`QwenImageStore` 增加 TTL 淘汰与日志 5 MiB 截断及卸载清理；CA 有效期升至 1825 天（长于 820 天叶证书）、PKSC#12 密码改经 `env:` 传递、`bootout` 等待旧进程退出、过期/损坏自愈与全量 CA 清扫；修复 RFC 1035 DNS 混合标签+`0xC0` 压缩指针解析 Bug 及 Fake-IP 缓存更新；兼容 `deepseek-reasoner`、OpenAI `max_completion_tokens`、推理模型连通测试、Gemini 联网优先策略、`<thinking>`/`<thought>` 实时过滤、Anthropic/Gemini 空消息过滤与多轮历史去重，并本地化测连/拉模型三语提示。
  - **核心体检、隐私脱敏、原生 UI 与网页诊断器 P1 修复**：修复 `FOUNDATION_MODELS == 2` 在 macOS 26.x 误启 27.3 千问桥接及 macOS 15/26 ChatGPT 扩展串台 27.3 文案；修复海外家宽直连降级 `ipinfo.io` 及规则直连本机家宽时的脱敏漏口，并将 `AIHandoff` 长链接路径脱敏为 `~/Library/Caches/...`（POSIX `0600` 原子写入）避免泄露本机用户名；修复 Maps 探测把 HTTP 407/429/451/5xx 误判为绿灯；为 `AppDelegate` 补齐 `NSWindowDelegate` 防止提权忙碌期 `⌘W` 造成无窗口僵尸进程，并给全量菜单快捷键加 `busyOperation` 守卫；清理千问弹窗 3 处强引用循环与切服务商异步竞态；修复 `LaunchActionButton` 多图层 `.fill` SF Symbol 塌陷为实心白点与 `GlassSurfaceView`/`GlassBadgePill` 缺 `wantsUpdateLayer = true` 描边/居中问题；升级 `docs/engine.js` 报告诊断器覆盖 v1.3.x 阻塞项与三语报告；清理中/日 README 残留 `*(即将发版)*`/`*(近日公開)*` 并在三语隐私披露补充 `cp4.cloudflare.com`。

### 修改内容
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeMain.swift`、`Helper/QwenBridgeServer.swift`、`Helper/QwenBridgeLLM.swift`（`HIGH-RISK`）：千问桥接 P0+P1 全套安全、并发、DNS、SSRF、证书生命周期与大模型兼容加固。
- `Sources/BuiltInEngines.swift`、`Sources/CompanionCore.swift`、`Sources/AIHandoff.swift`、`Sources/LaunchpadLogic.swift`（`HIGH-RISK`）：旧 CDN hosts 还原保护、API Key 按 URL 严格隔离、Aqua 信任清理回退、macOS 15/26 轨道隔离、家宽与 `~` 路径脱敏、Maps 5xx 校验与 `readQwenBridgeStatus` 证书有效性校验。
- `Sources/main.swift`、`Sources/LaunchpadViews.swift`、`Sources/GlassUI.swift`：`NSWindowDelegate` 防忙碌期关窗僵尸态、菜单忙碌锁、千问弹窗弱引用/请求序号/跨厂商 Key 校验、SF Symbol 单色镂空渲染修复与 `wantsUpdateLayer` 补齐。
- `docs/engine.js`、`README.md`、`README.ja.md`、`README.en.md`：网页诊断器对齐 v1.3.x 与三语文档修正。
- `Tests/QwenBridgeTests.swift`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`（`HIGH-RISK`）：新增第 10 组 QwenBridge 安全/兼容回归、第 26 组 CompanionCore/JS 回归及 Launchpad 密钥隔离/路径脱敏/生命周期断言。
- `CHANGELOG.md`：记录本轮高危安全修复与验证结果。

### 原因与踩坑
- 发版前全仓库三路代码审计定位出 4 个真实 P0 阻断与多项 P1 缺陷（含非 UTF-8 `/etc/hosts` 擦空、跨厂商/中转 API Key 外泄、`no-cors` CSRF、流式超时竞态、macOS 26.x 误启千问桥接、海外家宽与本机用户名脱敏漏口、提权忙碌期关窗变僵尸进程及 `.fill` SF Symbol 塌成实心白点）；本轮一次性彻底修复并全部固化为零 `sudo` 回归测试。

### 验证方式
- 运行 `node --check docs/engine.js docs/app.js docs/rules.generated.js`、`bash build.sh /tmp/MacOverseas-hardening-verify.app`（26 项核心与 Swift↔JS 单测 + 10 项 QwenBridge 环回 TLS/安全加固单测 + Launchpad 三语 UI 单测 + Universal 2 编译与 Ad-hoc 验签，零编译警告）与 `python3 Tools/loop/audit_repo.py --ci` 全量通过。

---

### 更新内容
- **S0 无人值守可靠性加固（修复 Cloudflare 403/1010 Webhook 拦截 + 外部存活监控 + 并发锁与两阶段幂等 + Loop 自动隐身）**：
  - **并发覆写与吞消息防线**：`Tools/loop/fetch_github_delta.py` 与 `Tools/loop/fetch_x_delta.py` 新增 `fcntl.flock` 排他锁、`snapshot_id` 强校验（`ack --id <id>` 不匹配时拒绝提交，防止并发 `check` 覆盖快照导致永久漏回）以及 `heartbeat/loop1.json` / `heartbeat/loop2.json` 心跳落盘。
  - **X `@yushubot` 两阶段幂等发件箱与新号降频**：`Tools/loop/x_reply_guard.py` 新增 `begin-send`（点击 Reply 前原子落盘 `status: "sending"`）与 `pending-sends`（掉线重启先核实再发，杜绝重复回复）、全操作加 `flock`、新号首月默认上限收敛为 `6 条/日` 与 `45～90 秒` 随机抖动冷却。
  - **Loop 3 确定性心跳与空闲速退**：`Tools/loop/audit_repo.py` 新增 `heartbeat/loop3.json` 写入、悬挂 `sending` 意图巡检与 `loop3_needs_deep_audit` 判定（24h 无新提交、无开放 PR、非周日且静态审计全绿时跳过冗余本地编译）。
  - **本机门控与 0-Token 外部 Watchdog（私有 `~/.yushu/macoverseas-loop/bin/`）**：修复 `loop2_x_gate.py` / `mp_to_loop1_bridge.py` 因缺 `User-Agent` 触发 Cloudflare `403 (1010)` 的线上故障，补充单实例锁、连续 3 次未 `ack` 死信熔断、`pending-triggers` 失败回退与每小时外部 Watchdog（监控心跳超期、`launchctl` 非零退出、死信与每日 `@yushubot` 0-Token 探活）；三条 Loop 跑完自动 `settle` 收起线程。

### 修改内容
- `Tools/loop/fetch_github_delta.py`、`Tools/loop/fetch_x_delta.py`、`Tools/loop/x_reply_guard.py`、`Tools/loop/audit_repo.py`、`AGENTS.md`、`Tools/loop/README.md`、`CHANGELOG.md`：落地并发锁、`snapshot_id` 校验、两阶段幂等发件箱、新号限频、心跳写入与空闲速退逻辑。

### 原因与踩坑
- 实查线上日志发现 `loop2_x_gate.py` 用 Python `urllib` 默认 `User-Agent` 请求 Webhook 中继服务被 Cloudflare 1010 拦截返回 `HTTP 403`，且因缺外部存活监控未能及时告警；同时交叉评审定位出 `ack` 无 `snapshot_id` 校验与 X 发送缺两阶段幂等在并发/掉线场景下可能丢消息或重复回复，本轮一并根治。

### 验证方式
- 运行隔离沙盒单测（验证 `snapshot_id` 不匹配拦截、`begin-send` → `pending-sends` → `record` 两阶段幂等、每日 6 条上限与路径防泄漏）、实测 `loop2_x_gate.py` 触发 Loop 2 Webhook 返回 `202 OK`（Cloudflare 1010 彻底消除）、`watchdog.py --dry-run`、本地 `audit_repo.py --ci --local-ops` 及云端 `macos-26` CI 全量绿灯。

---

### 更新内容
- **修复国行区码解锁遇到恢复模式双闸门未放行（`bputil: 3rd Party Kexts Status: Disabled` / SIP）时静默跳回 3 步弹窗、无报错原因与日志入口的循环卡点（Refs #10）**：
  - `RegionSpoofParser.classify` 精准区分两道独立恢复模式闸门：仅执行 `csrutil enable --without kext` 但未在「启动安全性实用工具」勾选「降低安全性 → 允许第三方内核扩展」（`3rd Party Kexts: Disabled` / `auxiliary extensions not allowed`），以及 SIP 仍强制校验 kext 签名（修改安全策略会重置 SIP），并提供三语紧凑诊断提示。
  - `AppDelegate.presentRegionSpoofOutcome` 不再丢弃 `.needsRecoveryMode` 的 `summary` 与 `log` 静默跳回 3 步引导页，改为先通过统一 `showNotice` 弹窗明确告知被拦住的具体原因，并提供「查看恢复模式 3 步」与「查看日志」入口；同步将 3 步引导页底部按钮由易引起误解的「已放行 SIP？直接尝试一键安装」等长替换为「已完成上述 2 步？直接一键安装」（中/日/英三语零增高、零截断）。

### 修改内容
- `Sources/BuiltInEngines.swift`（`HIGH-RISK`）：`RegionSpoofParser.classify` 区分 `bputil` 启动策略未放行第三方 kext 与 SIP 仍强制签名两种 `.needsRecoveryMode` 三语诊断摘要。
- `Sources/main.swift`：抽出 `presentRegionSpoofOutcome`，将 `.needsRecoveryMode` 改为展示带具体原因、`查看恢复模式 3 步` 与 `查看日志` 的 `showNotice` 弹窗，并把 3 步引导底部按钮文案替换为明确覆盖第 1～2 步的三语短句。
- `Tests/LaunchpadTests.swift`（`HIGH-RISK`）：新增 `3rd Party Kexts: Disabled`、`auxiliary extensions not allowed` 与 SIP 阻断的三语解析、弹窗高度防溢出及真实 AppKit 弹窗按钮零截断与日志查看回归单测。
- `CHANGELOG.md`：记录本轮修复、根因与验证方式。

### 原因与踩坑
- 社区 Issue #10 反馈：用户解除旧方案 `uchg` 锁并在恢复模式执行 `csrutil enable --without kext` 后，零 `sudo` 体检因无法调用需 root 的 `bputil -d` 而判定 SIP 已就绪并展示「一键安装国行区码解锁」；点击输入密码后 `install.sh` 检测到 `bputil: 3rd Party Kexts Status: Disabled` 退出，但 `Sources/main.swift` 原逻辑 `case .needsRecoveryMode(_, _):` 丢弃了原因与日志并静默弹回 3 步引导页，导致用户反复点「已放行 SIP？直接尝试一键安装」陷入死循环且不知缺少了「启动安全性实用工具」步骤。

### 验证方式
- 运行 `bash build.sh /tmp/MacOverseas-issue-10.app`（全量规则同步、核心/Swift↔JS、QwenBridge 环回 TLS、Launchpad 三语弹窗/按钮零截断回归单测与 Universal 2 验签）及 `python3 Tools/loop/audit_repo.py --ci` 全通过。

---

### 更新内容（前序记录 · Loop v2）
- **升级 MacOverseas 三条维护 Loop 至 v2（外部 PR 沙盒 CI 隔离 + 真 0-Token 事件驱动 + 采集/队列补漏 + 确定性自动运维）**：
  - **P0 安全加固（防外部 PR 宿主机 RCE + 防误推 `main` + 防 Prompt Injection）**：新增 GitHub Actions `macos-26` 沙盒 CI（`.github/workflows/ci.yml`，只读 `contents: read` 权限），外部社区 Fork PR 统一交由 CI 执行 `build.sh` 与 `audit_repo.py --ci`，严禁 Loop 在宿主机直接执行未审外部代码；将 `Tests/**`、`Tools/**`、`.github/**` 纳入 `HIGH-RISK`；新增 `Tools/loop/install_git_guard.sh` 本地 `pre-push` 钩子配合 GitHub `main` 分支保护双重兜底（`L-008`）；在采集输出与 Loop 1/2/3 规范中明确外部不可信输入防注入隔离。
  - **P1 真 0-Token 事件驱动与采集脚本 6 项修复**：
    - `Tools/loop/fetch_github_delta.py`：全量分页拉取 Issue 评论（消除 >30 条截断）与 PR 变更文件（消除 >50 文件漏标 `HIGH-RISK`）；新增 PR Reviews（`CHANGES_REQUESTED`/`APPROVED`）与 GitHub Actions `check-runs` 跟踪；内置维护者自评回弹抑制与 `ack --refresh` 刷新提交游标。
    - `Tools/loop/fetch_x_delta.py`：主帖回复抓取上限提升至 80 条、单次合并搜索补齐 `to:yushubot OR "@yushubot"` 追问、过滤 `@yushubot` 自推与已回复 ID、感应持久化待发队列 `x-reply-queue.json` 并输出 `has_actionable_updates` 供本机 `launchd` 0-Token 门控判断。
    - 新增 `Tools/loop/x_reply_guard.py`：统一 `@yushubot` 发送前校验（精确 `t.co` 23 字符规则与 280 加权字符、防重/日限/冷却、拦截本机路径与凭据泄漏）、发送后原子归档与超限/验证码阻断入队（`queue-add` / `queue-list` / `queue-mark`）。
  - **P2 确定性审计、文案对齐与自动化卫生大扫除**：新增 `Tools/loop/audit_repo.py`（CI 与 Loop 3 共用），机器核验 `rules.json` 零漂移、三语发版与 `@3x` 下载按钮图一致性（防 `L-003`）、安全红线、旧品牌名与 `TODO`、`LESSONS.md` 三振计数，并支持 Loop 3 自动清理远端 `[gone]` 历史 `loop/*` worktree/分支与聚类高频 FAQ；同步更新 `Tools/loop/notify_feishu.py` 通知页脚与 `AGENTS.md` / `Tools/loop/README.md`。

### 修改内容
- `.github/workflows/ci.yml`（新增）：`macos-15` 沙盒 CI（JS 语法、`rules.json` 零漂移、Python 语法、`build.sh` 全量单测与 Universal 2 验签、`audit_repo.py --ci`）。
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`：固定单测初始基线语言为 `.zhHans`（不依赖宿主机 `Locale.preferredLanguages`，保留原有三语/系统语言解析子测试），解决海外英文/日语 Mac 及 GitHub Actions `macos-15` 跑 `build.sh` 因系统语言为 `en-US` 触发断言失败的隐患。
- `Tools/loop/fetch_github_delta.py`、`Tools/loop/fetch_x_delta.py`、`Tools/loop/notify_feishu.py`：修复 6 项增量采集与状态盲区并对齐分级半自动通知文案。
- `Tools/loop/x_reply_guard.py`、`Tools/loop/audit_repo.py`、`Tools/loop/install_git_guard.sh`（新增）：统一 X 回复护栏与持久化队列、确定性仓库/运维审计器及本地防误推 `main` 钩子安装脚本。
- `AGENTS.md`、`Tools/loop/README.md`、`CHANGELOG.md`：更新安全红线、外部 PR 沙盒验证、事件驱动架构与命令手册。

### 原因与踩坑
- 实查 260+ 轮运行记录发现：外部 PR 直接在宿主机满权限跑 `build.sh` 会执行未经审核的 `Tests/*.swift` 与 `Tools/sync-rules.py`；定时空转每天浪费约 60 次旗舰模型冷启动；`fetch_github_delta.py` 在自评后二次唤醒且存在 30 评论/50 文件/无 PR Review 盲区；Loop 2 超出每轮 2 条上限的草稿在 `ack` 后会被 `seen_tweet_ids` 吃掉导致不再补发；本机历史 `loop/*` worktree 未清理且公众号留言巡检未打通。本轮一次性完成根治并配套本机 Webhook / `launchd` 0-Token 触发器。

### 验证方式
- 运行 `bash build.sh /tmp/MacOverseas-loop-v2-verify.app`（全量规则同步、核心/Swift↔JS、QwenBridge 环回 TLS、Launchpad 三语 UI 单测与 Universal 2 验签）、`python3 Tools/loop/audit_repo.py --ci --local-ops`、`x_reply_guard.py` 隔离沙盒单测、`pre-push` 钩子拦截实测及 GitHub Actions CI 实跑全通过。

---

### 更新内容（前序记录）
- **升级维护 Loop 1 / Loop 2 放权边界为「分级半自动 · 疑问直回」**：依据维护者授权，允许 Loop 1 对明确的 GitHub Issue 使用疑问/排障求助直接 `gh issue comment` 回复，允许 Loop 2 通过官方机器人 `@yushubot` 浏览器会话对明确 X 疑问即时回复，并内置防重查核、单轮最多 2 条/间隔 ≥30 秒节流及遇 `/account/access` / Cloudflare 验证立即停手转草稿护栏；代码修复（Draft PR）、PR 合并/关闭、Issue 关闭与公开发版仍保持严格人工审批。

### 修改内容
- `AGENTS.md`、`Tools/loop/README.md`、`CHANGELOG.md`：同步第 5 节分级放权边界与三 Loop 职责说明。

### 原因与踩坑
- 社区提问高峰期人工逐条点审延迟偏高，且 `@yushubot` 新号在 Graduated Access 阶段若短时间连发多条回复易触发 X `/account/access` Cloudflare 安全验证；将疑问答复放权为即时直回并加入单轮限流与遇验证即停护栏，兼顾响应速度与账号安全。

### 验证方式
- 核查 `git diff` 确认仅更新协作规范与 Loop 文档（无敏感信息、无业务逻辑改动），并实测完成 GitHub Issue #25 即时答复与 Loop 1/2 定时任务同步校验。

## [1.3.1] - 2026-12-20

### 更新内容
- **正式发布 `v1.3.1`（build 9）维护与社区共建版本**：升级 `Info.plist` 与 `Sources/NetworkProber.swift` 至 `1.3.1`（build `9`），新增 `Tools/make-download-btn.swift` 自动读取 `Info.plist` 生成中/日/英三语液态玻璃下载主按钮（`assets/btn-download{,-ja,-en}.png`），并同步三语 `README` 版本徽章、Universal 2 DMG 下载直链与 SHA-256 校验命令。
- **修复千问桥接（Siri 使用任何模型）流式先输出开场白后静默吞掉 `generate_image` 画图调用的问题并加固防重与容错（PR #19，感谢 `@BillWGong`）**：
  - 在 `QwenBridgeOrchestrator.handleStreaming` 的 `didStream` 分支保留已流出的文本项（item 0），按序追加 `image_generator_call`（item 1）与图片消息项（item 2），不再因模型先输出简短开场白而丢弃画图调用；抽取共用帧构造器 `imageCallFrames` / `imageMessageFrames` 与 `generateImageForToolCall` 保持批量与流式路径完全一致。
  - **合入后二次加固**：当 `generate_image` 未显式传入 `caption` 或与已流出开场白相同时，图片消息项 `content` 留空避免 Siri 重复展示两遍开场白（会话记忆完整保留开场白与 `imageRef`）；复用已计算 `summary`；加固 OpenAI Chat 流式分片省略 `index` 时的 `tool_calls` 参数拼接；补齐 `7(e)` / `7(f)` / `7(g)` 实时环回 TLS 回归测试（含去重与画图失败分支）。
- **新增「更多 (…) → 代理规则…」按功能只读预览与纯规则一键复制，修复空选择导出全部规则与 13% 卡顿 AI 指令扩权（PR #23，Refs #21，感谢 `@kieranlien`）**：
  - **纯规则只读预览弹窗**：将原「进阶：手动代理规则」4 项子菜单收敛为单一「代理规则…」弹窗，彻底修复旧版复制规则时将纯文本「使用说明：」混入剪贴板导致代理配置语法报错的缺陷；支持按当前代理待办、单项解锁功能或全部规则切换 4 种客户端格式并「仅复制规则」。
  - **合入前体验与边界优化**：无代理待办时不再默认选中置灰禁用项，改为按芯片智能直达首个适用功能（Apple Silicon 默认 `Apple 智能`、Intel 默认 `Apple News`），无进程规则时不展示冗余 `0 条进程`；保留网页版面向新手的 Clash Verge / Surge 粘贴指引并修正 `ai-prompt-hint` 显隐与品牌名空格；保持与第三方代理客户端 100% 只读解耦（不自动改写或合并用户配置）。
  - **空选择与 CDN 直连收窄**：Swift `ProxyRuleGenerator` 与 `docs/engine.js` 同步移除空集合回退导出全部规则的隐式行为（新增 520 组 Swift↔JS 全子集逐字节比对）；13% 卡顿弹窗「让 AI 帮我配好直连规则」收窄为仅处理 `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` 并附带已检测代理客户端名。
- **补齐 Apple News / News+ 分流规则中的 CloudKit 网关（`DOMAIN,gateway.icloud.com`）与完整 News API 域名，修复「App 能打开但提示 `Feed Unavailable`」的分流规则缺口（Refs #20）**：
  - 在共享规则 SSOT `rules.json` 的 `apple_news` 分组补充精准单域名 `DOMAIN,gateway.icloud.com`（不匹配国区 `*.icloud.com.cn` 与相册/云盘大流量）以及 `news-todayconfig-edge.apple.com`、`news-client.apple.com`、`news-client-search.apple.com`、`news-sports-events.apple.com`、`news-assets.apple.com`、`news.apple.com`，并通过 `Tools/sync-rules.py` 同步至 `Sources/GeneratedRules.swift` 与 `docs/rules.generated.js`。
  - 在不增加任何 UI 控件与弹窗高度的前提下，精炼替换 `ScenarioEvaluator.evaluateAppleNews` 两处三语提示短句以点出 `gateway.icloud.com` 与 `Feed Unavailable`，并在中/英/日三语 `README` 折叠 FAQ 补齐 `Feed Unavailable` 完整排障指引。
- **三语 README 顶部新增千问桥接公开测试版提示 & 记录 Loop 运维错题本条目 `L-008`（PR #24）**：三语 `README` 首行新增公开测试版 `[!IMPORTANT]` 横幅；`.agent/LESSONS.md` 沉淀 `L-008`（强制 `--no-track` + 显式 `HEAD:refs/heads/loop/<slug>` 推送防线）。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`Tools/make-download-btn.swift`、`assets/btn-download{,-ja,-en}.png`、`README.md`、`README.ja.md`、`README.en.md`、`CHANGELOG.md`、`.agent/LESSONS.md`：升级版本号至 `1.3.1`（build `9`）、自动重渲三语 `v1.3.1` 下载按钮图、同步三语下载链接与校验命令，并在 `L-003` 记录发版按钮图防漏检查。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeServer.swift`、`Helper/QwenBridgeLLM.swift`、`Tests/QwenBridgeTests.swift`（`HIGH-RISK`）：流式开场白后追加 `image_generator_call` 与图片消息帧、缺省/重复 `caption` 去重、OpenAI Chat 流式缺 `index` 工具调用参数拼接容错及 `7(e)`/`7(f)`/`7(g)` 实时环回 TLS 回归测试。
- `Sources/CompanionCore.swift`、`Sources/LaunchpadLogic.swift`、`Sources/main.swift`、`docs/engine.js`、`docs/app.js`、`docs/index.html`、`docs/style.css`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`：`ProxyRuleGenerator.preview` 与 `docs/engine.js` 移除空选择隐式导出、`showProxyRules()` 按功能只读预览弹窗与芯片默认选中、CDN 直连 AI 指令收窄并附带客户端名、520 组 Swift↔JS 逐字节校验与三语零截断像素单测。
- `rules.json`、`Sources/GeneratedRules.swift`、`docs/rules.generated.js`、`Sources/CompanionCore.swift`、`README*.md`、`Tests/main.swift`：补齐 `apple_news` 分组精准 `DOMAIN,gateway.icloud.com` 与完整 News API 域名及三语提示/FAQ/单测。
- `.agent/LESSONS.md`：新增 `L-008`（`loop-ops`，1/3）。

### 原因与踩坑
- **流式开场白与 `caption` 重复**：Claude / DeepSeek / 部分中转模型在触发 `generate_image` 前常先流式输出简短开场白，导致 `didStream == true` 提前封口丢弃工具调用；同时若模型未单独传 `caption`，回退使用 `replyText` 会让开场白在 item 0 与 item 2 重复出现，合并时顺手完成了去重与失败分支回归测试。
- **社区 PR 品味与边界二次校准**：PR #23 修复了 3 个真实痛点（纯文本说明混入复制规则、空选择隐式导出全量规则、CDN AI 指令扩权），但原稿存在三语 README 置顶喧宾夺主、删减网页版小白粘贴指引、无待办时默认选中禁用态下拉项等瑕疵；合并前逐项修正并明确守住「只读代理参考、绝不自动改写用户代理配置」边界。
- **Issue #20 `Feed Unavailable`**：外版 Mac 美区环境全绿但规则模式缺少 `gateway.icloud.com` 与 `news-todayconfig-edge` 等端点导致落入 Apple 直连失败，已按精准单域名补齐 SSOT。

### 验证方式
- 运行 `node --check docs/engine.js docs/app.js`、`bash build.sh /tmp/MacOverseas-v1.3.1-verify.app`（25 项核心/520 组 Swift↔JS 校验 + 9 项 QwenBridge 实时环回 TLS 校验 + Launchpad 三语 UI/像素防截断校验 + Universal 2 验签）及 `bash Tools/package.sh /tmp/MacOverseas-v1.3.1-release` 产物打包与 SHA-256 核验全通过。

## [1.3.0] - 2026-12-18

### 更新内容
- **正式发布 `v1.3.0`（build 8）大版本：清理 424 行废弃 `GlassUI` 旧控件、补齐三语 README 千问桥接权限与隐私披露并移除临时发版预告**：
  - 将 `Info.plist` 与 `Sources/NetworkProber.swift` 升级至 `1.3.0`（build `8`），同步三语 `README` 与网页指南版本徽章、下载链接与校验命令，移除 `README.md` / `README.ja.md` 顶部临时 27.3 预告横幅及 `README.en.md` `*(Upcoming)*` 标注，修正两处旧 `⌘8` 快捷键笔误为 `⌘0`，并在权限与网络隐私披露中完整列出千问桥接目录、限定 CA 与外连边界。
  - 合入 Loop 3 巡检清理成果：移除 `Sources/GlassUI.swift` 中 6 个零引用旧控件类共 424 行死代码，并同步更新 `.agent/LESSONS.md`（L-005 / L-006 / L-007）。
- **自下一公开版本起将本仓库原创代码协议升级为 `GNU General Public License v3.0 (GPL-3.0)`（防闭源套壳与商业中转植入，同步补齐 App Bundle 内 `NOTICE-QwenBridge.txt` 归属文件）**：
  - 将根目录 `LICENSE` 替换为 FSF 官方标准 GNU GPL-3.0 文本，同步更新 `Info.plist` 版权声明、「关于与开源致谢」三语文案、`docs/index.html` 页脚及三语 `README`（`README.md` / `README.en.md` / `README.ja.md`）徽章与许可说明；明确历史已发布的 `v1.2.3` 及更早版本仍保留原 MIT 协议，内置 `enableMacosAI` 继续沿用原 Apache-2.0（与 GPL-3.0 单向兼容）。
  - 在三语 `README` 致谢区补充 `SirilLM/siri-llm`（MIT）千问 SSE 协议兼容参考，并在 `build.sh` 组装 `.app` 时同步打包 `Helper/NOTICE-QwenBridge.txt` 至 `Contents/Resources/`。
- **千问桥接新增「免中国手机号一键本地 OAuth 授权 + 官方 `+86` 手机号透传」双模式登录，并在三语文档补充海外机免 SIP 临时反切与「关 SIP + 关 AMFI」技术研究共建说明**：
  - **免手机号一键本地快捷授权（双选登录页，零 UI 膨胀）**：拦截 `oauth2-open.qianwen.com/gateway/oauth2/authorize`（严格校验 `redirect_uri == apple-chatgpt://authorize/callback` 防开放重定向），按浏览器语言自动呈现简中 / 日语 / 英文双选页（含深浅色自适应与严格 CSP）：
    1. **免手机号 · 一键本地快捷授权**：单次随机授权码（10 分钟 TTL、用后即焚）+ 本地签发严格匹配 macOS 27.3 `Anvil/SnowflakeAuthenticationService` 解码结构的 `AuthorizationTokensResponse` / `/gateway/oauth2/me` / `/gateway/oauth2/revoke` 与跨重启无状态 `refresh_token` 续期，**无需中国大陆 `+86` 手机号、无需注册千问账号、零数据发往阿里**；
    2. **官方千问 `+86` 手机号登录**：通过短期 `HttpOnly; Secure` Cookie 切换并剥离内部 Cookie 后原样透明透传至阿里官方登录链路，老用户已有真实千问 Token 100% 兼容。
  - **三语 README 补充海外技术说明与社区共建邀请**：在 `README.md` / `README.en.md` / `README.ja.md` 同步更新免手机号双模式登录、海外版 Mac 免 SIP 临时反切国区轨的条件与取舍，以及为什么海外原生 ChatGPT 扩展受苹果签名 `NSPConfiguration` Cloudflare OHTTP（`oai-gateway.cloudflare.com`）保护暂无法免 SIP 替换、简析「关 SIP + 关 AMFI」路线会破坏 PCC 故不内置的原因，并诚邀各路大神共同探讨共建更优雅的解法。
- **加固千问桥接上游瞬时 `502 / 503 / 504` 自动重试与 Cloudflare RFC 7807 / HTML 报错解析（修复 Siri 卡片吐出截断原始 JSON 与长链接）**：
  - **流式与非流式双路径自动兜底重试**：为 `QwenBridgeLLMClient.callChatStreaming`（首字尚未流出前）与 `executeWithRetry` 统一补齐对 `HTTP 502 / 503 / 504 / 520–523` 及语言无关底层断连（`NSURLErrorNetworkConnectionLost` / `CannotConnectToHost` / POSIX `ECONNRESET` / `EPIPE`）的 1 次短退避自动重试（带耗时预算保护，不拖垮 Siri 超时），大幅吸收 Cloudflare / 中转站瞬时源站抖动。
  - **RFC 7807 Problem Details JSON 与 HTML 错误页清爽解析**：升级 `extractErrorMessage` 与新增 `formatHTTPError`，精准提取 Cloudflare 等上游返回的 `detail` / `title` / `msg` / FastAPI `detail[]` 及 Nginx/Cloudflare HTML `<title>`/`<h1>`，彻底剥离 `https://developers.cloudflare.com/...` 长文档 URL 与原始 HTML/JSON 碎片，并为 `502 / 503 / 504 / 520–524` 给出简明中文网关提示；同时对 `StreamingSSEDelegate` 非 2xx 错误响应正文增加 64KB 缓冲上限防止大体积错误页占内存。
- **整合优化全球英文文档/校验、Issue #10 `uchg` 解锁失败三语修复、中/日/英 FAQ 对齐与 Loop PR 来源防伪识别（合并替代原 PR #11 / #12 / #15 / #16）**：
  - **全球英文文档、最新三语 `4×2` 预览图、Apple News 严格四国出口校验与 `rules.json` `titleEn` SSOT**：新增完整英文版 `README.en.md`（涵盖 Apple News 仅开放 `US / GB / CA / AU` 四国免 SIP 解锁、macOS 27.3+ `Any AI for Siri` 国区千问轨取舍说明、ChatGPT 扩展登录排障、非国行零 SIP/零 kext 安全承诺与 `uchg` 解锁失败排障），同步 `README.md` / `README.ja.md` 为三语入口、8 格 `4×2` 含「Siri 使用任何模型」与顶栏「安全回退（`⌘0`）」及 Intel 5 项免 SIP 准确表述，重渲三张 2× Retina 首页预览图（`assets/preview-home{,-en,-ja}.png`）；`ScenarioEvaluator.evaluateAppleNews` 将 `pepOK` 收紧为严格校验 `US / GB / CA / AU` 杜绝日本/欧盟/新加坡等非支持国误报绿灯；`LocalSystemInspector.localizedWebGuideURL` 英文模式改跳 `README.en.md`；在 `rules.json` 与 `Tools/sync-rules.py` 补齐 `titleEn` SSOT 同步生成至 Swift 与 JS。
  - **修复 Issue #10 `chflags nouchg` 被 macOS 系统策略拦截时吐出原始 AppleScript 报错的问题（三语支持 + 防截断）**：`Vendor/enableMacosAI/install.sh` 的 `unlock_elig_files()` 保留 `chflags` `stderr` 并在命中 `Operation not permitted` 时输出 SIP 文件保护 / 终端完全磁盘访问权限提示（白名单路径与符号链接校验不变）；`RegionSpoofParser.classify` 识别 `解除 uchg 锁失败`、跳过尝试公告行避免部分解锁误报已成功路径，并为 `zh-Hans / ja / en` 三语提供单段紧凑提示与 3～6 文件弹窗防截断摘要（三语均实测 `<=120px`）。
  - **补齐三语 FAQ（ChatGPT 扩展登录回调排障 + 海外/日本版 Mac 零 SIP/零 kext 安全边界 + `uchg` 解除失败恢复模式步骤）**：在不增加软件 UI 负担的前提下统一收进 `README.md` / `README.ja.md` / `README.en.md` 折叠 FAQ。
  - **Loop 1 自动识别 PR / Issue 来源归属并加固防伪边界**：`Tools/loop/fetch_github_delta.py` 运行期动态判定 `[内部·本机提交]` / `[内部·自己人]` / `[外部社区]`（零硬编码隐私，内部 PR 绝不误加黑名单），并加固防伪——仅在通过 GitHub 内部身份或同仓库分支锚点验证后才匹配 commit 邮箱/主机名/本地分支 SHA，防止外部 fork 伪造 git 作者邮箱绕过黑名单；同步更新 `AGENTS.md` 与 `Tools/loop/README.md`。
- **中文对外展示名统一更名为「Mac解锁助手」（英文 `MacOverseas` 及所有底层标识/路径保持不变，老用户零风险平滑升级）并在 README/网页指南自然补充英文 `unlock` 检索词**：
  - **仅改展示层与 `.app` 产物名**：将中文品牌名与 App 产物名由 `Mac外区伴侣` / `Mac外区伴侣.app` 统一更新为 **`Mac解锁助手`** / **`Mac解锁助手.app`**（含窗口标题、菜单栏、关于弹窗、授权提示、脱敏报告、AI 交接提示词、代理规则注释、DMG 卷标、文档与网页指南）；英文名继续保持 **`MacOverseas`**，底层 `CFBundleIdentifier`（`com.chuupiaye.macoverseas`）、`/Library/Application Support/MacOverseas/`、`LaunchDaemon`、受信任本地 CA 名、`/etc/hosts` 标记与 GitHub 仓库/Pages 地址全部不动，确保老用户的原始地区备份、千问桥接配置与安全回退 100% 无缝继承。
  - **README 与 GitHub Pages 英文检索优化**：在 `README.md` / `README.ja.md` 首屏副标题、图片 `alt`、文末折叠英文总览及 `docs/index.html` 元信息自然融入 `unlock` / `Mac unlock` / `unlock Apple Intelligence` 等语义描述，提升搜索与爬虫可发现性；X 监控脚本（`Tools/loop/fetch_x_delta.py`）同时监听新旧中文名避免漏抓老用户反馈。
- **全量新增 English 英文界面支持（简体中文 / 日本語 / English 三语无刷新热切 + `en.lproj` + 英文像素级防截断单测）**：
  - **编译期三语强制覆盖**：将 `Sources/Localization.swift` 中 `L(_:ja:en:)` 升级为编译期三参强制校验，全量翻译 8 个 Swift 源码文件逾 1,350 处界面文案、弹窗、错误引导、脱敏体检报告、代理规则注释与 AI 交接提示词，英文模式下零 CJK 残留。
  - **顶栏三语一键循环与国际用户优化**：新增 `Resources/en.lproj/InfoPlist.strings` 并注册至 `Info.plist` / `build.sh`；顶栏语言胶囊按当前激活语言显示 `中文` / `日本語` / `EN`（左键单点按 `中文 → 日本語 → EN → 中文` 无刷新热切，右键或「更多」菜单可选「跟随系统 / 简体中文 / 日本語 / English」），并微调 `starButton`（`102px`）与 `languageButton`（`76px`）保证三语顶栏、主操作栏及 8 格瓷砖零重叠零截断；英文模式与日语保持一致，在网页 AI 列表优先展示 ChatGPT / Claude / Gemini，并在反馈弹窗置顶 X 私信入口。
  - **全量三语单测验收**：补齐 `Tests/main.swift` 英文系统语言解析、缓存探测/CDN 动态热切、英文报告/提示词/代理规则零 CJK 泄漏校验，以及 `Tests/LaunchpadTests.swift` 英文顶栏/瓷砖/弹窗/主操作栏像素级防截断回归单测。
- **全面优化免关 SIP 千问桥接的系统稳定性与交互体验（Siri 真流式 SSE、API Key 本机自动回填与全链路测连、Helper 过期零 `sudo` 检测、OAuth 302 HTTPS 升级与弹窗减负，中/日双语）**：
  - **Siri / 视觉智能真流式 SSE 输出与 `URLSession` 连接池复用**：新增 `QwenProtocol.StructuredSSEStream`、`QwenBridgeLLMClient.callChatStreaming`（支持 OpenAI Responses / OpenAI Chat / Anthropic / Gemini 四协议实时流式 + `LiveTextFilter` 在线剥离 `<think>`/`<reasoning>` 与 JSON 包裹防泄漏 + `generate_image` 工具调用延迟判定 + 非流式/工具拒收自动回退）与代理感知 `pooledSession()` 连接池复用，大幅压低 Siri 首字等待时间并消除重复 TLS 握手开销。
  - **千问 OAuth 透传边界加固**：`QwenDirectPassthrough.rewriteRedirectLocationToHTTPS` 定向把阿里网关 302 响应头中的 `Location: http://oauth2-open.qianwen.com/...` 升级为 `https://`（彻底避免 Safari / 非 HTTPS-First 浏览器误跳 80 端口拒连）；并在无 TUN 的 Fake-IP（`198.18.0.0/15`）直连失败时自动回退公共 DNS 重试。
  - **彻底消灭「请重新粘贴 API Key」打断体验**：新增用户态 `0600` 本地 Key 缓存 `QwenBridgeClientKeyStore`（`~/Library/Application Support/MacOverseas/qwenbridge-client.json`，绝不写入脱敏报告/日志，卸载时同步清理），弹窗打开/切换服务商自动回填；对旧版升级尚未本地缓存 Key 的运行态用户，点「测试连通」自动直打本机 `https://prod-yabuli.qianwen.com/v1/sessions/responses` 完成 CA 信任 + 443 守护进程 + 已存 Key + 模型全链路实测。
  - **零 `sudo` 自动识别已安装 Helper 版本过期**：启动体检比对 `/Library/Application Support/MacOverseas/QwenBridge/MacQwenBridgeHelper` 的 SHA-256 与当前 App 固化指纹，过期时首页瓷砖显示橙色 **`需更新组件`**（日语 `更新あり`），弹窗提示一键「升级并热更新」。
  - **配置弹窗减负与细节打磨**：移除无独立配置项的假选项「自定义兼容」画图模式；双向联动「关闭画图」与 `AI 画图与改图` 复选框及绘图模型输入框；测试连通执行中禁用按钮防连点；首次启用进度弹窗提前告知将依次确认 2 次系统认证；运行中首页瓷砖悬停 `toolTip` 直接展示当前模型名。
- **修复免关 SIP 千问桥接升级 Helper 后 TLS 签名报 `-25308` 导致 `oauth2-open.qianwen.com` 无法登录（`ERR_CONNECTION_CLOSED`）的 P0 缺陷，并新增系统设置「使用千问」零 `sudo` 检测与全程引导闭环（中/日双语）**：
  - **P0 修复（内存加载 `leaf.p12` + 清理旧版钥匙串叶证书）**：`QwenBridgeCertTool.loadSecIdentity` 在 macOS 15+ 启用 `kSecImportToMemoryOnly`，让 root 守护进程完全在进程内存中加载叶证书与私钥而不写入 `/Library/Keychains/System.keychain`，根治覆盖升级 App 替换 ad-hoc 签名 `MacQwenBridgeHelper` 后私钥 ACL 拒签（`-25308` / `CSSMERR_CSP_NO_USER_INTERACTION`）导致千问 OAuth 登录直接断连（`ERR_CONNECTION_CLOSED`）的问题；同步新增 `cleanupLegacyLeafIdentityFromSystemKeychain()`（通过 `extractMacOverseasLeafCertSHA1s` 仅匹配本机 MacOverseas CA 签发的 `prod-yabuli.qianwen.com` 叶证书），在安装/原地升级与卸载时自动清理旧版残留的钥匙串叶证书及孤立私钥。
  - **零 `sudo` 自动检测系统设置「使用千问」状态并打通全链路引导**：新增 `SystemQwenExtensionState`（`enabled` / `disabled` / `unknown`），零 `sudo` 读取 `com.apple.siri.generativeassistantsettings` 与 `com.apple.generativepartnerservicesettings`，精准识别桥接已运行但系统设置尚未开启/登录「千问」（避免 Siri 卡在「正在处理...」）的场景：
    - 首页「桥接任何模型 27.3+」瓷砖自动显示橙色 **`待开千问`**（日语 `Qwen 未有効`），配置弹窗副标题橙色提示并提供行内「打开 Siri 设置」快捷按钮；
    - 首次启用/热更新成功后，若检测到系统千问未开，直接弹出橙色「桥接已启动，还差最后 1 步！」引导并高亮主按钮「打开 Siri 设置开千问」，从系统设置返回后自动复检刷新；
    - 「ChatGPT 扩展」在桥接健康且系统千问未开时自动切换 `gpt.step2` 为千问专属文案与「打开 Siri 设置去开千问」，单击瓷砖直达引导不再绕 3 卡选择页，并在脱敏体检报告追加 `SystemQwen=<state>`。
- **重构首页为饱满 `4×2` 8 格启动台（新增纯白底 45° 对半斜切 DeepSeek + Claude「Siri 使用任何模型」瓷砖 + 保留「ChatGPT 扩展」），将「安全回退（`⌘0`）」独立为顶部主操作栏按钮（中/日双语）**：
  - **饱满 `4×2` 8 格启动台（`152×122`，左右对称 `28px` 留白）**：`Apple 智能`、`ChatGPT 扩展`、`Siri 使用任何模型`、`Apple News` / `国际版地图`、`聚焦与天气`、`私密代理`、`TV+ 与媒体`，用大白话直达用户心智且排版透气无拥挤，图标采用全纯白苹果圆角底 45° 极细斜线对半切开官方 DeepSeek 蓝鲸 + Claude 陶土橘大标的 `512×512` 极简图标（日语 `Siri で任意モデル`）。
  - **「Siri 使用任何模型」状态清晰且严格区分系统版本**：新增 `SystemEnvironmentSnapshot.isEligibleForQwenBridgeUI`——27.3+ 中国千问轨显示 `免 SIP 可用` / `运行中` / `未运行` 且单击直达 `560×356` 配置弹窗；非 27.3 或 Intel 机显示 `27.3 专有`（不误触发配置）；27.3 海外轨显示 `外区无需`（不计入未完成待办），并同步移除首页顶部重复的「免 SIP 换大模型」按钮。
  - **「安全回退」独立为首页主操作栏按钮（`⌘0`）**：与「交给 AI 全搞定」动态右对齐排布（顶部仅 2 个按钮，中/日文标题与按钮留白充裕、零重叠零截断），同时保留「功能」与「更多 (`…`)」菜单入口。
- **修复免关 SIP 千问桥接透传 OAuth `POST` 重复 `Content-Length` 导致登录报 400（「无法登录」）及升级时自动替换 Helper 二进制**：
  - **修复 OAuth 换取 Token 被阿里网关拒成 `400 Bad Request`**：抽出 `QwenDirectPassthrough.buildUpstreamRequest(_:host:)`，透传上游时严格剥离 `Content-Length`、`Host`、`Connection`、`Keep-Alive`、`Expect`、`Transfer-Encoding` 等逐跳/帧头，规范输出单一 `Host` 与单一 `Content-Length`，彻底解决输入手机号验证码点登录后触发 `Anvil.SignInFailure.failedToFetchCredentials` 的 P0 缺陷。
  - **修复覆盖升级 App 后「保存并更新」未替换旧 Helper 二进制的问题**：`update-config` 比对当前打包 `MacQwenBridgeHelper` 与已安装二进制，版本变更时自动走保留原 CA 与密钥的原地升级替换并重启守护进程，二进制一致时保持零中断 `SIGHUP` 热重载。
- **修复免关 SIP 千问桥接系统 CA 信任授权、OpenAI Responses 解析并升级配置交互（中/日双语）**：
  - **修复系统级 CA 信任写入失败（`SecTrustSettingsSetTrustSettings` `-60008`）**：将 root 写入 `/Library/Keychains/System.keychain`（`security add-certificates`，无头提权安全执行）与 Admin 信任授权（`SecTrustSettingsSetTrustSettings`）解耦——由 `MacOverseas` 图形界面在活跃 Aqua 会话中原生触发系统指纹/密码授权（卸载同步在 Aqua 会话调用 `SecTrustSettingsRemoveTrustSettings`），不篡改 `authorizationdb` 规则；并新增 `0644` 公开证书镜像 `ca-public.crt` / `ca-public.sha1`，让零 `sudo` 体检能真实核验 Admin 信任状态。
  - **修复 OpenAI Responses `"error": null` 误报 `<null>` 并完善 SSE/推理模型测连**：修正 `parseChatResponse` / `parseImageResponse` 将 JSON `null`（`NSNull`）误判为上游报错的 P0 缺陷，新增 OpenAI Responses SSE（`response.output_text.delta` / `response.completed` / `response.failed`）解析，将连通测试 `max_output_tokens` 提升至 `256` 并拦截空正文假成功。
  - **官方服务商锁定地址 + 模型自动检测拉取下拉框**：选官方服务商时锁定 `接口地址` 为官方地址并在同行提供「切换中转站」一键切换至「自定义 / 中转站」；将对话/绘图模型升级为可编辑 `NSComboBox` 下拉框，填完 API Key 后自动（或点右侧刷新按钮）调用 `/models` 过滤并自动填入可用模型名；同步微调弹窗副标题消除尾部省略截断。
  - **千问桥接升级为首页与「ChatGPT 扩展」一级显著入口**：命中 27.3 国行千问轨或已安装桥接时，在首页主操作区直接展示一键直达按钮（`免 SIP 换大模型` / `千问桥接 · 运行中` / `千问桥接 · 未运行`，海外/旧系统保持隐藏不臃肿）；「ChatGPT 扩展」弹窗由底部细条升级为均衡 3 等宽液态玻璃主卡片（`520×236`，国行千问轨下「免 SIP 换大模型」默认首位高亮，同步替换 `bolt.shield.fill` / `checkmark.shield.fill` / `exclamationmark.shield.fill` 清晰图标）。
- **优化免关 SIP 千问桥接 443 端口冲突检测与双语引导（零 `sudo` 前置预检 + 友好服务名 + 一键复制释放命令）**：
  - 安装千问桥接前先执行零 `sudo` 预检（`lsof -F pcn` + `netstat -anv -p tcp` + `ps` 解析完整可执行路径），无需先弹出管理员密码即可拦截回环/通配 443 占用，并精准放行仅绑定非回环网卡 IP（如 `100.64.x.y` / `192.168.x.y`）的监听避免误报。
  - 修复原 `lsof` 默认截断进程名为 9 字符（如 `io.tailsc`）的可读性问题，自动识别常见服务（Tailscale、Docker、OrbStack、Nginx、Apache、Caddy、Surge、Clash / Mihomo 等）或 `.app` 名称；命中 Tailscale 残留 Serve 监听时以单句清晰提示并在弹窗提供「复制释放命令」按钮（自动适配 `tailscale serve reset` 或 `Tailscale.app` 内置路径，中/日双语）。
- **内置 macOS 27.3+ 免关 SIP「千问借壳换大模型」本地定向桥接（完整版，零第三方代理工具依赖，中/日双语）**：
  - **独立免关 SIP 架构**：无需关闭 SIP、无需 Surge / Shadowrocket / Stash（Clash Verge / FlClash / 直连用户均可用），通过编译期 SHA-256 固化验签的 Universal 2 守护进程 `MacQwenBridgeHelper` 监听 `127.0.0.1:443` / `[::1]:443`，将国行 macOS 27.3 原生「使用千问」扩展无缝替换为 OpenAI（ChatGPT）、Anthropic（Claude）、Google（Gemini）、xAI（Grok）、DeepSeek 或任意自定义 OpenAI/Anthropic 兼容接口（严守开源中立，绝不硬编码商业中转/机场）。
  - **密码学级安全收敛（X.509 `nameConstraints`）**：每台 Mac 本机独立签发 RSA-2048 SHA-256 根证书并写入强制关键扩展 `nameConstraints = critical`——**严格只允许签发千问 3 个域名**（`prod-yabuli.qianwen.com`、`oauth2-open.qianwen.com`、`yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com`），绝不触碰任何 `*.apple.com` 或其他站点；签发叶证书后立即覆零粉碎销毁 `ca.key`，API Key 保存在 root 专属 `0600` 配置文件且绝不写入脱敏报告或日志。
  - **完整端到端能力**：支持 Siri 对话与多轮追问记忆、写作工具「撰写」（`@@@` 分隔 + 3 条优化建议）、视觉智能多模态识图、AI 画图与以图改图（含本机 OSS 路径托管与 PNG/JPEG/WebP 校验）、联网搜索引用、系统设置账户标签自定义（`/gateway/oauth2/me` JWT `sub` 提取），以及绕过 `/private/etc/hosts` 直连真实 DNS 的透明透传（不阻断千问 OAuth 登录）。
  - **克制 UI 入口与一键彻底清理**：保持首页 8 块瓷砖不变，在「ChatGPT 扩展」弹窗底部、顶栏「更多 (`…`)」菜单开放 `560×356` 紧凑配置弹窗（含免密码直连测试与 `SIGHUP` 免重启热更新），并在「安全回退」卡片提供一键停用、撤销系统钥匙串限定 CA 并清理 `/private/etc/hosts` 专用标记块。
- **新增 macOS 27.3「千问（Qwen）轨 → ChatGPT 轨」自动识别、一键切轨引导与用户态守护进程刷新（中/日双语）**：
  - 零 `sudo` 体检新增解析 `OS_ELIGIBILITY_DOMAIN_BEMBIDION`、`OS_ELIGIBILITY_DOMAIN_AI_LABELING`、`OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS` 与 `com.apple.gms.availability.pendingOrOptedInRegion`（`RoW` vs `CN`），并兼容 macOS 27.3 `GREYMATTER` 移除区码字段后的硬件区码阻断判定。
  - 在「Apple 智能」与「ChatGPT 扩展」两块瓷砖精准补齐中国千问轨识别（仅命中时展示 `gpt.step0`，海外 `RoW` 保持零额外界面膨胀）：按机型与状态自动分流至恢复模式引导 / 内置 `RegionSpoof` 安装 / 旧锁解锁 / 外区账户设置 / 海外定位 / 刷新 AI 资格与服务，杜绝 27.3 挂代理误报“假绿灯”或滞留千问轨。
  - 脱敏体检报告同步输出 `AITrack`（`RoW` / `CN(Qwen)` / `CN_STALE_GMS(Qwen)`）与 `BEMBIDION` / `GMSRegion` 便于排查。
  - 用户态 PCC 刷新与 `RegionSpoof` 执行成功后自动无感重启 `gui/<uid>/com.apple.generativeexperiencesd`（零 `sudo`、未修改高危 root 提权/kext 链路），触发 macOS 27.3 内置 `ExternalProviderService` 区域变更重置，并在从千问轨切离时提示重启 1 次 Mac 完成切换。
- **将「复杂排障 AI 陪跑提示词优先 + 诚实界定更新能力」融入 Loop 1 / Loop 2 回复规范**：在 `AGENTS.md`、`Tools/loop/README.md` 及 T3 Code 定时任务（Loop 1 / Loop 2）中新增约定——遇到需多步终端/权限/恢复模式操作的反馈时，回复草稿优先附一条带安全护栏的「可直接复制给任意 AI 一步步陪跑解决的提示词」，并如实区分「等新版更新可自动解决」与「受 macOS 系统保护仍需 AI/手动解一次」。
- **中/日文项目主页顶部新增 macOS 27.3 测试与即将发版提示**：在 `README.md` 与 `README.ja.md` 顶部醒目位置添加 GitHub `[!NOTE]` 公告横幅，说明作者正在测试 macOS 27.3 相关功能并即将发布新版本。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`Sources/GlassUI.swift`、`.agent/LESSONS.md`、`README.md`、`README.en.md`、`README.ja.md`、`docs/index.html`、`CHANGELOG.md`：升级版本号至 `1.3.0`（build `8`）、清理 424 行未使用 `GlassUI` 死代码、同步三语 README 千问桥接权限/隐私披露与 v1.3.0 下载链接并记录 L-005～L-007 错题本复盘。
- `LICENSE`、`Info.plist`、`build.sh`（`HIGH-RISK`）、`Sources/main.swift`、`README.md`、`README.en.md`、`README.ja.md`、`docs/index.html`：替换根目录 `LICENSE` 为标准 GNU GPL-3.0 全文，更新 `Info.plist` 版权字段、关于弹窗三语文案、三语 README 徽章与致谢许可段落及网页指南页脚；在 `build.sh` 将 `Helper/NOTICE-QwenBridge.txt` 同 `LICENSE` 一并打入 `.app/Contents/Resources/`。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeServer.swift`、`Tests/QwenBridgeTests.swift`（`HIGH-RISK`）：新增 OAuth 路径与前缀常量、`QwenLocalOAuthStore`（单次随机码 10 分钟 TTL）、`QwenLocalOAuth`（本地 JWT/Refresh Token 构造、严格 `apple-chatgpt://authorize/callback` 校验、HTML 转义与 `Content-Security-Policy` 双选页、内部 Cookie 剥离）、`QwenBridgeOrchestrator.handleOAuthRequest` 全链路处理（`authorize` / `macoverseas-local-complete` / `macoverseas-upstream-start` / `token` / `me` / `revoke`），并新增第 9 项全链路回环 TLS 单测。
- `Sources/main.swift`、`Sources/CompanionCore.swift`：在不增加界面高度与控件的前提下，精炼千问开启引导三语文案提示双模式登录。
- `README.md`、`README.en.md`、`README.ja.md`：更新「Siri 使用任何模型」场景说明并新增免中国手机号双模式登录、海外机免 SIP 临时反切说明及「关 SIP + 关 AMFI」技术分析与社区共建邀请 FAQ。
- `Helper/QwenBridgeLLM.swift`、`Tests/QwenBridgeTests.swift`（`HIGH-RISK`）：扩展 `QwenUpstreamError` 的 `isTransientTransport` / `isTransientRetryable` 与 `isTransientRetryableStatus` / `isTransientTransportError`（兼容中文系统本地化 `URLError` 描述），为 `callChatStreaming` 与 `executeWithRetry` 接入受耗时预算约束的瞬时 5xx/断连 1 次自动重试；新增 `formatHTTPError`、`extractDetailField`、`extractHTMLTitleOrText` 与 64KB 非 2xx 错误缓冲上限；在 `Tests/QwenBridgeTests.swift` 新增第 8 项 RFC 7807 Cloudflare 502 / HTML 错误解析与回环 HTTP 502→200 自动重试/401 不重试单测。
- `README.en.md`、`README.md`、`README.ja.md`、`assets/preview-home{,-en,-ja}.png`：新增完整英文文档与三语 `4×2` 首页预览图，统一三语入口、8 格场景表（含 macOS 27.3+ `Siri 使用任何模型` 与顶栏 `安全回退（⌘0）`）、Intel 5 项免 SIP 准确表述，以及 ChatGPT 登录失败 / 海外版零 SIP 安全边界 / `uchg` 解锁失败三语折叠 FAQ。
- `Sources/CompanionCore.swift`、`rules.json`、`Tools/sync-rules.py`、`Sources/GeneratedRules.swift`、`docs/rules.generated.js`、`Tests/main.swift`：收紧 Apple News `pepOK` 严格校验 `US / GB / CA / AU`、新增 `webGuideURLEn` 英文指南路由、补齐 `rules.json` `titleEn` SSOT 与对应核心回归单测。
- `Vendor/enableMacosAI/install.sh`、`Vendor/enableMacosAI/NOTICE.txt`、`Sources/BuiltInEngines.swift`、`Sources/main.swift`、`Tests/LaunchpadTests.swift`（`HIGH-RISK`）：保留 `chflags` 失败 `stderr` 与系统策略提示、`RegionSpoofParser` 识别 `解除 uchg 锁失败` 并升级为全三语紧凑防截断弹窗（含 `zh-Hans / ja / en` `<=120px` 与部分解锁失败回归单测）。
- `Tools/loop/fetch_github_delta.py`、`AGENTS.md`、`Tools/loop/README.md`：新增运行期零隐私硬编码 PR/Issue 来源归属标注与防外部 fork 伪造 git 元数据绕过黑名单保护。
- `Info.plist`、`Resources/zh-Hans.lproj/InfoPlist.strings`、`build.sh`、`Tools/package.sh`、`Tools/make-icon.swift`、`Sources/main.swift`、`Sources/BuiltInEngines.swift`、`Sources/CompanionCore.swift`、`Sources/LaunchpadLogic.swift`、`Sources/AIHandoff.swift`、`Helper/QwenBridgeServer.swift`（仅 1 处未配置中文错误提示文案，经 `build.sh` 重新固化 SHA-256）、`docs/index.html`、`docs/engine.js`、`docs/app.js`、`README.md`、`README.ja.md`、`AGENTS.md`、`Tools/loop/README.md`、`Tools/loop/notify_feishu.py`、`Tools/loop/fetch_x_delta.py`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`：统一中文对外展示名与 `.app` 产物名为 `Mac解锁助手`；保留全部底层标识符、系统路径与 `MacOverseas` 英文名；在 README/网页指南补充英文 `unlock` 摘要与升级清理旧 `Mac外区伴侣.app` 说明，并在 X 监听词中保留新旧双词兼容。
- `Sources/Localization.swift`、`Resources/en.lproj/InfoPlist.strings`、`Info.plist`、`build.sh`、`Sources/CompanionCore.swift`、`Sources/LaunchpadLogic.swift`、`Sources/BuiltInEngines.swift`、`Sources/AIHandoff.swift`、`Sources/NetworkProber.swift`、`Sources/LaunchpadViews.swift`、`Sources/main.swift`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`、`AGENTS.md`：新增 `.en` 语言枚举与 `en.lproj`、编译期强制三参 `L(_:ja:en:)`、全量英文界面/弹窗/报告/规则/提示词本地化、顶栏 `中文`/`日本語`/`EN` 一键三语循环切换与防截断宽度适配、英文反馈/AI 排序国际优化，以及三语核心/UI 回归单测。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeLLM.swift`、`Helper/QwenBridgeServer.swift`（`HIGH-RISK`）：新增 `StructuredSSEStream`、代理感知 `pooledSession()`、`LiveTextFilter`、`callChatStreaming`（四协议 SSE 流式 + 回退）、`QwenBridgeOrchestrator.handleStreaming`、`QwenBridgeTLSServer` 串行有序流式发送、`QwenDirectPassthrough.rewriteRedirectLocationToHTTPS` 与 Fake-IP 失败回退公共 DNS。
- `Sources/CompanionCore.swift`、`Sources/BuiltInEngines.swift`、`Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/main.swift`：新增 `LocalSystemInspector.isInstalledQwenBridgeHelperOutdated`、`qwenBridgeHelperOutdated`、`LaunchTileStatus.bridgeNeedsUpgrade`、`QwenBridgeClientKeyStore`（`0600` 本地回填与卸载清理）、`BuiltInQwenBridgeRunner.testLocalBridgeEndToEnd`、`ClosureCheckBox` 双向联动画图开关与弹窗防连点/2 次认证提示/瓷砖悬停模型名。
- `Tests/QwenBridgeTests.swift`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`：新增第 7 项 QwenBridge 流式 SSE + `LiveTextFilter` + 工具调用延迟 + OAuth 302 HTTPS 升级单测、Helper 过期 SHA-256 单测，以及 `QwenBridgeClientKeyStore` / 自动回填 / `需更新组件` / 绘图开关联动中/日双语 UI 回归测试。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeMain.swift`（`HIGH-RISK`）：新增 `QwenBridgePublicStatus.isHealthy`、`loadSecIdentity` 启用 macOS 15+ `kSecImportToMemoryOnly`、新增 `extractMacOverseasLeafCertSHA1s(fromSecurityFindOutput:)` 与 `cleanupLegacyLeafIdentityFromSystemKeychain()` 并在 `runInstall` / `runUninstall` 调用。
- `Sources/CompanionCore.swift`、`Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/BuiltInEngines.swift`、`Sources/main.swift`：新增 `SystemQwenExtensionState` 零 `sudo` 解析器与脱敏报告字段、新增 `.bridgeNeedsQwen` 橙色瓷砖状态、升级 `gpt.step2` / `showQwenBridgeModal` / `presentQwenBridgeOutcome` 及返回应用自动复检（`recheckQwenBridgeOnReturn`）中/日双语闭环。
- `Tests/QwenBridgeTests.swift`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`：新增内存签名 `SecKeyCreateSignature` + 零钥匙串泄漏校验、`extractMacOverseasLeafCertSHA1s` 防误删校验、第 22 项系统千问状态解析与 `gpt.step2` 评估单测，以及中/日双语 `待开千问` 瓷砖、弹窗、结果页与零截断回归单测。
- `Sources/CompanionCore.swift`、`Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/main.swift`、`Resources/icon-multi-ai-bridge.png`、`build.sh`、`Tests/LaunchpadTests.swift`、`AGENTS.md`：新增 `isEligibleForQwenBridgeUI` 严格限定 macOS 27.3+ 中国千问轨与 Apple Silicon；引入 `LaunchpadTileID`（8 格 `4×2`，含全纯白苹果圆角底 45° 对半斜切官方 DeepSeek + Claude 矢量 SVG 生成的 `Resources/icon-multi-ai-bridge.png` 独立 `Siri 使用任何模型` / `Siri で任意モデル` 瓷砖及 5 种清晰状态），移除首页顶部重复的 `qwenBridgeHomeButton` 仅保留「安全回退（`⌘0`）」+「交给 AI 全搞定」双按钮；更新 `Tests/LaunchpadTests.swift` 全套 `4×2` 布局、图标加载、27.3+/旧系统/海外/Intel 瓷砖行为及中/日文标题与主操作栏零截断单测并同步 `AGENTS.md`。
- `Helper/QwenBridgeServer.swift`、`Helper/QwenBridgeMain.swift`、`Tests/QwenBridgeTests.swift`：抽出 `QwenDirectPassthrough.buildUpstreamRequest(_:host:)` 剥离重复 `Content-Length`/`Host` 与逐跳请求头；`runUpdateConfig` 新增 `isInstalledBinaryUpToDate()` 检测并在二进制更新时自动就地升级守护进程；补齐 OAuth `POST`/空体 `GET` 透传序列化回归单测。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeMain.swift`、`Helper/QwenBridgeLLM.swift`、`Sources/CompanionCore.swift`、`Sources/BuiltInEngines.swift`、`Sources/main.swift`、`Tests/QwenBridgeTests.swift`、`Tests/LaunchpadTests.swift`：新增 `QwenBridgeTrustTool`（纯 Swift SHA-1 校验、`SecTrustSettingsCopyTrustSettings` / `SetTrustSettings` / `RemoveTrustSettings` 封装）与 `ca-public.crt`/`ca-public.sha1` 公开镜像，拆分 `--defer-trust` / `--skip-trust-remove` 避免 `osascript` 无头会话触发 `-60008`；修复 `extractUpstreamErrorObject` 过滤 `NSNull` 并新增 `/models` 自动拉取与分类；升级 `showQwenBridgeModal` 锁定官方 URL、新增「切换中转站」按钮与 `NSComboBox` 模型下拉/自动检测，并补齐回归单测。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeMain.swift`、`Sources/BuiltInEngines.swift`、`Sources/main.swift`、`Tests/QwenBridgeTests.swift`、`Tests/LaunchpadTests.swift`：新增共享 `QwenBridgePortConflict` / `QwenBridgePortInspector`（解析 `lsof -nP -F pcn`、macOS 14+ `netstat -anv` `process:pid` 与 macOS 13 数值 `pid`、排除本机自身 `MacQwenBridgeHelper` 与非回环 IP 监听、结构化错误编码回传），接入 `BuiltInQwenBridgeRunner.install` 零 `sudo` 前置预检与双语 `.portConflict` 弹窗（支持就地「复制释放命令」），并补齐对应单测与 UI 回归校验。
- `Helper/QwenBridgeProtocol.swift`、`Helper/QwenBridgeLLM.swift`、`Helper/QwenBridgeServer.swift`、`Helper/QwenBridgeMain.swift`、`Helper/NOTICE-QwenBridge.txt`：新增原生 Swift Universal 2 免关 SIP 千问定向桥接协议栈、X.509 `nameConstraints` 本地 CA 工具、四格式多模型/绘图客户端、`Network.framework` TLS 1.2+ 服务器、绕过 hosts 的 UDP DNS 透明透传、LaunchDaemon CLI 与 `SirilLM/siri-llm`（MIT）协议致谢声明。
- `Sources/CompanionCore.swift`、`Sources/BuiltInEngines.swift`、`Sources/main.swift`、`build.sh`：集成零 `sudo` 桥接状态体检、脱敏报告摘要、SHA-256 固化提权执行器 `BuiltInQwenBridgeRunner`、「ChatGPT 扩展 / 更多菜单 / 安全回退」入口与 `560×356` 双语配置弹窗，并在 `build.sh` 编译打包 Universal 2 `MacQwenBridgeHelper` 与新增第 4 步零 `sudo` Live Loopback TLS 单测门禁。
- `Tests/QwenBridgeTests.swift`、`Tests/main.swift`、`Tests/LaunchpadTests.swift`：新增 5 项 QwenBridge 协议/限定 CA/Live Loopback TLS 端到端单测与中/日双语 UI/回退回归测试。
- `Sources/CompanionCore.swift`：扩展 `EligibilitySnapshot` 解析 27.3 `BEMBIDION` / `AI_LABELING` / `gmsOptedInRegion` 并新增 `isChinaAITrackActive`、`hasStaleChinaGmsCacheAfterEligibilityCleared`、`isChinaAITrackBlockingChatGPT` 与脱敏报告轨道字段；升级 `evaluateAppleIntelligence` 与 `evaluateChatGPTExtension`（命中中国轨时前置 `gpt.step0`）。
- `Sources/LaunchpadLogic.swift`：新增 `gpt.step0` 6 分支智能路由（国行未放行/已放行、外版国区账单/CN 定位、旧锁、27.3 升级残留千问缓存）并优化 `ai.step1` 中国轨残留引导。
- `Sources/main.swift`：抽出零 `sudo` `kickstartUserServices`，在 `refreshPCCDaemons` 与 `RegionSpoof` 成功后同步刷新 `gui/<uid>/com.apple.generativeexperiencesd`，从千问轨切离后追加重启提示。
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`：新增第 21 项 `CompanionCore` 单测与 6 组中/日双语 Launchpad 27.3 千问 → ChatGPT 路由回归测试。
- `AGENTS.md`、`Tools/loop/README.md`、`CHANGELOG.md` 及 Loop 1 / Loop 2 定时任务配置。
- `README.md`、`README.ja.md`：顶部新增双语 `> [!NOTE]` 测试与发版预告横幅（待新版本发布后可直接移除）。

### 原因与踩坑
- 为防止第三方将即将发布的 `Siri 使用任何模型` / 三语完整版代码闭源套壳、倒卖或私自植入商业代理/中转服务，同时保留透明可审计的开源信任口碑，选用与现有 `Apache-2.0`（`enableMacosAI`）及 `MIT`（`macgps` / `siri-llm`）完全兼容的正统 `GPL-3.0` 强传染协议；且所有改动仅先落在私有开发分支 `private-dev` → `private/main`，不影响已公开的 `v1.2.3`（MIT）仓库状态。
- 对本机 macOS 27.3 `Anvil.framework` 与苹果远程签名 `NSPConfiguration` 只读核查确认：（1）海外原生 ChatGPT 扩展强制 `set_usesNWLoader(true)` 且 `api.chatgpt.com` / `auth.openai.com` / `api.openai.com` 被锁进 Cloudflare OHTTP 网关（`oai-gateway.cloudflare.com`），免关 SIP 无法在网络层劫持，而「关 SIP + 关 AMFI（`amfi_get_out_of_my_way=1`）」注入路线会破坏苹果 PCC 设备完整性证明（`deviceIsInsecure`），绝不应内置；（2）国行千问 `SnowflakeAuthenticationService` 不做远程 JWT 公钥验签，仅校验标准 OAuth2 `AuthorizationTokensResponse` / `UserInfoResponse` / `RevokeAuthorizationTokensResponse` 字段，因此可在已受 `nameConstraints` 约束的 `oauth2-open.qianwen.com` 上直接提供免手机号本地授权与官方 `+86` 透传双选项；同时需确保 `enableAccountLabel == false` 时本地 Token 访问 `/gateway/oauth2/me` 仍走本地响应，且官方登录回跳时用短期 `HttpOnly` Cookie 避免二次弹出选择页。
- 真机使用「Siri 使用任何模型」接入 Cloudflare 代理中转站时复现两处叠加短板：（1）Cloudflare 回源瞬时异常返回 `HTTP 502` 的 RFC 7807 `application/problem+json`（含超长 `type` 文档链接与 `title`/`detail`，不含 `error`/`message`），旧版 `extractErrorMessage` 未识别该结构而直接把原始 JSON 截断至 180 字符甩给 Siri，导致 4 行下划线长链接占满卡片且关键 `detail` 被腰斩为 `"The o`；（2）旧版流式路径 `callChatStreaming` 对首字前 `502 / 503 / 504` 与断连完全不重试，`executeWithRetry` 也只重试 `503` 且仅匹配英文 `"network connection was lost"`（漏掉中文系统下的 `"网络连接已中断。"`），使偶发网关抖动直接暴露为报错弹窗。
- 整合审计原 PR #11 / #12 / #15 / #16 时排除了 3 处隐患：（1）原 PR #11 切出于三语合入之前，新增代码仍调用旧双参数 `L(_:ja:)` 会在 `main` 直接编译失败，且 6 文件路径弹窗未验证英文高度；整合时已全量补齐 `en:` 三语与 `<=120px` 回归单测；（2）原 PR #16 仅凭 git commit 邮箱/主机名就能将 PR 标为内部并免除黑名单，存在外部 fork 伪造作者邮箱绕过黑名单的风险，现已收紧为必须先命中 GitHub 内部身份或同仓分支锚点；（3）`README.md` / `README.ja.md` 此前仍残余旧版 `其余 6 项` 与 `第 8 格「安全回退（⌘8）」` 表述，与新渲染的 `4×2` 含「Siri 使用任何模型」首页截图及 `README.en.md` 不一致，已同步修正。
- 改名评估确认：将中文名从「Mac外区伴侣」升级为更直白、能覆盖「Siri 接任何模型」等非外区场景的「Mac解锁助手」，同时坚持**展示层与底层标识解耦**——不改动 `com.chuupiaye.macoverseas`、`/Library/Application Support/MacOverseas/`、`com.chuupiaye.macoverseas.qwenbridge`、受信任 CA 名称、`/etc/hosts` 标记及 GitHub 仓库 slug，彻底规避老用户升级丢失 `originalAppleLocaleBackup` 地区备份、443 端口冲突、旧残留无法回退及 GitHub Pages 404 问题；同时保留 `MacOverseas` 英文名避开 `UnlockMaster` 在海外语境的破解/激活锁歧义，并通过 README/Pages 英文摘要自然承接 `unlock` 搜索流量。
- 实机与代码联合审计发现 6 处真实痛点：（1）`API Key` 仅存 root `0600` 导致每次回弹窗点拉取模型或测连都要重新找 Key 粘贴，极度打断心流；（2）覆盖升级 App 后若未重点保存，后台会静默继续运行旧版 Helper 二进制；（3）非流式转发在慢模型/推理模型下让 Siri 长时间卡在「正在处理...」，且每轮新建销毁 `URLSession` 增加额外 TLS 握手耗时；（4）阿里 OAuth 302 跳转返回明文 `http://oauth2-open.qianwen.com/...`，Safari 等非 HTTPS-First 浏览器会撞上未监听的 80 端口；（5）弹窗内「自定义兼容」画图模式无独立地址/Key 输入且与「AI 画图与改图」复选框语义重叠；（6）`LiveTextFilter` 初版在 `</think>` 闭合后调用 `trimmingCharacters` 误裁尾部空格，被单测直接拦截并改为仅裁剪前导空白 `drop(while: \.isWhitespace)`。
- 真机 macOS 27.3（`26C62`）实测暴露两处叠加根因：（1）旧版 `SecPKCS12Import` 未设 `kSecImportToMemoryOnly`，首次安装时把 `leaf.p12` 私钥写进 `/Library/Keychains/System.keychain` 且 ACL 绑定到首版 ad-hoc 二进制 CDHash；当覆盖升级后 `update-config` 替换了新版 `MacQwenBridgeHelper` 并复用同一 `leaf.p12` 时，`SecPKCS12Import` 撞上 `CSSMERR_DL_INVALID_UNIQUE_INDEX_DATA` 跳过导入并复用旧 ACL 私钥，导致守护进程每次 TLS 握手都在 BoringSSL 触发 `SecKeyCreateSignature failed: -25308 (CSSMERR_CSP_NO_USER_INTERACTION)` 直接断开连接，表现为浏览器登录 `oauth2-open.qianwen.com` 报 `ERR_CONNECTION_CLOSED`。（2）桥接启用后系统设置「使用千问」默认仍关闭（`isEnabled=0`、`com.apple.external.snowflake` `enablementCount=0`），用户直接呼出 Siri 会卡死在「正在处理...」且软件原界面缺乏显性引导，导致连开发者都容易漏掉开启与登录千问的步骤。
- 实机预览发现：`700×396` 窗口若只摆 6 格 `3×2` 瓷砖会显得空旷，而多色块、重色底或三标裁切图标在 `70×70` 瓷砖尺寸下均显杂乱，且标题带「桥接」或 `27.3+` 偏技术/拥挤；最终在第 3 格采用大白话清爽标题「Siri 使用任何模型」（旧系统下方状态行自带 `27.3 专有` 标注）配全纯白底 45° 对半斜切官方 DeepSeek 蓝鲸与 Claude 大标，与相邻「ChatGPT 扩展」互补不重复，兼顾极简质感与 0.1 秒直观识别。
- 实机 macOS 27.3 登录千问时复现：输入手机号与验证码点登录后，系统 `Anvil` 向 `https://oauth2-open.qianwen.com` 发送带 body 的 `POST` 换取 Token 请求；旧版 `QwenDirectPassthrough.forwardRaw` 复制原始请求头时漏过滤 `content-length` 又追加一行 `Content-Length`，导致阿里 SLB（`alibaba-ga`）按防请求走私策略直接返回 `HTTP/1.1 400 Bad Request`（323 字节 HTML 错误页）；同时旧版 `update-config` 在守护进程存活时仅发 `SIGHUP` 而不检查二进制是否变更，导致升级新版 App 后仍运行旧 Helper。
- 实机 macOS 27.3 发现两处关键真机坑：（1）`osascript do shell script ... with administrator privileges` 会剥离 Aqua 图形会话，导致 `security add-trusted-cert -d` 内部的 `SecTrustSettingsSetTrustSettings` 被 `com.apple.trust-settings.admin` 拒为 `no user interaction was possible`；且旧版 `ca.sha1` 藏在 `0700` 目录内，非 root 体检无法核验真实信任状态。改为 root 只写 `System.keychain` 与 `0644` 公开证书镜像、GUI 进程在 Aqua 会话中原生调用 `SecTrustSettingsSetTrustSettings` 后彻底根治。（2）OpenAI Responses API 每次成功返回均携带 `"error": null`，Swift `JSONSerialization` 将其解码为非 `nil` 的 `NSNull()`，导致 `if let err = json["error"]` 误报 `上游报错：<null>`。
- 实机复现发现：Tailscale 即使处于停止状态，只要曾配置过 `tailscale serve`，其 macOS 系统网络扩展（root 权限 `io.tailscale.ipn.macsys.network-extension`）仍会持续监听 `*.443`；旧版仅在提权后执行默认表格格式 `lsof` 检测，既让用户白输一次密码，又把进程名截断成晦涩的 `io.tailsc`，且无法区分非回环网卡绑定与本机 `127.0.0.1`/`::1` 冲突。借助非 root 可见的 `netstat -anv -p tcp` 搭配 `ps -ww -p <pid> -o comm=` 即可在提权前精准定位并给出可复制的一键释放命令。
- macOS 27.3 国行 Mac 若不想关 SIP 装 `RegionSpoof.kext`（或想在保留 iOS App 兼容的前提下使用 GPT / Claude / Gemini），系统设置中的「使用千问」会由 `BlackPowderInferenceExtension`（`_modelmanagerd` 进程）请求阿里千问 3 域名；因此本地限定 CA 必须写入 `/Library/Keychains/System.keychain`（系统级信任）而非用户钥匙串，且必须使用 `RSA-2048 + SHA-256` 并分离 `csr.cnf` / `ext.cnf` 避免 LibreSSL 默认 SHA-1 导致 `SecTrustEvaluateWithError` 报 `-67735`；同时 `hosts` 写入统一操作真实文件 `/private/etc/hosts`（避开 `/etc` 符号链接校验误伤），`DispatchSourceSignal` 保持模块级强引用防 `-O` ARC 提前释放破坏 `SIGHUP` 热重载。
- 在真实 macOS 27.3（`26C62`）实机与固件配置核验发现：27.3 中 `OS_ELIGIBILITY_DOMAIN_GREYMATTER` 已移除 `DEVICE_REGION_CODE` / `COUNTRY_BILLING` / `COUNTRY_LOCATION` 三个字段，单靠 `GREYMATTER == 4` 无法区分海外 `RoW`（ChatGPT）与国行 `CN`（Qwen / Snowflake）；同时 `ChatGPT 扩展` 原逻辑只测网络与 TUN，27.3 国行用户直接点开会被假绿灯误导。结合 `BEMBIDION`（`ChinaPolicy`）、`FOUNDATION_MODELS`（`Not(ChinaPolicy)`）与 `com.apple.gms.availability.pendingOrOptedInRegion` 即可零 `sudo` 精准判轨，并通过用户态 `LaunchAgent` 刷新 `generativeexperiencesd` 避免触碰高危 root `Vendor/enableMacosAI` 链路。
- 面对恢复模式、`chflags`/SIP 权限等繁琐多步排障，直接给普通用户贴一大段终端命令门槛偏高、容易劝退；提供带安全边界的现成 AI 陪跑提示词能显著降低实操心理负担，同时诚实界定新版本能力边界避免误导。
- 放在 `<div align="center">` 首屏主视觉之前采用 GitHub 原生 `[!NOTE]` 提示框，确保桌面端与移动端均首屏直见、兼容深浅色模式，且不破坏居中头图排版结构。

### 验证方式
- 升级至 `v1.3.0`（build 8）并清理 424 行 `GlassUI` 死代码后，执行完整 `bash Tools/package.sh /tmp/MacOverseas-release-1.3.0`（内含全量 `build.sh` 零 `sudo` 单测与 Universal 2 编译验签 + Finder DMG 布局）：23/23 `CompanionCore` 单测、9/9 `QwenBridge` 单测与回环 TLS 测试、全套三语 Launchpad UI 回归单测全部通过，并生成 `MacOverseas-1.3.0-macOS-Universal.dmg`（`c5247efb...`）、`MacOverseas-1.3.0-macOS-Universal.zip`（`55eb6a91...`）与 `MacOverseas-1.3.0-SHA256.txt`。
- 替换 `GPL-3.0` 与补齐 `NOTICE-QwenBridge.txt` 打包后，再次运行全量零 `sudo` `bash build.sh /tmp/MacOverseas-verify.app`：23/23 `CompanionCore` 单测、9/9 `QwenBridge` 单测与回环 TLS 测试、三语 Launchpad UI 单测及 Universal 2 验签全部通过，并核验 `.app/Contents/Resources/LICENSE` 为 `GNU GENERAL PUBLIC LICENSE Version 3` 且含 `NOTICE-QwenBridge.txt`。
- 运行全量 `bash build.sh /tmp/MacOverseas-verify.app`（全程零 `sudo`，未修改宿主机系统配置）：
  - `rules.json` 同步无漂移，23/23 `CompanionCore` 与 Swift↔JS 一致性单测通过；
  - 9/9 `QwenBridge` 零 `sudo` 单测与回环 TLS 测试全部通过（含新增第 9 项：中/英双选页 CSP 与 XSS 转义、非白名单 `redirect_uri` 拒绝、`macoverseas-local-complete` 302 回调、单次授权码换本地 JWT Token 与防重放、`refresh_token` 无状态续期、`enableAccountLabel=false` 下本地 `/me` 零外泄、本地 `/revoke`、`macoverseas-upstream-start` Cookie 设置与透传剥离、真实千问 Token 透传回归）；
  - 全套 Launchpad 三语 UI 与引擎回归单测通过；
  - Universal 2（`x86_64` + `arm64`）编译、`MacQwenBridgeHelper` SHA-256 重新固化与 `codesign --verify --deep --strict --all-architectures` 全部通过。
- 运行全量 `bash build.sh /tmp/MacOverseas-verify.app`（全程零 `sudo`，未修改宿主机系统配置）：
  - `rules.json` 同步无漂移，23/23 `CompanionCore` 与 Swift↔JS 一致性单测通过；
  - 8/8 `QwenBridge` 零 `sudo` 单测全部通过（含新增第 8 项：Cloudflare RFC 7807 `502` / HTML 错误页解析、语言无关断连分类、回环 HTTP 服务器实测流式与非流式 `502 → 200` 自动重试恢复、持续 `502` 清爽报错以及 `401` 绝不误重试校验）；
  - 全套 Launchpad 三语 UI 与引擎回归单测通过；
  - Universal 2（`x86_64` + `arm64`）编译、`MacQwenBridgeHelper` SHA-256 重新固化与 `codesign --verify --deep --strict --all-architectures` 全部通过。
- 运行 `python3 Tools/sync-rules.py`、`sh -n Vendor/enableMacosAI/install.sh`、`python3 -m py_compile Tools/loop/fetch_github_delta.py`（加 `classify_origin` 防外部 fork 伪造与内部归属单测）及全量 `bash build.sh /tmp/MacOverseas-verify.app`（全程零 `sudo`，未修改宿主机系统配置）：
  - `rules.json` 同步无漂移，23/23 `CompanionCore` 与 Swift↔JS 一致性单测通过（含 Apple News `JP/DE/HK/TW/KR/SG` 拦截与 `US/GB/CA/AU` 放行、`localizedWebGuideURL` 三语路由、`titleEn` SSOT）；
  - 7/7 `QwenBridge` 零 `sudo` 单测通过；
  - 全套 Launchpad 三语 UI 与引擎回归单测通过（含 Issue #10 原始 6 路径日志与部分解锁失败单测，`zh-Hans / ja / en` 弹窗高度均 `<=120px`）；
  - Universal 2（`x86_64` + `arm64`）编译、最新 `install.sh` SHA-256 固化校验与 `codesign --verify --deep --strict --all-architectures` 全部通过。
- 运行 `python3 -m py_compile Tools/loop/fetch_x_delta.py Tools/loop/notify_feishu.py`、`bash build.sh /tmp/MacOverseas-verify.app` 与 `SKIP_DMG_LAYOUT=1 bash Tools/package.sh /tmp/MacOverseas-pkg-verify`（全程零 `sudo`，未修改宿主机系统配置）：
  - `rules.json` 同步通过，22/22 `CompanionCore` 与 Swift↔JS 字节级一致性单测通过（含 `docs/engine.js` 同步改名校验）；
  - 7/7 `QwenBridge` 协议、限定 CA 与真实回环 TLS 1.2+ 单测通过；
  - 全套 Launchpad 三语 UI 与引擎回归测试通过（验证中文窗口标题为 `Mac解锁助手` 且中/日/英布局零截断）；
  - Universal 2（`x86_64` + `arm64`）`Mac解锁助手.app` 编译、SHA-256 固化验签，以及 `MacOverseas-1.2.3-macOS-Universal.dmg`（卷标 `Mac解锁助手`）/ `.zip` / `SHA256.txt` 打包校验全部通过。
- 在真机 macOS 27.3（`26C62`）运行 `bash build.sh /tmp/MacOverseas-verify.app` 并验签安装至 `dist/Mac外区伴侣.app` 与 `/Applications/Mac外区伴侣.app`（全程零 `sudo`）：
  - `rules.json` 同步通过，22/22 `CompanionCore` 与 Swift↔JS 一致性单测通过（含 Helper 过期 SHA-256 零 `sudo` 判定与 `HelperOutdated=true` 诊断报告字段）；
  - 7/7 `QwenBridge` 零 `sudo` 单测全部通过（新增真流式 SSE 3 片段回环 TLS 1.2+ 实测、`LiveTextFilter` 分片 `<think>` 剥离与尾部空格保留、`generate_image` 工具调用延迟无头污染、4 协议流式请求构造与 OAuth 302 `http://`→`https://` 仅改头不改体校验）；
  - 全套 Launchpad 中/日双语 UI 回归测试通过（含 `QwenBridgeClientKeyStore` `0600` 读写/隔离/清理、弹窗自动回填 Key、`需更新组件`/`更新あり` 零截断、移除「自定义兼容」及画图复选框/下拉双向联动、悬停模型名 `toolTip`）；
  - Universal 2（`x86_64` + `arm64`）编译、SHA-256 固化校验与 `codesign --verify --deep --strict --all-architectures` 全部通过。
- 在真机 macOS 27.3（`26C62`）运行 `bash build.sh /tmp/MacOverseas-verify.app` 并验证 `dist/Mac外区伴侣.app` 签名（全程零 `sudo`，未修改宿主机系统配置）：
  - `rules.json` 同步通过，22/22 `CompanionCore` 与 Swift↔JS 一致性单测通过（含真实 macOS 27.3 `com.apple.siri.generativeassistantsettings` / `com.apple.generativepartnerservicesettings` 各种启用/禁用/残留组合解析）；
  - 6/6 `QwenBridge` 零 `sudo` 单测全部通过（含 `kSecImportToMemoryOnly` 内存加载后 `SecKeyCreateSignature` 正常签名与零钥匙串泄漏校验、`extractMacOverseasLeafCertSHA1s` 精准忽略 CA 及第三方证书、`127.0.0.1` 临时端口基于内存身份的真实 TLS 1.2+ 7 场景端到端握手通过）；
  - 全套 Launchpad UI 与中/日双语回归单测通过（含 `待开千问` / `Qwen 未有効`、直达 Siri 设置引导、弹窗行内按钮与结果页零截断检查）；
  - Universal 2（`x86_64` + `arm64`）主程序与 `MacQwenBridgeHelper` 编译、SHA-256 固化核对与 `codesign --verify --deep --strict --all-architectures` 全部通过。
- 在真机 macOS 27.3（`26C62`）运行 `bash build.sh /tmp/MacOverseas-verify.app` 与 `SKIP_DMG_LAYOUT=1 bash Tools/package.sh /tmp/MacOverseas-pkg-verify` + `hdiutil verify`：
  - `rules.json` 同步通过，21/21 `CompanionCore` 与 Swift↔JS 一致性单测通过；
  - 6/6 `QwenBridge` 零 `sudo` 单测全部通过（含真实 RSA-2048 `nameConstraints` CA + `ca.key` 粉碎校验 + `SecTrustEvaluateWithError` 放行千问 3 域名并拒绝 `apple.com`、hosts 幂等读写、四格式 LLM 解析、`127.0.0.1` 临时端口真实 TLS 1.2+ 端到端校验、OAuth `POST`/空体 `GET` 上游透传单一 `Content-Length`/`Host` 序列化回归校验，以及 `lsof -F pcn` / macOS 13 & 14+ `netstat -anv` 端口 443 冲突解析与友好服务名映射校验）；
  - 全套 Launchpad UI 与中/日双语回归单测通过；
  - Universal 2（`x86_64` + `arm64`）主程序与 `MacQwenBridgeHelper` 编译、SHA-256 固化核对、严格 Ad-hoc 验签及 DMG/ZIP/SHA-256 打包完整性校验全部通过（全程零 `sudo`，未修改宿主机系统配置）。
- 核对 `AGENTS.md`、`Tools/loop/README.md`、`CHANGELOG.md` 差异与 T3 Code Loop 1 / Loop 2 定时任务更新结果。

## [v1.2.3] - 2026-12-18

### 更新内容
- **正式发布 `v1.2.3`（build `7`，Universal 2 DMG + ZIP + SHA-256，统一顶栏 Star 按钮文案为「鼓励作者」）**：
  - 升级版本号至 `v1.2.3`（`CFBundleVersion=7`），同步刷新 `README.md`、`README.ja.md`、首页蓝底下载按钮图（`assets/btn-download.png`）与内置版本号常量（`Sources/NetworkProber.swift`）。
- **统一顶栏右上角 Star 胶囊文案为「鼓励作者」**：
  - 将顶栏按钮在未点击与已点击 Star 两种状态下统一显示为「鼓励作者」（日语统一显示为「Starで応援」），不再在点击后切换为「感谢鼓励」/「応援に感謝」，同时继续通过空心/实心橙色星标（`star` / `star.fill`）区分状态并保留已 Star 防打扰标记。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`assets/btn-download.png`、`README.md`、`README.ja.md`、`CHANGELOG.md`：升版 `v1.2.3`（`build 7`）并刷新首页下载按钮。
- `Sources/main.swift`：新增 `AppDelegate.starButtonTitle` 统一初始化、热切语言及点击打开 GitHub 后的顶栏 Star 胶囊标题。
- `Tests/LaunchpadTests.swift`：更新顶栏按钮断言并新增 `hasStarredAuthorV11 = true` 场景下中/日双语保持「鼓励作者」/「Starで応援」的回归测试。

### 原因与踩坑
- 原先点击一次 Star 按钮后，顶栏永久变为「感谢鼓励」，不仅在截图/演示时容易误解按钮用途，也与「问题反馈」四字动词结构不对称；统一为四字「鼓励作者」并保留星标实心变化更直观克制。

### 验证方式
- `bash Tools/package.sh`（`v1.2.3` 正式打包）：`plutil -lint Info.plist` OK，20/20 `CompanionCore` 与 Swift↔JS 一致性单测、Launchpad UI 单测（含已 Star 状态回归校验）、Universal 2（`x86_64` + `arm64`）编译、严格 Ad-hoc 验签、`hdiutil verify` DMG 完整性校验及 GitHub Release `v1.2.3` 3 份附件（`.dmg`/`.zip`/`SHA256.txt`）上传核对全部通过。

## [v1.2.2] - 2026-12-18

### 更新内容
- **正式发布 `v1.2.2`（build `6`，Universal 2 DMG + ZIP + SHA-256，精简 macOS 15+ kext 批准指引、补齐中/日双语 FAQ 并确立极简维护铁律）**：
  - 升级版本号至 `v1.2.2`（`CFBundleVersion=6`），同步刷新 `README.md`、`README.ja.md`、首页蓝底下载按钮图（`assets/btn-download.png`）与内置版本号常量（`Sources/NetworkProber.swift`）。
- **精简国行 kext 隐私批准弹窗文案（单句替换、零界面膨胀）并补齐中/日文首页折叠 FAQ（[#8](https://github.com/yushu-ing/MacOverseas/pull/8)，响应 X 社区真实反馈）**：
  - 将 `.needsPrivacyApproval` 弹窗原单句替换为更贴合 macOS 15+ 的紧凑单句（同时覆盖「允许」与「详细信息…」及 `⌘Q` 重开系统设置），不追加第二段说明，定位确认弹窗保持原样零膨胀。
  - 将详细排障与高频答疑（看不到「详细信息…」/ 外置硬盘 / 序列号与保修 / 定位与时区 / 系统更新 / 走马灯）统一收进 `README.md` 与 `README.ja.md` 的折叠式「常见问题（FAQ）」区块。
- **确立产品取舍、UI 防臃肿与 Bug 先复现铁律，并同步升级 3 条自动化 Loop**：
  - 在 `AGENTS.md` 与 Loop 1 / Loop 2 / Loop 3 定时任务中固化「建议一概不听、真实反馈积极吸纳」「UI 与文案防臃肿（以精准短句替换代追加、长排障入 FAQ）」「Bug 先复现再修复，不可复现仅特别恶性 P0 才做防御性加固」规范。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`assets/btn-download.png`、`README.md`、`README.ja.md`、`CHANGELOG.md`：升版 `v1.2.2`（`build 6`）、刷新下载按钮与中/日文双语折叠 FAQ。
- `Sources/main.swift`：新增单句 `AppDelegate.privacyApprovalNoticeDetails()`（未改动任何提权或高危执行路径）。
- `Tests/LaunchpadTests.swift`：新增中/日双语单段紧凑高度（`<= 80px`、无换行）回归断言。
- `AGENTS.md`、`Tools/loop/README.md` 及三条 T3 Code 定时任务配置。

### 原因与踩坑
- 严守「UI 与文案防臃肿红线」：软件弹窗只做精准短句替换、不往界面堆补丁段落或免责长句，把完整 4 步排障与时区说明全部沉淀到 README 折叠 FAQ。
- 开源走红后社媒与 Issue 涌入大量个人拍脑袋的功能建议与无复现环境的零散异常，把「不听建议只收反馈 + UI 防臃肿 + 先复现再修」固化进 `AGENTS.md` 与三条 Loop 提示词，能从源头守住产品极简品味与代码洁癖。

### 验证方式
- `bash Tools/package.sh`（`v1.2.2` 正式打包）：`plutil -lint Info.plist` OK，0 警告通过，20/20 `CompanionCore` 与 Swift↔JS 逐字节一致性单测、Launchpad UI 单段紧凑回归单测、Universal 2（`x86_64` + `arm64`）编译、严格 Ad-hoc 验签、`hdiutil verify` DMG 完整性校验及 GitHub Release `v1.2.2` 3 份附件（`.dmg`/`.zip`/`SHA256.txt`）上传核对全部通过。

## [v1.2.1] - 2026-12-18

### 更新内容
- **正式发布 `v1.2.1`（build `5`，Universal 2 DMG + ZIP + SHA-256，聚焦移除首屏弹窗与日区/双语 P0+P1+P2 加固）**：
  - 升级版本号至 `v1.2.1`（`CFBundleVersion=5`），同步刷新 `README.md`、`README.ja.md`、首页蓝底下载按钮图（`assets/btn-download.png`）与内置版本号常量（`Sources/NetworkProber.swift`）。
- **修复日区与双语环境的 P0/P1 严重缺陷并完成高 ROI 体验优化（[#7](https://github.com/yushu-ing/MacOverseas/pull/7)，Gemini 4 Neon × Claude Opus 5.5 联合审计）**：
  - **P0 修复（`@rg=` / `@sd=` 切地区假成功死循环）**：`BuiltInLocaleHelper.targetLocale` 写入目标地区时自动剥离 ICU 地区覆盖修饰符（`rg=` / `sd=`，保留 `calendar=japanese` 等用户习惯），写入后复读 `Locale.region` 校验真伪；「安全回退」卡片新增**免密码「仅还原系统地区」**按钮。
  - **P1 修复（系统语言优先级错位）**：`AppLanguageManager.resolve` 改为按优先级扫描完整 `Locale.preferredLanguages`，让 `["en-US", "ja-JP"]` 正确匹配日语界面（与 macOS 菜单栏 `.lproj` 一致），同时保证 `["zh-Hant-TW", "ja-JP"]` / `["yue-Hant-HK", "ja-JP"]` 保持中文界面不误跳日语。
  - **P1 修复（日本等海外直连隐私脱敏红线）**：`ProxyCleanlinessEvaluator` 与脱敏诊断报告在非代理本地直连场景（如日本家宽直连、匹配物理 `countrydWiFi` 或无代理客户端直连）下同样隐藏真实居住城市、宽带运营商、ASN 与 IP，杜绝脱敏报告暴露海外家庭网络隐私（同时不误伤国内软路由透明网关代理调试）。
  - **P1 修复（日本本地用户零 `sudo` 分流）**：非大陆本地环境（`pep/gcc ≠ CN` 且无 CN Wi-Fi 信号）在 `countryd` 未生成或为空时，Apple News / 聚焦天气直接走免密码切地区、`ai.step3` 自动放行，不再误导日本用户 `sudo` 伪装定位到美国。
  - **P2 体验打磨**：修复中/日热切后已缓存探针与 CDN 节点名中日混杂（且不重置 `lastChecked`）；`rules.json` 与 `ProxyRuleGenerator` 新增日语规则注释（简体中文与 `docs/engine.js` 继续保持逐字节一致）；修复日本酒店/热点慢速直连误报 Apple CDN 慢速代理；Apple News 补充非阻断式 News+ 订阅账号地区提示；`evaluateAppleIntelligence` 尊重 `DEVICE_LANGUAGE == 2` 拦截（覆盖 macOS 15.1 `en-JP`/`en-GB`）；`Info.plist` 补齐 `LSHasLocalizedDisplayName` 并优化 `README.ja.md` Gatekeeper 复制提示；日语模式下「Web ガイド」直达 `README.ja.md`、问题反馈优先展示 GitHub → X DM、Web AI 优先排序 ChatGPT/Claude/Gemini，并将「純正海外モデル」等中国中心表述打磨为自然日语。
- **移除首次启动的阻塞式 Star 引导弹窗（响应 Issue #5，[#6](https://github.com/yushu-ing/MacOverseas/pull/6)）**：
  - 首次打开 App 不再弹出「欢迎使用 · 先测一下 GitHub / 打开 GitHub 验网并点 Star」阻塞弹窗，启动即零遮挡直达 8 大场景体检启动台并静默完成后台网络检测。
  - 保留「Apple 智能解锁成功（`aiUnlocked`）」与「8 大场景全解锁（`allUnlocked`）」两次里程碑轻量致谢弹窗，以及顶栏「给作者鼓励」和菜单项常驻手动入口。

### 修改内容
- `Sources/BuiltInEngines.swift`：`BuiltInLocaleHelper.targetLocale` 剥离 `rg`/`sd` 修饰符；`switchRegion` 增加写入后复读校验 `verified`；新增 `hasBackedUpLocale` / `backedUpLocaleDisplay`（零提权逻辑改动）。
- `Sources/Localization.swift`：`AppLanguageManager.resolve` 按优先级遍历完整偏好语言列表。
- `Sources/CompanionCore.swift`、`Sources/NetworkProber.swift`、`rules.json`、`Tools/sync-rules.py`、`Sources/GeneratedRules.swift`、`docs/rules.generated.js`：扩展本地直连脱敏规则、`isLikelyNonChinaLocalEnvironment`、`ProbeOutcome`/`AppleCDNRouteStatus` 动态双向本地化、`allowSlowProxyHeuristic` 防直连误报、`localizedWebGuideURL`、`ProxyRuleGenerator` 日语注释、Apple News+ 轻提示、`isGreymatterDeviceLanguageBlocked` 及日语文案润色。
- `Sources/LaunchpadLogic.swift`、`Sources/main.swift`、`Sources/AIHandoff.swift`、`Info.plist`、`README.ja.md`、`AGENTS.md`：非 CN 零 `sudo` 路由、安全回退免密码还原地区按钮、切地区校验反馈、日语反馈渠道与 Web AI 排序、`LSHasLocalizedDisplayName` 与规范同步。
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`：新增第 20 项 `CompanionCore` 单测与多项 Launchpad UI/引擎回归单测，全覆盖上述 P0/P1/P2 修复。
- `Sources/LaunchpadLogic.swift`：从 `StarPromptContext` 移除 `.onboardingNetworkCheck`，从 `StarPromptFlags` 与 `StarPromptCoordinator` 移除 `seenOnboarding` / `shouldShowOnboarding`。
- `Sources/main.swift`：移除 `applicationDidFinishLaunching` 首次启动弹窗调用、`seenOnboardingStarKey`、`refreshAll(preserveOverlay:)` 冗余参数及 `showStarSupportModal` 中的首次引导分支，启动直接执行 `refreshAll()` 与后台 `probeGitHubConnectivity()`。
- `Tests/LaunchpadTests.swift`：移除首次引导弹窗测试，新增首屏零弹窗阻塞断言与 `.allUnlocked` / `.manualSupport` GitHub 连通徽章回归验证。

### 原因与踩坑
- 实测发现 macOS 14+ 只要显示语言与地区不同就会写入 `en_US@rg=jpzzzz` / `en_US@rg=cnzzzz`，Foundation `Locale.region` 优先认 `@rg=` 导致原样拼接修饰符后假成功死循环；同时单测及时拦截了 `Bundle.preferredLocalizations(from: ["zh-Hans", "ja"], forPreferences: ["zh-Hant-TW", "ja-JP"])` 会跳过繁体直接跳去日语的坑，改为显式优先级遍历彻底兼顾港台与日区用户。
- 响应 GitHub Issue #5 用户真实反馈：软件涉及系统提权与 `kext`，首次打开尚未交付任何体检价值就先用阻塞弹窗求 Star 容易引起反感；移除首屏拦截、改为仅在真正完成功能解锁后再轻量致谢，既符合开源工具克制审美，也避免无谓消耗用户信任。

### 验证方式
- `bash Tools/package.sh`（`v1.2.1` 正式打包）：`plutil -lint Info.plist` OK，0 警告通过，20/20 `CompanionCore` 与 Swift↔JS 逐字节一致性单测、Launchpad UI 全套单测（含首屏零弹窗、`@rg=` 剥离、日本直连脱敏、空 `countryd` 零 `sudo` 切地区、热切双向本地化、日语反馈/AI 排序与免密码地区还原）、Universal 2（`x86_64` + `arm64`）编译、严格 Ad-hoc 验签、`hdiutil verify` DMG 完整性校验（VALID）及 GitHub Release `v1.2.1` 3 份附件（`.dmg`/`.zip`/`SHA256.txt`）上传核对全部通过。

## [v1.2.0] - 2026-12-18

### 更新内容
- **正式发布 `v1.2.0`（build `4`，Universal 2 DMG + ZIP + SHA-256，聚合全套原生日语、顶栏「中/日」一键切换、跨区定位整理与 Issue #1 / #2 修复）**：
  - 升级版本号至 `v1.2.0`（`CFBundleVersion=4`），同步刷新 `README.md`、`README.ja.md`、首页蓝底下载按钮图（`assets/btn-download.png`）、中/日双语主界面头图（`assets/preview-home.png`、`assets/preview-home-ja.png`）与内置版本号常量（`Sources/NetworkProber.swift`）。
- **全套原生日语支持 + 顶栏独立「中/日」一键语言切换胶囊**：
  - 新增纯 Foundation 轻量多语言引擎（`Sources/Localization.swift`）及 `zh-Hans.lproj` / `ja.lproj` Bundle 本地化声明，默认自动跟随 macOS 系统语言（日语系统自动显示日本語）。
  - 在主窗口顶栏「给作者鼓励」与「更多 (`…`)」之间新增独立原生 Liquid Glass **「中/日」** 胶囊按钮（带 `globe` 地球图标）：**左键单击即刻免重启热切简体中文 ↔ 日本語** 并弹出 HUD 反馈，**右键单击**弹出完整三项语言菜单（跟随系统 / 简体中文 / 日本語），原「更多 (`…`)」与菜单栏「操作」入口同步保留。
  - 主窗口宽度由 `632×396` 微扩至 `700×396`，对称重排 6 枚顶栏胶囊（统一 `6px` 间距、左侧 `88px` 红绿灯安全区、右侧 `14px` 留白，纯净度胶囊放宽至 `150px` 保障 `纯净度 100 · 极纯净` 零截断）与 8 枚功能瓷砖（`28px` 左右对称边距、单砖宽 `152px`）。
  - 全量完成主启动台、8 枚功能瓷砖、顶栏 6 枚液态玻璃胶囊、网络纯净度 6 维体检弹窗、Apple CDN 提速弹窗、安全回退弹窗、恢复模式引导、MacGPS 联动卡片、四渠道问题反馈弹窗、Star 引导弹窗、关于弹窗、脱敏体检报告与全部多 AI 接管提示词的自然地道日语本地化；保持 `ProxyRuleGenerator` 规则输出与 `docs/engine.js` 逐字节一致。
  - 修复 `ScenarioEvaluator` 中 Apple 智能语言检测把非英文语言（如 `ja-JP`）硬编码显示为「中文」的问题，原生准确识别 macOS 15.4+ 日语/中文资格及 macOS 15.1–15.3 门禁提示。
- **项目主页、关于弹窗与文档定位统一整理**：
  - 新增完整日文项目主页 [`README.ja.md`](README.ja.md)，在 [`README.md`](README.md) 顶部添加「简体中文 · 日本語」切换入口与多语言徽章。
  - 统一将中/日主页、GitHub 仓库简介、App 内「关于」弹窗与 `AGENTS.md` 定位由「专为中国大陆」调整为面向多地区用户的「原生 macOS 跨区 Apple 生态体检与解锁启动台」。
  - 在中/日主页首屏、8 大场景表与上手步骤显式注明 **Siri AI / Apple 智能与 ChatGPT 扩展仅支持 Apple Silicon（M 系列），Intel 芯片无法解锁、仅支持其余 6 项免 SIP 外区功能**。
- **修复 Issue #1（[#3](https://github.com/yushu-ing/MacOverseas/pull/3)）：旧方案 `eligibility.plist` `uchg` 只读锁自动检测与一键解锁刷新（中/日双语）**：
  - 零 `sudo` 只读体检新增 `LocalSystemInspector.inspectEligibilityLockedFiles()`，使用 `lstat` 仅检测官方 6 个固定资格文件路径（拒绝符号链接）的 `uchg` / `schg` 锁并输出至脱敏体检报告 `EligibilityLocks`。
  - 在 `Vendor/enableMacosAI/install.sh` 新增严格白名单 `unlock-refresh` 子命令，在启动台 `ai.step1` 与刷新撞锁弹窗中提供「一键解锁旧锁并刷新资格」与可复制终端解锁命令（清晰区分 `uchg` 与受 SIP 保护的 `schg`，无锁用户零 UI 干扰）。
- **修复 Issue #2（[#4](https://github.com/yushu-ing/MacOverseas/pull/4)）：外置硬盘启动 `EXTERNAL_BOOT_DRIVE` 中文/日文识别拦截与旧版 LaunchDaemon 状态兼容**：
  - `EligibilitySnapshot` 新增 `isExternalBootDriveBlocked`，将外置启动盘场景下的 Apple 智能与 ChatGPT 扩展直接标为「暂不支持」并明示系 Apple 官方策略限制（与 kext 无关、需从内置硬盘启动，Apple News/地图等仍免 SIP 可用），彻底避免反复无效点刷新。
  - `install.sh status` 兼容识别旧版 `/usr/local/bin/region-kext-load.sh` LaunchDaemon 路径（改黄字迁移提示，不再误报红字缺失），`do_refresh` 未达 `GREYMATTER=4` 时直接透出 `= 2` 拦截项供 `RegionSpoofParser` 精准解释。
- **升级 Loop 通知脚本支持飞书邮箱 SMTP 后台直发（`mode="smtp"`）**：在 `Tools/loop/notify_feishu.py` 新增标准 `smtplib` SSL/STARTTLS 邮件直发能力（默认适配飞书邮箱 `smtp.feishu.cn:465`，自动生成 `text/plain` + 苹果清爽风格 HTML 双版本邮件），并保留飞书 Webhook、`feishu-mcp` 与本地降级队列兼容；同步更新 `Tools/loop/README.md` 与 `AGENTS.md` 通知口径，邮箱凭据严格以 `0600` 权限存放在仓库外本机私有目录 `~/.yushu/macoverseas-loop/`。

### 修改内容
- `Info.plist`、`Sources/NetworkProber.swift`、`assets/btn-download.png`、`assets/preview-home.png`、`assets/preview-home-ja.png`（新增）、`README.md`、`README.ja.md`、`AGENTS.md`、`.agent/LESSONS.md`、`CHANGELOG.md`：统一升版至 `v1.2.0`（build `4`）、刷新双语主页头图与定位说明、更新窗体基准与错题本 `L-002`。
- `Sources/Localization.swift`（新增）、`Resources/zh-Hans.lproj/InfoPlist.strings`（新增）、`Resources/ja.lproj/InfoPlist.strings`（新增）、`build.sh`：多语言状态管理、系统语言跟随与热切换、`CFBundleLocalizations` 声明及 `.lproj` 打包接入。
- `Sources/CompanionCore.swift`、`Sources/NetworkProber.swift`、`Sources/BuiltInEngines.swift`、`Sources/AIHandoff.swift`、`Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/main.swift`：全量日语 UI/文案/提示词本地化、顶栏「中/日」一键切换胶囊与右键菜单、`700×396` 对称布局、关于弹窗跨区文案同步、`ja-JP` Apple 智能检测修复，以及 PR #3（#1 `uchg` 锁解锁刷新）与 PR #4（#2 `EXTERNAL_BOOT_DRIVE` 识别与旧 LaunchDaemon 兼容）。
- `Vendor/enableMacosAI/install.sh`：新增受控白名单 `unlock-refresh` 子命令、兼容旧版 `/usr/local/bin` LaunchDaemon 状态识别并直接输出 `= 2` 拦截项。
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`：补齐 19 项核心单测（日语解析/`ja-JP` 资格、`uchg` 锁与 `EXTERNAL_BOOT_DRIVE` 双语回归）及 UI 单测（顶栏「中/日」一键双向点击热切、右键 3 项菜单、中/日双语 6 胶囊零重叠与像素级零截断校验、日语弹窗回归）。
- `Tools/loop/notify_feishu.py`、`Tools/loop/README.md`：新增 `mode="smtp"` 飞书邮箱 SMTP 后台直发与自动降级本地队列。

### 原因与踩坑
- 此前 `632px` 顶栏 5 枚胶囊净宽已达 `489px`，直接塞入第 6 枚「中/日」胶囊会挤压间距并触发截断；将主窗体微扩至 `700×396` 后，6 枚顶栏胶囊与下方 4×2 瓷砖网格同步实现左右对称留白与零截断，且老用户持久化窗体尺寸会在启动时自动迁移纠偏（同步记录至 `.agent/LESSONS.md` `L-002`）。
- 离线渲染中/日文界面截图核验时，提前捕获并修复了多处日语排版截断与语义重复，并将 `AIAssistantCatalog` 改为计算属性以支持免重启热切全部 AI 入口文案。
- 维护者确认采用飞书邮箱接收 Loop 通知；直连 `smtp.feishu.cn:465`（SSL）在后台定时任务中稳定无浏览器抢焦干扰。

### 验证方式
- `bash Tools/package.sh`（`v1.2.0` build `4` 正式打包）：0 警告通过，19/19 `CompanionCore` 与 Swift↔JS 逐字节一致性单测、Launchpad UI 顶栏「中/日」一键热切/右键菜单/双语 6 胶囊零重叠零截断/SHA-256 回归测试、Universal 2（`x86_64` + `arm64`）编译、严格 Ad-hoc 验签、`plutil -lint`、`hdiutil verify` DMG 完整性校验及 GitHub Release `v1.2.0` 3 份附件（`.dmg`/`.zip`/`SHA256.txt`）上传核对全部通过；中/日文主界面头图人工逐像素核验无误。
- `python3 -m py_compile Tools/loop/notify_feishu.py` 与 `python3 Tools/loop/notify_feishu.py --test` 经 `smtp.feishu.cn:465` 实发测试邮件通过，本机私有配置文件权限核验为 `0600`、未被 Git 追踪。

## [Unreleased] - 2026-12-17

### 更新内容
- **暂时下架 GitHub 主页的微信公众号教程入口卡片与文章外链**：因对应公众号教程文章已删除，已从 `README.md` 顶部、快捷导航与「怎么用」章节移除全部失效外链及 `assets/card-tutorial.png`，待后续补发新教程链接后再恢复挂入。
- **搭建对标 Magpie 的「3 条半自动维护 Loop + 3 项底座」工程基础设施**：在仓库新增 `AGENTS.md`（沉淀原生 Liquid Glass 极简审美、8 大场景边界、提权/SHA-256/脱敏安全红线、初期保守半自动禁令与三振升规规则）、`.agent/LESSONS.md`（技术错题本与 3 天不同日期复发自动升规机制）及 `Tools/loop/` 零 Token 增量采集与通知脚本（GitHub Issues/PR + 人工投喂箱增量检查、X `@xiaoyuboi` 主题帖回复与抗 429 单次合并搜索采集、飞书卡片/本地队列双模式通知）。
- **GitHub 主页首屏新增微信公众号保姆级教程入口卡片（`assets/card-tutorial.png`）**：针对小红书等不方便放外链的平台引流场景，在顶部下载按钮正下方放置高辨识度珠光液态玻璃教程卡片（由 GPT-6.3 Astra Ultra 设计，1728×474 @3x 透明圆角），点击直达微信公众号「小宇黑科技」文章《免费开源！国行 Mac 限制功能一键全开：Siri AI 接入 ChatGPT 保姆级教程》，并同步在顶栏快捷导航与「怎么用」开头补充直达链接。
- **App 图标定稿换新为 `01-Opal`（珠光白液态玻璃解锁图标）**：采用珠光白连续曲率 squircle 底 + 透明玻璃渐变虹彩解锁锁头，精准契合「外区生态解锁 + Apple Intelligence 光晕 + 原生 Liquid Glass」主题；同步更新 GitHub 主页 README 图标（`assets/icon.png`）、`AppIcon.icns`、`Tools/AppIcon.svg`、`Tools/AppIcon-1024.png`、`docs/favicon.svg`、`docs/apple-touch-icon.png`，并重新编译打包替换 `v1.1.0` Release 中的 `.dmg` / `.zip` / `SHA256.txt`。
- **新增标准 macOS `.dmg` 镜像安装包（DMG + ZIP 双发），并将 README 顶部一键下载按钮直连 `.dmg`**：升级 `Tools/package.sh` 在单次构建中同时产出 `MacOverseas-1.1.0-macOS-Universal.dmg`（内置 `Applications` 快捷方式、卷图标与 Finder 拖放窗口布局）、`MacOverseas-1.1.0-macOS-Universal.zip` 与合并 `MacOverseas-1.1.0-SHA256.txt`；同步上传至 `v1.1.0` Release，将 README 顶部主视觉蓝色按钮直指 `MacOverseas-1.1.0-macOS-Universal.dmg` 并在导航栏保留「全部版本 / ZIP」入口。
- **正式发布 GitHub Release `v1.1.0`（含 Universal 2 发行包与 SHA-256 校验文件）**：在 `yushu-ing/MacOverseas` 发布首个 `v1.1.0`（`Latest`）Release，修复点击 README 顶部「下载最新版本」按钮跳转 `/releases` 时提示「There aren't any releases here」的问题；私有仓库本身完整支持 Release，因此保持仓库 `Private` 未提前对外公开。
- **App 图标全面换新为「跨洋定位」简洁科技风（暂定版）**：深夜蓝 `#0D1B32` 渐变 squircle 底 + 海洋蓝 `#1198FF` / 薄荷绿 `#3BE0B8` 亚太地球 + 白色圆角定位箭头指向海外，直接呼应顶栏 MacGPS 定位与「外区/海外」语义，与 App 内部深色 Liquid Glass + 系统蓝界面风格统一。
- 同步替换 GitHub 主页 README 图标（`assets/icon.png`）、`docs/favicon.svg` 与 `docs/apple-touch-icon.png`。

### 修改内容
- `AGENTS.md`（新增）：产品品味、共享规则与高危提权安全红线、外部 PR 实测门禁、初期半自动放权边界与三振升规永久门禁章节。
- `.agent/LESSONS.md`（新增）：仓库级技术错题本，预录 4 条真实历史与运维踩坑观察项（`L-001`～`L-004`）。
- `Tools/loop/fetch_github_delta.py`、`Tools/loop/fetch_x_delta.py`、`Tools/loop/notify_feishu.py`、`Tools/loop/README.md`（新增）：零 Token 增量采集（`check`/`ack` 双阶段幂等提交）、防 X 429 限流保护与飞书通知/本地队列脚本；所有运行期游标、草稿、飞书配置与黑名单均隔离存放于本机 `~/.yushu/macoverseas-loop/`，绝不入公开仓库。
- `.gitignore`：补充忽略 `*.dmg` 与 `.loop-state/`。
- GitHub Release `yushu-ing/MacOverseas` tag `v1.1.0`（指向 `732e00d`，附件 `MacOverseas-1.1.0-macOS-Universal.dmg`、`MacOverseas-1.1.0-macOS-Universal.zip`、`MacOverseas-1.1.0-SHA256.txt`）。
- `Tools/package.sh`：升级为单次构建同步产出 Universal 2 `.dmg`（含 `/Applications` 符号链接、卷图标与 Finder 拖放布局，无 GUI 时自动降级）、`.zip` 及合并 `SHA256.txt`。
- `README.md`：顶部主下载按钮直连 `MacOverseas-1.1.0-macOS-Universal.dmg`，快捷导航新增「全部版本 / ZIP」入口，同步更新「怎么用」与源码校验命令。
- `Tools/AppIcon.svg`：替换为新图标手写矢量源文件（渐变 + 模糊滤镜，复用原连续曲率 squircle 路径 100～924）。
- `Tools/AppIcon-1024.png`（新增）：SVG 的 1024×1024 透明主栅格。
- `Tools/make-icon.swift`：由「CoreGraphics 硬编码绘制橙色开关」改为「读取 `AppIcon-1024.png` 高质量缩放出全部 iconset 尺寸并 `iconutil` 打包」，`build.sh` 缺失 `AppIcon.icns` 时不会再生成旧图标。
- `AppIcon.icns`、`assets/icon.png`、`docs/favicon.svg`、`docs/apple-touch-icon.png`、`CHANGELOG.md`。

### 原因与踩坑
- 软件公开开源后预计将持续涌入 GitHub Issue/PR 与 X 社区反馈，建立半自动巡检底座与安全红线可避免 AI 自动改动破坏提权校验或无脑合入未测试 PR；公开仓库与本机私有状态目录物理隔离可彻底杜绝飞书配置、黑名单用户名等敏感运行态误提交。
- 实测发现 `opencli twitter search` 短时间连续请求会立刻触发 X 的 HTTP 429 限流（冷却 15～30 分钟），因此在 `fetch_x_delta.py` 中收敛为「优先拉取 `@xiaoyuboi` 主题帖回复 + 单轮至多 1 次合并搜索 + 35 分钟 429 自动冷却」并记入错题本 `L-004`；同时修正了 `parse_manual_inbox` 误匹配多行 HTML 注释内 `- [ ]` 示例行的问题。
- 此前仓库虽已将 README 按钮指向 `/releases` 并写明 `v1.1.0`，但尚未执行 `Tools/package.sh` 与 `gh release create`，导致点击下载入口时出现空 Release 页。
- GitHub 私有仓库无需转为公开即可创建与下载 Release（仓库成员可直接访问）；待图标定稿与准备对外发布时再切换 Public 即可自动公开已有 Release。
- 老板反馈旧橙色开关图标「和 App 里面不是一个风格、看不出什么意思、不太好看」；新图标由 ChatGPT Astra（Ultra）出 6 款提案后选定第 04 款，后续仍可能在备选中再调整。
- 新 SVG 使用 `feGaussianBlur` 等滤镜，CoreGraphics / NSImage 无法可靠还原，因此仓库同时保留 SVG 源文件与 1024 主 PNG，打包脚本只依赖 PNG，避免引入 `rsvg-convert` 等额外依赖。

### 验证方式
- `python3 -m py_compile Tools/loop/*.py` 语法编译通过；实跑 `fetch_github_delta.py check/ack` 验证注释示例不误触发且游标落盘正常；实跑 `fetch_x_delta.py check --skip-search` 成功拉取 `@xiaoyuboi` 两条 MacOverseas 主题帖 41 条真实回复并输出 Stage 0 信号分类；实测 `notify_feishu.py` 未配置时无报错降级写入本地队列；全量运行 `bash build.sh /tmp/MacOverseas-loop-verify.app` 16 项核心/Swift↔JS 单测、UI/安全引擎单测及 Universal 2 严签全部通过。
- `bash Tools/package.sh` 完整通过 16 项核心与 Swift↔JS 一致性单测、UI/安全引擎单测、Universal 2 编译及 Ad-hoc 验签，产出 `.dmg` 与 `.zip` 双包；`hdiutil verify` 校验 DMG 完整性通过，只读挂载后核验 `.DS_Store`、`Applications -> /Applications`、`codesign --verify --deep --strict --all-architectures` 与 `lipo -info`（`x86_64 arm64`）全部通过。
- `gh release view v1.1.0 -R yushu-ing/MacOverseas` 核对 `Latest` 标签及 3 份附件（`.dmg` / `.zip` / `SHA256.txt`）上传与校验值一致。
- `swift Tools/make-icon.swift AppIcon.icns` 生成成功，`iconutil -c iconset` 解包核对 16～1024 全部 10 个尺寸均带透明通道；人工查看 256 / 32 像素渲染清晰无破图。
- `bash build.sh <临时目录>` 完整编译、测试、签名验签通过，产物 `Contents/Resources/AppIcon.icns` 与仓库文件逐字节一致。

## [Unreleased] - 2026-12-16

### 更新内容
- **原生 App 主界面顶栏与菜单新增「问题反馈」选项及四渠道分级引导弹窗（快捷键 `⌘/`）**：
  - 顶栏新增「问题反馈」液态玻璃胶囊（同步接入「更多」菜单与顶部「操作」菜单栏），窗口微调至 `632×396`（老用户升级自动纠正已存窗体尺寸），为红绿灯与 5 枚顶栏胶囊提供充裕留白且彻底消除「纯净度 100 · 极纯净」截断。
  - 弹窗严格按优先级呈现 4 个反馈渠道：① **首选推荐：GitHub 提交 Issue**（直达 `yushu-ing/MacOverseas/issues/new`，并配套一键「复制脱敏体检报告」）；② **推荐：QQ 频道「小宇黑科技」**（内置裁切后的高清 1:1 二维码 + 一键复制频道号 `XiaoyuBoi001`）；③ **微信公众号**（内置高清二维码，微信扫码关注留言反馈）；④ **X 私信**（`@xiaoyuboi` / `https://x.com/xiaoyuboi`，支持一键打开与复制链接）。两张二维码均采用纯白底圆角瓷砖确保深浅色模式皆可顺畅扫码，并支持点击放大至 `220×220` 大图扫码模式。
- **升级 GitHub 主页顶部「下载最新版本」为主视觉蓝色大按钮（`assets/btn-download.png`）**：将原文本链接替换为 @3x 透明圆角液态玻璃质感主按钮（内置 `v1.1.0 · Universal 2` 胶囊标签），与次级锚点导航分离，一眼定位下载入口。
- **GitHub 项目主页开头新增「问题反馈与交流」三栏入口（公众号 / QQ 频道优先推荐 / X & Issues）**：
  - 顶部徽章栏与快捷导航同步接入 X（`@xiaoyuboi`）与「问题反馈」锚点，Hero 下方开头处以对称三栏卡片并排展示微信公众号二维码、QQ 频道（小宇黑科技 `XiaoyuBoi001`，标注优先推荐）二维码及 X / GitHub Issues 直达按钮。
  - 将两张二维码统一裁切对齐为 512×512 等留白无损 PNG（`assets/qr-wechat.png`、`assets/qr-qq-channel.png`），并通过 Apple Vision 条码识别校验确保扫码准确。
- **精修 GitHub 项目主页（`README.md`），聚焦原生 App 与仓库直达**：
  - 顶部新增居中 Hero 展示区（原生 App 图标、定位标语、平台/版本/许可徽章、快捷锚点导航与「全部已就绪」实机主界面大图），与配套项目 `MacGPS` 保持一致的清爽苹果原生审美。
  - 新增「界面一览」三栏实机画廊（网络纯净度 6 维体检、安全回退与升级准备、顶栏 MacGPS 联动）及醒目 `> [!IMPORTANT]` Gatekeeper 首次放行卡片，同时将权限边界、隐私说明与源码构建整理为按需展开折叠区，主视觉更克制易读。
  - 移除 README 与仓库简介中对独立自建网站（GitHub Pages 网页指南）的依赖与入口引导，全部收敛至 GitHub 项目主页与 Releases。

### 修改内容
- `Resources/qr-qq-channel.png`、`Resources/qr-wechat-mp.jpg`、`build.sh`、`Sources/CompanionCore.swift`、`Sources/LaunchpadViews.swift`、`Sources/main.swift`、`Tests/LaunchpadTests.swift`：内置打包两张反馈二维码（`Contents/Resources/`），新增反馈常量、`FeedbackAssetLoader` / `FeedbackCardView` / `FeedbackQRButton` 组件、顶栏与菜单「问题反馈」入口、四渠道分级弹窗、二维码放大弹窗及自动化回归测试。
- `README.md`、`assets/icon.png`、`assets/btn-download.png`、`assets/preview-home.png`、`assets/preview-purity.png`、`assets/preview-rollback.png`、`assets/preview-macgps.png`、`assets/qr-wechat.png`、`assets/qr-qq-channel.png`、`CHANGELOG.md`。

### 原因与踩坑
- `LaunchActionButton` 使用单色 `paletteColors` 渲染 SF Symbol 时，带镂空的 `.fill` 图标（如 `arrow.up.right.square.fill`）在主色按钮上会被整块填白，改用线性轮廓图标 `arrow.up.right.square` 保持锐利清晰；同时深色模式下二维码外层保持纯白静区底框以保障手机相机瞬时识别。
- 无需额外维护独立网页指南，直接把 GitHub 项目主页装修到位即可承接说明与下载入口；保留仓库内 `docs/` 规则脚本不动，确保 `build.sh` 与 Swift↔JS 一致性单测继续零回归通过。

### 验证方式
- `bash build.sh` 0 警告编译通过，新增二维码 `CIDetectorTypeQRCode` 真解码校验、顶栏 5 枚胶囊防重叠校验、四渠道按钮/脱敏报告复制/频道号复制/X 链接复制与二维码放大返回测试全部通过；离线渲染浅色/深色主界面与反馈弹窗截图人工核验无误，已同步安装至 `/Applications/Mac外区伴侣.app` 并通过 `codesign --verify --deep --strict --all-architectures` 验签。
- 核对 `README.md` 全部本地图片相对路径（`assets/*.png`）均存在且已完成脱敏（无真实 IP/隐私信息），确认 README 零 `github.io` 外链残留，并推送 GitHub 后在真实仓库页验证渲染效果。

## [1.1.0] - 2026-12-16

### 更新内容
- **全套原生 Liquid Glass 丝滑加载与过渡动效升级（告别生硬弹出）**：
  - 统一 `GlassMotion` 原生物理动效引擎（居中 `CATransform3D` 变换不干扰 AppKit 锚点与命中测试，实时响应系统「减少动态效果」设置）：窗口启动轻柔淡入 + 8 宫格按 24ms 波浪依次落位（全程约 0.45s）；体检中瓷砖状态行、浅光晕、顶栏「网络体检中…」与状态胶囊轻缓呼吸；检测完成后按 26ms 波浪依次揭晓结果并平滑缩放状态胶囊宽度；弹窗切换共用底层暗幕防双层闪烁、居中弹簧入场 + 160ms 优雅退场（关闭瞬间即释放背景点击与键盘响应）；修复图标与弹窗缩放锚点偏左下角问题，优化按钮按压回弹与粘贴提示 HUD 滑入衔接。
- **v1.1.0 发版前安全与逻辑全面加固（联合审查 P0 / P1 全部清零）**：
  1. **提权边界与 `enableMacosAI` 供应链加固**：root `LaunchDaemon` 指向路径由用户可写目录 `/usr/local/bin/region-kext-load.sh` 迁至 root-only `/Library/Application Support/MacOverseas/region-kext-load.sh`（启动安装前验证父目录非 symlink 且属 `root`，并清理旧版路径）；`BuiltInRegionSpoofRunner` 放弃从 `/tmp` 做 `cp -R`，改为逐文件按原始字节拷贝 7 项白名单文件（含第 7 项 `RegionSpoof.kext/Contents/_CodeSignature/CodeResources` SHA-256 校验、拒绝 symlink、核验文件数精确为 7）；`osascript` 提权弹窗新增 `with prompt` 中文说明；按 Apache-2.0 第 4(b) 条在 `Vendor/enableMacosAI/NOTICE.txt` 补充改动声明。
  2. **macOS 系统版本 / Beta 门禁与诊断准确度修复**：修复 `isDaemonTrafficRouted` 在中国直连无代理环境下误报绿色通过的缺陷；新增 `osMajorVersion` / `osMinorVersion` / `osBuildVersion` / `isBetaOS` 识别，拦截 `< macOS 15.1`（Apple 智能）与 `< macOS 15.2`（ChatGPT 扩展），明确 macOS `15.1–15.3` 需 English (US)、`15.4+` 支持中文，强制核验 `GREYMATTER == 4` 防止假全绿，并在 Beta 系统显示徽章与升级前先回退提示；修复 Rosetta 下误判 Intel、IPv6 ULA TUN 假告警、`amfi_get_out_of_my_way=0` 误报与 `amfi=0x80` 漏检、大小写重复 HTTP 响应头崩溃、`docs/engine.js` 把 `Apple pep/gcc: unavailable` 误匹配为 `UN`、`NetworkProber` 容灾竞态及新增 `gs-loc.apple.com` 旧版 wloc MITM 探针。
  3. **Apple 模型下载 CDN 安全与代理规则防踩坑**：v1.1.0 彻底移除写死 `updates.cdn-apple.com` 到 `/etc/hosts` 的界面入口与底层提权写入代码（缩减提权面），改为主推永久无副作用的 `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` 直连规则与 AI 自动配置，同时保留旧版 hosts 标记检测与「一键还原临时 CDN 加速」；代理分组名清洗新增过滤 `# / ' / "` 并对 Clash YAML 规则行加单引号包裹，醒目提示把 `PROXY` 替换为订阅真实分组名；精准 `awk` token 过滤清理 `boot-args` 中的 `amfi_get_out_of_my_way` 与 `amfi=0x80`（避免 `xargs` 引号报错与相邻参数漏删，保留用户其他启动参数）；修复分流模式下 Apple 出口为 `CN` 但 Cloudflare 为 `US` 的误绿；地图缓存重置移至后台线程防卡顿；中国大陆直连出口自动隐藏城市、运营商与 ASN 保护隐私。
  4. **文档与网页指南诚实重构**：重写 `README.md`、`docs/index.html` 与 `docs/app.js`，移除不实的「全程免 sudo」表述，在最顶部补齐 macOS 15+ Gatekeeper 首次打开指南（`xattr -dr com.apple.quarantine`、SHA-256 核验与覆盖升级后辅助功能重勾提示）、管理员改动路径清单、Time Machine 备份与风险边界、网络外连与隐私披露。
- **主界面顶栏新增「MacGPS 定位」液态玻璃小胶囊与联动弹窗（快捷键 `⌘L`）**：
  - 与「纯净度」「给作者鼓励」统一 29px 胶囊视觉语言排布在顶栏，点击弹出 MacGPS 配套卡片：自动识别本机是否已装 MacGPS 与版本号，已安装时支持一键「打开 MacGPS 自由选点」与「给 MacGPS 点 Star」，未安装时提供「前往 GitHub 下载 MacGPS」或「先用内置一键切美区定位」，并支持一键复制 `chuupiAye/macgps` 项目链接；同时将原「给作者加 Star」顶栏胶囊收短为「给作者鼓励」（点过后显示「感谢鼓励」），优化顶栏留白。
- **新增三段式「GitHub 验网 + 解锁里程碑」有机点 Star 引导（全程免费用爱发电、零强制、防打扰）**：
  1. **首次启动「GitHub 连通性验网 + 顺手点 Star」引导**：应用首次打开时实时探测 `api.github.com/repos/yushu-ing/MacOverseas`（超时自动回退 `HEAD github.com`）展示毫秒级延迟与 Star 数，说明能顺畅访问 GitHub 是解锁外区功能的最低网络门槛；后台并行完成 8 项体检，可一键「打开 GitHub 验网并点 Star」或点「先直接体检，稍后再说」零门槛进入。
  2. **Apple 智能（Siri AI）完美解锁庆祝弹窗**：仅在真实完成从「未就绪 → 已可用」（支持跨 Mac 重启状态持久化）后触发一次，引导用爱发电点 Star 支持持续更新免费黑科技软件。
  3. **全功能大满贯解锁庆祝弹窗**：本机全部外区功能就绪时触发一次；若与 Siri AI 同时达成，仅弹出大满贯弹窗绝不连环打扰；一旦用户点过任意 Star 按钮，所有自动引导永久静默。
- 将应用内与文档中的项目仓库、点 Star 按钮、GitHub Star 数接口及网页指南地址全部更新为正式仓库 `https://github.com/yushu-ing/MacOverseas`（GitHub API：`https://api.github.com/repos/yushu-ing/MacOverseas`，GitHub Pages：`https://yushu-ing.github.io/MacOverseas/`）。

### 修改内容
- `Vendor/enableMacosAI/com.local.regionkext.plist`、`Vendor/enableMacosAI/install.sh`、`Vendor/enableMacosAI/NOTICE.txt`、`build.sh`、`Sources/BuiltInEngines.swift`：LaunchDaemon 路径迁至 root-only `/Library/Application Support/MacOverseas/`、7 文件白名单逐字节拷贝与 SHA-256 校验（含 `CodeResources`）、symlink 防护、`with prompt` 提权中文提示及 Apache-2.0 改动声明。
- `Sources/CompanionCore.swift`、`Sources/NetworkProber.swift`、`Sources/LaunchpadLogic.swift`、`Sources/main.swift`：修复 `isDaemonTrafficRouted` 直连误绿、macOS 15.1/15.2/15.4 版本与 Beta 识别、Rosetta/IPv6 ULA/AMFI `=0`/`0x80`/重复 HTTP Header、中国直连隐私脱敏、移除 `/etc/hosts` 写入入口并保留旧 hosts 一键还原、精准 `boot-args` 清理、异步重置地图缓存、顶栏「MacGPS 定位」与「给作者鼓励」胶囊及三段式 Star 引导。
- `docs/engine.js`、`docs/index.html`、`docs/app.js`、`README.md`：修复 `pep/gcc: unavailable` 正则、同步 YAML 分组清洗与单引号规则、重写发版文档与 Gatekeeper 首次打开引导。
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`：补齐全部 P0/P1 安全与回归测试（16/16 核心与 Swift↔JS 一致性单测 + 7 文件校验 + macOS 14/15.1/Beta/CDN/Star 全流程 UI 测试）。

### 原因与踩坑
- LaunchDaemon 若以 `root` 运行 `/usr/local/bin` 下的脚本，在 Intel Mac / Homebrew 环境下存在本地提权面；迁至 `/Library/Application Support/MacOverseas/` 并由安装脚本验证父目录属主与非 symlink，彻底消除该攻击面。
- 把临时解析的 `updates.cdn-apple.com` IP 写死进 `/etc/hosts` 在带电脑跨网/出国或卸载软件后会造成 macOS 系统更新异常，改为长期无副作用的代理直连规则并保留旧标记清理入口最稳妥。
- 仓库已正式托管至 `yushu-ing/MacOverseas`；保留 `CFBundleIdentifier`（`com.chuupiaye.macoverseas`）与配套 `MacGPS`（`chuupiAye/macgps`）不变，确保已存偏好与辅助功能授权兼容。

### 验证方式
- `bash -n` 校验全部内置脚本、`plutil -lint` 校验 plist、`node --check docs/engine.js docs/app.js`、全仓 0 源码 emoji 检查通过。
- `bash build.sh` 0 警告编译通过，16/16 `CompanionCore` 与 Swift↔JS 逐字节一致性单测及 Launchpad UI / 7 文件 SHA-256 校验全部通过；已安装至 `/Applications/Mac外区伴侣.app` 并通过 `codesign --verify --deep --strict --all-architectures` 验签启动。

## [Unreleased] - 2026-12-15

### 更新内容
- **新增「Apple 智能 / Siri 模型下载防卡 13%（Apple CDN 误走慢速代理检测与优化）」**：
  - **源头治本规则**：`rules.json` 新增顶部直连段 `DOMAIN-SUFFIX,cdn-apple.com,DIRECT`（支持规则级 `policy` 字段），并在 `mihomoFakeIPFilter` 追加 `+.cdn-apple.com`；同步 `Tools/sync-rules.py`、`GeneratedRules.swift`、`docs/rules.generated.js` 与 `docs/engine.js`，4 种客户端生成结果保持 Swift↔JS 逐字节一致；AI 提示词严格区分 `DIRECT` 静态 CDN 与海外代理规则，绝不把 `cdn-apple.com` 误导走代理。
  - **只读探针与下载现场检测**：`NetworkProber` 并行探测 `HEAD https://updates.cdn-apple.com/`，基于 `URLSessionTaskMetrics` 实测 TCP+TLS 握手耗时（规避根目录回源 MISS 干扰）+ 国内/海外 CDN 响应头 + Fake-IP DNS 判定，准确识别误走慢速代理（海外用户或 `< 350ms` 高速线路零误报）；`LocalSystemInspector` 免密码只读检测 `/System/Library/AssetsV2/downloadDir/` 活跃 `UAF_*` 下载及 `/etc/hosts` 临时加速标记（兼容 `# macoverseas-apple-cdn-speedup` 与 `# temp-apple-cdn-speedup`）。
  - **零臃肿 UI 融合 & 安全临时加速引擎**：保持 8 瓷砖启动台不变，将 Apple 模型 CDN 状态融入「网络纯净度」弹窗底部状态条、「Apple 智能」弹窗按需提示条（仅慢速/下载中/临时加速生效时出现）与「安全回退」一键还原；内置 `BuiltInAppleCDNSpeedupRunner`（不改默认网关、最多轮询 4 个主路由国内公网 IPv4 候选并先 `curl --resolve` 实测国内高速边缘才写 `/etc/hosts`、过滤组播/保留段与无尾换行保护、失败自动回滚路由、不杀 `mobileassetd` 防丢模型队列）。
- **新增「网络纯净度体检」功能（Liquid Glass 顶栏实时徽章 + 体检弹窗）**：
  - 并行探测 `my.ippure.com/v1/info`（主源，含 `fraudScore`、`isResidential`、`isBroadcast`、ASN/组织）并自带 `ipinfo.io/json` 自动容灾降级，复用 `chatgpt.com/cdn-cgi/trace` 解析 `loc/colo/warp` 与双出口 IP 一致性。
  - 严格隐私保护：原始完整 IP 仅在内存中完成分流比对后即刻脱敏为 `a.b.*.*` 并丢弃，任何界面展示、复制报告与 AI 提示词均绝不包含完整真实 IP。
  - 综合 6 大维度输出 `0～100` 纯净度评分与 4 档评级（`极纯净 / 较纯净 / 一般 / 偏低高风险`）：纯净度评分（含风险分）、住宅/机房类型、原生/广播属性、多出口一致性（防送中/防香港漂移）、隧道与 IPv6 防泄漏、Apple MITM 与 AI/PCC 连通性。
  - 启动台顶部栏常驻实时「纯净度」胶囊按钮（快捷键 `⌘K`），点击打开 6 格体检面板，支持「重新测速体检」「复制脱敏报告」与「让 AI 帮优化」；同时同步接入 `diagnosticReport` 与网页诊断器 `docs/engine.js`。
- **第二轮全仓深度 Bug 修复（8 组）**：
  1. 修复 `AppleTLSMITMInspector` 证书链 MITM 检测形同虚设的严重缺陷（原逻辑把叶证书 CN 混入白名单匹配，因 `*.apple.com` 必含 `apple` 导致永远检不出 Surge/Charles/mitmproxy/wloc 拦截）。
  2. 修复内置定位与恢复引擎（`BuiltInLocationRunner`）吞掉 helper 返回的 `country_error:` / `location_error:` 而误报绿色成功的隐患；`CountryCacheEngine` 改为先验证补丁再写原始备份。
  3. 修复 TUN 代理识别漏检 sing-box / SFM / FlClash 默认 `172.18.0.0/15` 网段，以及透明旁路由 + 本地 HTTP 代理共存时未利用 `pepGccDirect` 导致误报「未开 TUN」的问题。
  4. 修复 Apple 智能第 2 步未校验 `OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH` / `SIRI_LANGUAGE` 导致系统语言与 Siri 语言不一致时漏检；修复原生外版机型含 `amfi_get_out_of_my_way` 时误引导安装国行 `RegionSpoof.kext`；补齐 `evaluateSpotlightWeather` 的 `countrydPresent` 校验；为 `Apple News` 和 `聚焦与天气` 接入已有的免密码一键切美区地区（保中文）按钮。
  5. 修复 `BuiltInLocaleHelper.targetLocale` 误把 `zh_Hans_CN` / `zh_Hant_TW` 截断丢失脚本子标签的问题；`LocalSystemInspector` 改为 `CFPreferencesSynchronize` + `CFPreferencesCopyValue` 实时读取系统语言与地区，避免切换后读到旧缓存。
  6. 修复 `runReadOnlyCommand` 先 `waitUntilExit` 再读 stdout 的管道死锁风险并增加超时保护；修复 `NetworkProber` 超时取消竞态与 `URLSession` delegate 泄漏；代理客户端探测改为优先当前运行客户端、支持 `~/Applications` 与 `Clash Party / ClashX / SFM / Hiddify / v2rayN` 并记录真实路径。
  7. 修复 `showNotice` 固定 54px 高度导致长警告文案被截断、忙碌弹窗仍显示无效 `✕` 按钮、`LaunchActionButton` 长文案溢出胶囊边框、`FloatingPasteHUD` 淡出竞态、`refreshAll` 遗留 `recheckOnReturn`、PCC 冷却在时钟回拨时异常锁死，以及冷启动 Electron AI 自动粘贴等待过短问题。
  8. 修复网页诊断器 `docs/engine.js` 的 `combined=US,CN` 逗号截断正则漏洞，并补齐 `PCC/ChatGPT/IntlMaps/Siri/PrivateRelay` 的 `TIMEOUT/BLOCKED/FAIL` 识别。
- **第一轮实机误报修复（3 组）**：
  - 修复「Apple 智能」第 3 步（海外定位与 `countryd`）在国内 Wi-Fi 环境下反复提示未完成、重启也无法变绿的死循环问题。
  - 修复「国际版地图」网络探针因 Fastly/Varnish 对 `gspe19-ssl.ls.apple.com/` 根目录正常返回 `HTTP 403` 而误报受限的问题（新增 `gspe21-ssl.ls.apple.com` 并行探测与 CDN 响应头识别）。
  - 修复「私密代理」网络探针因直接请求 MASQUE 入口 `mask.icloud.com` 触发 `TLS Alert 40 (handshake_failure)` 导致永远报错的问题（改用标准 HTTPS 端点 `mask-api.icloud.com` 探测）。

### 修改内容
- `Sources/CompanionCore.swift`、`Sources/NetworkProber.swift`、`Sources/BuiltInEngines.swift`、`Sources/LaunchpadLogic.swift`、`Sources/LaunchpadViews.swift`、`Sources/AIHandoff.swift`、`Sources/main.swift`
- `Helper/LocationCore.swift`
- `docs/engine.js`
- `Tests/main.swift`、`Tests/LaunchpadTests.swift`

### 原因与踩坑
- 给 `/private/var/db/com.apple.countryd/countryCodeCache.plist` 加 `uchg` 锁只能防止磁盘缓存被改回 `CN`，无法阻止 `countryd` 每次开机后在内存扫描周边国内 Wi-Fi 802.11d `CN` 广播并经 XPC 写入 `eligibility_inputs.plist`（`OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION = 2`），但苹果 `GREYMATTER` 并不因此拦截（`answer = 4`）。
- macOS 下 `SecTrustCopyCertificateChain` 第 0 项为站点叶证书，对 `*.apple.com` 必然包含 `"apple"`，必须在 `SecTrustEvaluateWithError` 后剔除叶证书、仅校验签发 CA 链。
- `HelperCoordinator` 在部分失败（`country_error:` / `location_error:`）时退出码仍为 0，上层必须显式解析 `|` 分隔状态，绝不可在系统升级前把解锁失败误报为绿色「已恢复」。

### 验证方式
- `bash build.sh`：0 警告编译，13/13 `CompanionCore` 与 Swift↔JS 一致性单测 + Launchpad UI / 内置引擎 / SHA-256 校验测试全部通过，产出 Universal 2（`x86_64` + `arm64`）签名包。
- 本机实测运行探针与评估器，确认所有状态正常并已更新重开 `/Applications/Mac外区伴侣.app`。
