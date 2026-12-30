---
title: "01 · ORCA 技术实现、源码原理与架构"
---


> 分析对象：本机 `Orca.app 1.4.323`（发布包内编译后的 JS 模块，保留模块边界）+ 公开源码镜像 `1.4.214`。
> 方法：拆 `app.asar` / `app.asar.unpacked`、读 runtime CLI 与 SQLite 状态、对照 `src/` 与 `cloud/` 源码。
> 本文只记录可验证事实；未读到的部分标注为推断。

## 1. 定位与整体形态

`package.json` 自述：`Next-gen IDE for parallel agentic development`。产品把「Agent CLI」当成可插拔的执行器，在其上提供：

- 多 Agent 并发工作区（worktree）、终端、浏览器、移动端接入；
- 多 Agent 编排（coordinator / worker / mailbox / decision gate）；
- Bot（长期人格 + 聊天 + 群组 + 自动化 + 连接器）；
- 本机与远端 runtime 统一 CLI（462 条命令）；
- 用量与限额观测、插件/Skill 扩展。

### 1.1 运行时与进程

| 项 | 事实 |
|---|---|
| 桌面进程 | Electron 主进程；运行中由 `Orca.app/Contents/MacOS/Orca` 启动 |
| 后端 runtime | 可跑在 Electron 内，也可由独立 **orcad** 运行（Bun 编译可执行）；`orca serve` 启动 headless runtime |
| 本地 IPC | Unix domain socket `~/Library/Application Support/orca/o-<pid>-<hash>.sock`（当前用户私有权限，`srw-------`）+ 元数据文件 `orca-runtime.json` |
| 远端 IPC | `orca serve` 默认端口 **6768**；WebSocket + 配对票据 + E2EE v2 |
| 原生 helper | `orca-sidecar`、`orca-terminal-host`、`orca-worktree-cow-clone`、`orca-provider-exec`、`journal-file-lock`、`orca-process-query`、`agent-browser-darwin-arm64` 等（Mach-O arm64） |
| 关键依赖 | `@anthropic-ai/claude-agent-sdk 0.3.346`、`node-pty`、`ssh2`、`ws`、`tweetnacl`、`undici`、`zod`、`yaml`、`smol-toml`、`@parcel/watcher` |
| 源码规模 | 打包 `app.asar` 约 8652 文件；解包后 4521 文件；renderer 约 2397 个 chunk / 110MB；mobile-web 12MB |

### 1.2 目录分层（公开源码）

- `src/main/`：runtime 与各领域服务（`agents`、`bots`、`orchestration` 相关、`codex` / `claude` / `acp` / `terminal` / `usage` / `remote-runtime` / `plugins` 等）。
- `src/shared/`：客户端与 runtime 共用的协议、schema 与纯逻辑（`agent-launch`、`agent-session`、`agent-usage`、`orchestration`、`remote-runtime`、`bots`…）。
- `src/preload/`：Electron preload，经 `contextBridge` 暴露窄接口给 renderer。
- `src/renderer/`：React + 懒加载 chunk 的桌面 UI。
- `src/cli/`：CLI 命令定义与 RPC 客户端。
- `cloud/`：开源部分只有手机 relay / push / connector-wake；生产 Terraform 与控制面在私有 `stablyai/orca-cloud`。
- `native/`：原生 helper 源码。

## 2. 核心分层

