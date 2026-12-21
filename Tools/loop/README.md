# MacOverseas 自动化维护 Loop 工具链（v2 事件驱动 · 安全加固版）

参考 yetone（Magpie）的「3 条 Loop + 3 项底座」工作流，针对 `Mac解锁助手（MacOverseas）` 升级为 **真 0-Token 事件驱动 + 外部 PR 沙盒 CI 隔离 + 分级半自动（用户疑问即时回复，代码/PR/发版人工审批）** 架构。

## 1. 三条 Loop 分工与触发机制

| Loop | 触发方式 | 核心职责 | 安全与放权红线 |
|---|---|---|---|
| **Loop 1** | **GitHub Webhook 实时触发**（HMAC-SHA256 验签 + 45s 防抖合并 + 过滤维护者自评）+ 本机公众号 `WatchPaths` 自动桥接 + 每日 02:30 CST 兜底对账 | 巡检 GitHub Issues / PR / Release 回访与本机 QQ/公众号投喂箱；强制标注 `[内部·本机提交]` / `[内部·自己人]` / `[外部社区]`；明确疑问/排障求助直发 `gh issue comment` 并用 `ack --refresh` 消除自评回弹；外部 PR 只读审 diff + 查 GitHub Actions `build-and-test` 沙盒 CI | **严禁在宿主机对外部 Fork PR 执行 `bash build.sh`**；外部输入防 Prompt Injection；严禁关 Issue、合/评/关 PR、推 `main`（本地 `pre-push` 钩子 + GitHub 分支保护双重兜底） |
| **Loop 2** | **本机 `launchd` 每 2 小时 0-Token 门控**（仅在存在非吹水新候选或待发队列非空时通过 HMAC Webhook 唤醒模型） | 跟踪 `@xiaoyuboi` 主帖回复（`--limit 80`）+ 单次合并全站 X 搜索（含 `to:yushubot OR "@yushubot"` 追问）；轻模型初筛；消费持久化待发队列 `x-reply-queue.json`；明确疑问经 `x_reply_guard.py check` 硬校验后由 `@yushubot` 浏览器直回并 `record`（单轮 ≤2 条、间隔 ≥30s、超额自动入队不丢） | 严禁 `opencli twitter reply/post` 或非 `@yushubot` 账号；遇 `/account/access` / Cloudflare / 验证码立刻停手入队并邮件告警；读取 15 分钟内门控快照防双搜 429（`L-004`） |
| **Loop 3** | 每日北京时间 03:00 | 先跑确定性 `audit_repo.py --ci --local-ops --prune-worktrees`（核验 `rules.json` 零漂移、发版与按钮图一致性 `L-003`、安全红线、旧品牌名与 `TODO`、`LESSONS.md` 三振计数、自动清理干净且远端 `[gone]` 的历史 `loop/*` worktree 与分支、聚类高频 FAQ）；主干隔离跑 `build.sh`；每周日产出 FAQ 回流建议 | 外部 PR 同样不落宿主机执行；清理与三振升规均通过 Draft PR 提交；全绿无异常不发邮件打扰 |

## 2. 仓库公有文件 vs 本机私有状态目录

所有密钥、游标、队列、草稿与本机桥接脚本均存放在私有目录 `~/.yushu/macoverseas-loop/`（权限 `0600`），绝不进入公开仓库：

- **公开仓库（Git 版本控制）**：
  - `.github/workflows/ci.yml` — GitHub Actions `macos-26` 沙盒 CI（只读权限，验证外部 PR 的 `sync-rules`、`build.sh` 全量单测与 `audit_repo.py --ci`）
  - `AGENTS.md` — 产品品味、安全提权与外部 PR 防 RCE 红线、分级放权禁令与升规门禁
  - `.agent/LESSONS.md` — 技术错题本（3 个不同日期复发触发升规）
  - `Tools/loop/fetch_github_delta.py` — Loop 1 增量拉取脚本（`fcntl.flock` 文件锁、`snapshot_id` 强匹配 `ack --id --refresh`、自动写 `heartbeat/loop1.json`、全量分页评论/文件、PR Reviews、CI Check-Runs、自评防回弹）
  - `Tools/loop/fetch_x_delta.py` — Loop 2 增量采集 + 抗 429 + `flock` + `snapshot_id` 强匹配 + `@yushubot` 追问 + 待发队列与悬挂 `sending` 意图感应 + `heartbeat/loop2.json`
  - `Tools/loop/x_reply_guard.py` — `@yushubot` 统一护栏与两阶段幂等发件箱（`begin-send` / `pending-sends` / `record` / `queue-*`；精确 `t.co` 加权 280 字符、首月 6 条/日上限与 45～90s 随机抖动冷却、`flock`、防路径与密钥泄漏）
  - `Tools/loop/audit_repo.py` — CI 与 Loop 3 共用的确定性静态审计、发版一致性检查、`LESSONS.md` 计数、残余 worktree 清理、FAQ 主题聚类、`heartbeat/loop3.json` 与空闲速退门控
  - `Tools/loop/install_git_guard.sh` — 一键安装本地 Git `pre-push` 防误推 `main` 钩子（`L-008` 兜底）
  - `Tools/loop/notify_feishu.py` — 飞书邮箱 SMTP / Webhook / `feishu_mcp` 通知分发器
- **本机私有状态目录（`~/.yushu/macoverseas-loop/`）**：
  - `github-cursor.json` / `x-cursor.json` / `x-reply-queue.json` / `x-gate-latest.json` / `dead-letter-x.json` — 游标、待发队列、门控快照与死信熔断状态
  - `heartbeat/*.json` & `pending-triggers/*.json` — 各 Loop 存活心跳与 Webhook 失败本地回退队列
  - `webhook-config.json`（`0600`）— T3 Webhook URL 与 HMAC-SHA256 密钥
  - `bin/loop2_x_gate.py`、`bin/mp_to_loop1_bridge.py` & `bin/watchdog.py` — `launchd` 0-Token X 门控（带显式 `User-Agent` 防 Cloudflare 1010 + 死信熔断）、公众号留言自动桥接与每小时外部存活监控（Dead Man's Switch，12h 告警去重冷却 + 每日 `@yushubot` 0-Token 探活）
  - `blacklist.json` / `team-identities.json` / `notify-config.json` — 黑名单、内部身份补充与通知配置
  - `manual-inbox.md` — QQ 频道与自动桥接的公众号留言收件箱
  - `drafts/`（`github/`、`x/`、`mp/`）& `reports/` — 回复归档、公众号可审 JSON 草稿与 Loop 3 审计日报

## 3. 常用手动验证命令

```bash
# 安装/核验本地防误推 main 的 pre-push 钩子
bash Tools/loop/install_git_guard.sh

# 仅只读检测 GitHub 增量（支持 ack --refresh 刷新提交游标）
python3 Tools/loop/fetch_github_delta.py check

# 仅只读检测 X 增量与待发队列（可加 --skip-search 只查主帖回复）
python3 Tools/loop/fetch_x_delta.py check --skip-search

# 校验单条 @yushubot 回复文案与队列状态
python3 Tools/loop/x_reply_guard.py check --tweet-id 123456 --author demo --text "@demo 测试回复"
python3 Tools/loop/x_reply_guard.py queue-list

# 运行确定性仓库审计 + 本地运维检查（可加 --prune-worktrees 清理干净的旧 loop/* worktree）
python3 Tools/loop/audit_repo.py --ci --local-ops

# 全量测试与 Universal 2 编译验签门禁
bash build.sh /tmp/MacOverseas-verify.app && rm -rf /tmp/MacOverseas-verify.app
```