```
┌──────────── 客户端（薄客户端）────────────┐
│ Desktop renderer (React)   CLI (orca)     │
│ mobile-web (PWA)           paired 远端     │
└───────────────┬───────────────────────────┘
                │ 本地：unix socket + NDJSON
                │ 远端：WebSocket/TLS + 配对 + E2EE 密封帧
┌───────────────▼───────────────────────────┐
│ Runtime RPC 层                             │
│ method + params + requestId + capabilities │
│ + orchestrationContractVersion + staged    │
│ reply / keepalive / timeout / 错误分类      │
├────────────────────────────────────────────┤
│ 领域服务（runtime 内）                      │
│ agents/sessions · orchestration · bots      │
│ automations · worktree · terminal/PTY       │
│ usage · vault · plugins · browser/computer  │
├────────────────────────────────────────────┤
│ 持久化：SQLite(WAL) + JSON + 每 Bot 目录     │
├────────────────────────────────────────────┤
│ Provider 适配层 → 外部 Agent CLI 进程        │
└────────────────────────────────────────────┘
```

**最重要的一条**：状态与权限只在 runtime；所有客户端用同一套 RPC。CLI、桌面 UI、手机、远端 orcad 只是不同传输上的同协议客户端。

## 3. RPC 与 CLI

### 3.1 命令系统

- 源码：`src/cli/cli-main.ts`、`src/cli/specs/*`、`src/cli/dispatch/*`。
- 命令定义集中在 `COMMAND_SPECS`（路径、参数/flag schema、说明）；`parseArgs` → `validateCommandAndFlags` → `dispatch(commandPath, ctx)`。
- `ctx.client` 是懒加载的 `RuntimeClient`，命令 handler 只做参数整理和结果格式化。
- `orca --help` 分组：Startup（open/serve/status）、Agent Discovery、Agent Sessions、Accounts、Skills、Artifacts、Hosts、Environments、MCP、Plugins、Environment Recipes、Automations、Bots、Projects、Repos、Worktrees、Agents、Chats、Files、Terminals、Orchestration 等。
- `orca agent-context --json` 输出全部命令机器可读 schema（本机 462 条），供 Agent 自发现。

### 3.2 传输与信封

源码：`src/cli/runtime/connection/transport.ts`、`websocket-transport.ts`、`runtime-request-envelope.ts`、`shared/remote-runtime/**`。

- 本地：`net.createConnection(unixSocketPath)`；NDJSON 分帧（一条 JSON 一行），每个请求生成 `randomUUID()` 作为 requestId；对端回包经 `RuntimeRpcEnvelopeSchema`（zod）校验；`keepalive` 帧会刷新超时；socket 目录必须是当前用户私有，否则拒绝。
- 远端：WebSocket 路径按方法附带客户端能力列表（`agent-launch`、`staged-reply`、`structured-agent-session` 等），并支持 staged reply 分页读取大结果。
- 请求信封带 `orchestrationCapability`、`orchestrationContractVersion`、`orchestrationRequestId`；远端还有兼容性门（`remote-runtime-compat-gate`），版本不匹配明确报错而非猜测。
- 主机选择：`--on`、`--environment`、`--pairing-code`、`--host`、环境变量 `ORCA_ENVIRONMENT`，解析成 `host: runtime:<id>` 等执行目标。
- 身份隔离：
  - CLI 启动时 `adoptSessionToolCaller` / `dropForeignTerminalHandle`；
  - runtime 入口会清理继承的 `ORCA_*` 环境变量（防止嵌套 Agent 运行 CLI 时继承上层身份）；
  - 会话身份的来源是 runtime 注入的 handle/token，不是用户可随手伪造的 flag。

### 3.3 幂等与失败恢复

- 变更类请求带 requestId；编排层提供 `request-show` 查询「这次 mutation 是否已经生效」，用于超时/断连后的安全重试。
- 错误码结构化（`permission_denied`、`invalid_argument`、`runtime_timeout`、`runtime_unavailable`、`method_not_found` 等），并带 `nextSteps`。
- 超时限制在安全范围内（`isSafeTimerDelayMs`），客户端/服务端都做校验。

## 4. Agent 接入层：四种通道

`src/shared/agent-launch/catalog/tui-agent-config.ts` 与 `tui-agent-selection.ts` 定义了约 50 种 Agent CLI 的启动/注入/识别差异，自动挑选顺序包含 claude、codex、opencode、omp、pi、gemini、cursor、qwen-code、kimi、goose、aider 等。

### 4.1 PTY / TUI 模式

把 Agent CLI 作为交互式程序跑在 `orca-terminal-host` 管理的 PTY 中，Orca 负责：

- 提示词注入方式：`argv`（`--` 分隔）、`flag-prompt`（如 opencode）、`stdin-after-start`；
- 就绪检测：按 CLI 配置不同的屏幕信号（composer prompt、paste 可提交信号、render cursor 等）和超时预算；
- 初始信任预检（claude/codex trust）、快捷键编码差异（kitty/csi-u/alt-enter 等）；
- 通过 `agent-hooks` 注入生命周期 hook（session_start / user_prompt_submit / 工具前后 / stop 等）回传状态；
- 用 `orca-provider-exec` 包装子进程，便于进程树回收与身份注入（进程表可见它包着 `omp acp --plugin-dir`）。

### 4.2 ACP（Agent Client Protocol）客户端

源码：`src/main/acp/**`（含 `acp-dialects`、fixtures、能力协商）。

- JSON-RPC 方法：`session/new`、`session/prompt`、`session/update`（事件流）、权限请求、MCP 能力协商；
- 事件类型：`agent_message_chunk`、`agent_thought_chunk`、`tool_call`、`opencode/session/child_update` 等；
- Dialect 层处理不同 Agent 的差异（如 antigravity、grok、omp 的 fixture 记录了 compact 跳过/成功）；
- 使用方：omp（`omp acp`）、opencode（`opencode acp`）等。

### 4.3 Codex app-server

- 以 `codex app-server` 子进程承载 JSON-RPC；
- 握手：`initialize`，`clientInfo: { name: 'orca_desktop', title: 'Orca', version }`；
- 失败分类明确：CLI 不支持 app-server、early-exit、rpc-failed、握手未证明进程退出等；
- 还涉及 Codex 的 trust 持久化、账号隔离、rollout/历史读取。

### 4.4 Claude Agent SDK

- 懒加载 `import('@anthropic-ai/claude-agent-sdk')`；
- 与 TUI 模式并存：Claude 既可走 `claude` CLI 终端，也可走结构化 chat（SDK 事件）。

### 4.5 Provider 层原理

Provider 适配器不重写 Agent 循环，只做：

1. 把用户输入按通道送进 Agent；
2. 把 Agent 原生事件归一化为统一 item（消息、思考、工具调用、工具结果、审批、文件变更、子代理、错误）；
3. 维护 provider handle、账号/profile、会话恢复所需状态。

**好处**：兼容几十种快速演进的 CLI；**代价**：TUI 模式依赖屏幕信号，脆弱且需要大量 per-CLI 配置；结构化模式需要各 CLI 暴露稳定协议（ACP/app-server）。

## 5. 会话与上下文

源码：`src/shared/agent-session/**`。

### 5.1 事件模型

- Session（provider、model、effort、cwd/workspace、handle）→ Turn → Items。
- `journal/` schema 覆盖：turn 生命周期、工具元数据、审批对象、free-text input、thread goals、subagent、bounded payload、resolution、item key。
- 能力：resume、fork、rewind、provider-switch（保留 transcript 换 Agent）、provider-handle 替换、租约（lease）、停止/取消、历史归档。
- 关键设计：事件不可变、可重放；状态由事件派生；中断后有明确恢复语义。

### 5.2 上下文用量

`agent-session-context-usage.ts`：

- `contextTokensFromUsage = inputTokens + cacheCreationInputTokens + cacheReadInputTokens`；
- 三种表示：`estimate`（四类 token）、`percentage`、`report`（模型、窗口、已用、百分比、auto-compact 阈值、按类别分项）；
- 用于状态栏/上下文环形显示和自动压缩决策。

### 5.3 限额模型

`agent-session-usage-limit.ts`：

- Claude blockers：`5h`、`7d`、`fableWeekly`、`ordinaryWeekly`、`credits`，映射为 `session`、`weekly`、`weeklyModel`、`credits`；
- Codex blockers：`credits`、带 `minutes` 的 `window`；
- 记录 `resetsAt`（上限 31 天），并区分 `stopped` 与「限额后可继续」。

这是**provider 账号窗口**的模型，不是组织/项目/用户预算。

## 6. 多 Agent 编排（Orchestration）

数据落在 `~/Library/Application Support/orca/orchestration.db`（SQLite，大量 trigger 维护投影、缓存版本、外键语义）。核心表：

| 表 | 作用 | 关键点 |
|---|---|---|
| `runs` | 一次协作 Run | objective、coordinator handle/pane/session、`consumer_generation`、`home_database` |
| `tasks` | Run 内任务 DAG | `parent_id`、`deps` JSON、`spec`、状态 `pending/ready/dispatched/completed/failed/blocked`、`result` |
| `dispatch_contexts` | 一次派发 | assignee handle/pane/session、`capability_hash`、`process_incarnation`、`depth`（默认 1）、`retry_of_dispatch_id`、`origin_ref`、`failure_count`、`circuit_broken` |
| `worker_dispatches` | Worker 进程状态机 | `starting/ready/start_unknown/failed/succeeded/stopping/stop_unknown/stopped/abandoned`、`effects`、`residual_resources`、`stage` |
| `messages` | Agent 间消息 | 类型 `status/dispatch/worker_done/merge_ready/escalation/handoff/decision_gate/question/heartbeat`，优先级、thread、read/sequence |
| `deliveries` | 邮箱投递租约 | 唯一 outstanding（SQLite trigger `RAISE(ABORT)` 强制）；按 `consumer_generation` fencing |
| `decision_gates` | 人工/协调者审批 | `pending/resolved/timeout`，阻塞 task |
| `coordinator_runs` | 协调者轮询 | `poll_interval_ms`、scheduler_lost_at |
| `peer_runs` / `remote_dispatches` / `remote_placements` / `remote_questions` / `paired_server_*` / `federation_relay_*` | 跨 Orca Server 协作 | 远程派发、远端问题、配对服务器许可、中继序列 |
| `attempt_observation_facts` / `worker_dock_*` | 观测投影 | trigger 增量维护 worker 状态、结算、模型、失败原因 |

CLI 入口：`orca orchestration run-create / task-create / task-update / worker-start / worker-show / worker-read / worker-stop / dispatch / send / check / reply / ask / gate-create / gate-resolve / request-show ...`。

### 6.1 设计原理

- **四件套**：任务 DAG + 受监管 worker + 带类型邮箱 + 显式决策 gate。
- **Fencing**：`process_incarnation`、`consumer_generation`、`runtime_epoch` 让旧进程/旧客户端即使还活着也无法继续生效。
- **投递串行化**：一个 mailbox 同时只有一条未确认 delivery；旧 generation 的 delivery 自动失效。
- **嵌套与失败上限**：`depth` 默认 1（未标记不冒充根）；`failure_count` + `circuit_broken` 防无限重试；`retry_of_dispatch_id` 保留尝试链。
- **跨主机**：`worker-start` 可以在已连接的 Orca server 上启动受监管 worker；远程派发/回复走持久化队列表。
- **轻量 Run**：不要求所有场景都走重型工作流。

### 6.2 与「成本」相关但缺失的部分

- 编排层没有 per-run / per-task token 预算字段，也没有「预算耗尽则停派」；
- `worker_dispatches` 记录 `start_options`（含 `launch.effective.model` 等），但无成本结算；
- 用量是另外的事后扫描服务（见 §8）。

## 7. Bots / Automations / Connectors

### 7.1 Bots

- 本地目录 `~/.orca/bots/<folder>/`：
  - `bot.json`：id、name、agent、avatar、members、launch 配置（如 model/effort）；
  - `SOUL.md`：身份/工作方式（owner 可编辑）；
  - `MEMORY.md`：日期化事实，新事实写最前；
  - `skills/`：Bot 专属技能（`.agents/skills`、`.claude/skills` 软链）；
  - `AGENTS.md` / `CLAUDE.md`：由 Orca 生成/覆盖，不手改。
- Bot 是「长期 Agent 人格 + 聊天历史 + 自动化 + 工具授权」的载体；与一次性 Run 区分。
- 相关状态：`bot-items.sqlite`、`bot-work.sqlite`、`orchestration.db` 中的 `bot_groups` / `bot_group_messages` / `bot_group_worker_operations` 等。
- 权限：`orca bot create` 在 Bot 聊天中只能 `--offer` 出提案卡，必须 owner 在 UI 确认才创建；本地 CLI 直调运行时 `bots.create` 会被拒（owner-only 边界）。
- 群组：群聊内 Bot 通过 `orca orchestration send` 显式 handoff/question，不靠隐式广播。

### 7.2 Automations

- `orca automations list/show/create/edit/remove/run/runs/cancel-run`；
- 触发器：cron、事件（PR、issue、connector 事件等）、时区、`runs-in new`（隔离新会话）、`results-to chat`；
- 运行历史与每 automation run 的用量归集（`getAutomationRunUsage`）；
- 另有 Bot 级 `lookAround` 周期巡检（`bot-look-around.json`）。

### 7.3 Connectors / Tools / Skills

- 连接器：Slack、Gmail/Google（Calendar、Drive、Docs、Sheets）、Jira、Linear、Lark、Telegram、iMessage、Composio 等；
- `orca bot tools` 区分 Bot 专属 MCP（`own`）与从宿主 Agent 继承的（`inherited`）；
- 技能：全局 `~/.agents/skills/`、项目级、Bot 专属，且共用一套 SKILL.md 规则；Orca 负责校验/去重/安装。

## 8. 用量、限额与统计（重要发现）

源码路径：

- `src/main/backend/usage-service.ts`
- `src/main/usage/**`（cache、reporting、rollups、scan-worker、source-input、worktree-attribution、provider-lifecycle）
- `src/main/codex-usage/**`、`src/main/claude-usage/**`、`src/main/opencode-usage/**`、`src/main/muse-usage/**`
- `src/main/automations/run-history/run-usage-collection.ts`
- `src/shared/agent-session/failures/agent-session-usage-limit.ts`

实现要点：

1. **扫描式聚合**：各 provider 的 scanner 读取本机该 Agent 的原生会话/用量文件（如 Codex rollout、`opencode.db`、Claude transcript 等），投影出会话级 token 与成本字段。
2. **日聚合字段**：`day`、`input_tokens`、`output_tokens`、`cached_input_tokens`、`cache_write_input_tokens`；按 model/project/worktree/session 出 breakdown。
3. **缓存与完整性**：`usage.json` 带 `schemaVersion`、`usageIntegrity`、完整性校验与 fallback；扫描状态记录 `lastScanCompletedAt` / `lastScanError`。
4. **API**：`createUsageService` 暴露 `summary / daily / modelBreakdown / projectBreakdown / recentSessions / getTodayTotals / getAutomationRunUsage` 等，并通过 runtime RPC 暴露 `usage.analytics.v1` 等能力。
5. **遥测上报**：`reportTokenUsage` 受 `telemetry.isEnabled()` 开关控制；按 `usage_day` 只上报增量（与上次已报值比较、失败保留 unsaved 重试），写 `*-token-usage-daily.json` / `*-token-usage.json`。
6. **状态文件**：
   - `~/Library/Application Support/orca/orca-usage-readings.json`：滚动窗口序列（如 `windowMinutes: 300`）；
   - `orca-stats.json`：全生命周期聚合（`totalAgentsSpawned`、`totalAgentTimeMs` 等）。
7. **UI**：状态栏用量菜单、provider usage panel、Claude 切换器、账号用量对话框、prepaid balance 格式、rate-limit reset 动作等。

**局限**：

- 事后统计，不能阻止超支；
- 依赖各 Agent 的本地日志格式，易漏计/重复；
- 无团队/项目/用户预算、无预留-结算、无强制网关；
- 模型价格与账单对账依赖 provider 文件，缺少统一价格表版本。

## 9. 远端 / 云能力

### 9.1 本机与远端 runtime

- `orca serve`：无桌面窗口的 runtime server（或 orcad），`--port` 默认 6768，`--bind`、`--pairing-address`、`--allow-public / --refuse-public`、`--project-root`、`--supervise` 等。
- `orca environment`：保存/管理远端 runtime 环境（来自 pairing code 或 SSH/WSL），支持 `status / update / rollback / recover / stop / cancel-stop`。
- paired server 协议：配对票据交换、设备密钥、委托手机设备、共享控制、relay。
- E2EE v2：`shared/remote-runtime/e2ee/*` 使用 tweetnacl（X25519/XSalsa20 风格握手）+ AES-256-GCM 帧；配对和消息封装在密封帧里。
- 手机端：`mobile-web` 由 runtime 提供，与桌面共享 RPC/能力协商；push 通过独立 push 网关（APNs/FCM）。

### 9.2 每工作区环境 Recipe（临时 VM）

- `orca.yaml` 的 `environmentRecipes`：按 workspace 定义生命周期脚本；
- 结果可以是 SSH 目标或 `orca-server` 连接（含 pairing code、projectRoot）；
- 支持 `orca vm recipe doctor`、休眠/唤醒（`worktree.activate` 触发 `runtimeEnvironment.wakeRecipeVm`）、超时与失败诊断；
- 本质是**自带 VM/云 API 的命令式 recipe**，不内置云厂商 SDK。

### 9.3 开源 `cloud/` 范围

`~/Desktop/code/orca/cloud/README.md` 说明：

- 公开部分：`packages/relay-contract`、`apps/relay`（director/cell）、`apps/relay-fence-broker`、`apps/push`（APNs/FCM）、`packages/connector-contract`；
- 生产 Terraform、后端配置、operator 工具、runbook 在私有 `stablyai/orca-cloud`；
- hosted connector service 不在仓库内，只通过 contract 通信；
- 当前不含：多租户 AI 团队控制面、组织/席位/计费/RBAC/共享预算账本。

## 10. 存储地图（本机实测）

`~/Library/Application Support/orca/` 下关键项：

- SQLite：`orchestration.db`、`bot-items.sqlite`、`bot-work.sqlite`、`agent-model-catalog.db`、`orchestration.db-wal/shm`、移动 push/dismiss 数据库等；
- JSON：`orca-runtime.json`（含敏感凭据，禁止打印/提交）、`orca-stats.json`、`orca-usage-readings.json`、`bot-look-around.json`、`host-installation.json`、`codex-hook-trust.json` 等；
- 目录：`agent-hooks/`、`plugins/`、`plugins-data/`、`profiles/`、`provider-processes/`、`runtime/`、`logs/`、`terminal-history/`、`backups` 等；
- 用户目录：`~/.orca/bots/<folder>/`、`~/.orca/shared/`、`~/.agents/skills/`。

## 11. 前端 / 后端结构

- **Desktop**：Electron main 负责窗口、runtime 启动、系统权限、自动更新；preload 只用 `contextBridge.exposeInMainWorld('api', ...)` 暴露受控 API；renderer 为 React + 自定义 chunk 拆分（面板按需加载），带 CSP（`img-src` 允许自定义协议 `orca-media:`、`orca-preview:`、`orca-plugin-image:` 等）。
- **懒加载**：main 侧把 agents、bots、orchestration DB、usage、vault、terminal 等拆成 `main-lazy-*` / `packed-backend-lazy-*` chunks；后台工作在 worker thread（`*-worker-entry.js`：usage 扫描、DB reader、session scanner、plugin host 等）。
- **Mobile**：独立 `mobile-web` PWA，由 runtime 提供静态与 RPC，和桌面共享协议与能力协商。
- **Plugin**：插件宿主 worker + 面板（HTML/TSX）+ 受控 API + 安装 approval；CSP 与 iframe 隔离。
- **数据流**：renderer → preload → main/runtime；外部 CLI → unix socket；远端客户端 → WS/TLS/E2EE。**所有状态以 runtime 为准**。

## 12. 可复用原则

1. 本地优先、单事实源（runtime）；客户端可替换（桌面/CLI/手机/远端）。
2. 协议化：方法 + 能力协商 + 契约版本 + staged reply + keepalive + 结构化错误。
3. 持久状态机 + 显式 fencing（generation / incarnation / epoch）+ 幂等 request id。
4. 身份由调用链路注入（session handle/token）；子进程继承前先清理（source fence）。
5. 权限最小化与 owner-only（Bot 创建需 owner 确认；远端默认拒绝公开）。
6. 可观测：append-only journal、SQLite 状态、usage 扫描、stats。
7. Provider 适配层不重写 Agent 内核；优先 ACP/app-server 这类协议，PTY 仅作兜底。

## 13. 缺口（云端团队场景必须补）

| 能力 | ORCA 本机现状 | 团队云端需要 |
|---|---|---|
| 用量 | 事后扫描本机 Agent 日志 | 网关逐请求计量 + 账本 + 对账 |
| 限额 | provider 账号窗口提示 | org/team/user/agent 多级预算，软/硬限制 |
| 强制点 | 无 | 强制 Model Gateway + egress 阻断（禁止 Agent 直连 provider） |
| 编排成本 | 无 per-run/task 预算 | 预算 lease、并发/嵌套/重试配额 |
| 多租户 | 设备配对 / paired server | 组织、RBAC/ABAC、席位、计费、审计 |
| 账单 | 本机缓存 | 价格表版本、provider 对账、发票/归因 |
| 隔离 | 本机进程/沙箱视配置 | 每会话沙箱 + 工具网关 + 密钥托管 |

## 14. 证据索引

- 源码路径（公开源码镜像）：
  - `src/cli/cli-main.ts`、`src/cli/specs/*`、`src/cli/dispatch/*`
  - `src/cli/runtime/connection/transport.ts`、`websocket-transport.ts`、`runtime-request-envelope.ts`
  - `src/shared/agent-launch/catalog/tui-agent-config.ts`、`tui-agent-selection.ts`
  - `src/main/acp/**`、`src/main/codex/**`、`src/main/claude/**`
  - `src/shared/agent-session/**`（journal、lifecycle、conversation-context、failures）
  - `src/main/backend/usage-service.ts`、`src/main/usage/**`、`src/main/{codex,claude,opencode,muse}-usage/**`
  - `src/main/automations/run-history/run-usage-collection.ts`
  - `src/shared/remote-runtime/**`（e2ee、pairing、host-store、ephemeral-vm-recipes、serve-supervisor）
  - `cloud/README.md`、`cloud/apps/{relay,push,relay-edge,relay-fence-broker}`、`cloud/packages/*`
- 运行态证据：`orca --version`、`orca --help`、`orca agent-context --json`（462 命令）、`orca serve --help`（默认 6768）、`orca orchestration --help`、`orca bot --help`、`orca automations --help`、`ps` 中的 `orca-provider-exec ... omp acp --plugin-dir`、`lsof` 端口/Unix socket。
- 状态库：`orchestration.db` 的表结构与触发器约束（本机只读 `sqlite3 .schema`）。
