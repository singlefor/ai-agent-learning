---
title: "03 · 自研 CLI、Agent 内核与前后端设计"
---


> 目标：给出一套可直接落地的「CLI + daemon + Agent runtime + 前端」设计，吸收 ORCA 的协议化/状态机做法，同时避开它的已知缺口。

## A. 自研 CLI 设计

### A1. 分层与进程模型

```
CLI（薄壳：解析、校验、渲染）
   │ 本地：Unix domain socket / Windows named pipe，NDJSON
   │ 远端：WSS + TLS（必要时 E2EE 封装）
   ▼
Daemon / Runtime（唯一事实源：状态机、持久化、权限、计量）
```

- CLI 不持有业务状态、不直连 DB/网络 API；所有命令映射为 RPC。
- 优先单静态二进制（Go/Rust），启动 < 50ms；TS 生态可用 Bun 编译，但须控制体积与启动。
- Daemon 支持两种形态：前台/桌面内嵌 + 独立 headless（便于云上部署、容器化、systemd）。

### A2. 命令 schema 作为单一事实源

每条命令声明：

```ts
type CommandSpec = {
  path: string[];               // e.g. ["worker", "start"]
  summary: string;
  args: JSONSchema;             // positionals + flags
  output?: JSONSchema;
  mutating: boolean;
  destructive?: boolean;
  requiredCapability?: string;  // 由服务端校验
  timeoutMs?: number;
  idempotency?: "required" | "optional";
  exitCodes: Record<string, number>;
};
```

由同一份 spec 生成：`--help`、shell completion、`agent-context --json`（给 Agent 自发现）、契约测试和文档。

### A3. 协议信封

```json
// request
{
  "v": 1,
  "id": "uuid",
  "method": "worker.start",
  "params": { "...": "..." },
  "clientCapabilities": ["staged-reply.v1"],
  "contractVersion": 3,
  "requestId": "uuid-for-idempotency"
}

// success
{ "ok": true, "result": { "...": "..." } }

// failure
{
  "ok": false,
  "error": {
    "code": "permission_denied",
    "message": "…",
    "data": { "...": "..." },
    "nextSteps": ["…"]
  }
}
```

- 传输：本地 NDJSON（一行一帧）；远端 WS 二进制/文本帧；keepalive 刷新超时。
- 大结果：staged reply（分块读取）或流式事件订阅；不要截断后返回半截 JSON。
- 未知方法/能力不匹配/版本不兼容：结构化错误；不做静默降级。
- 变更请求必须带 `requestId`，并提供 `request-show` 查询是否已生效，配合超时/断线后的安全重试。

### A4. 身份、权限与来源防伪

- 调用者身份来自运行链路：socket 对端 uid、session handle、pane key、process incarnation、launch token；**不能**靠 argv/env 自报。
- 嵌套 Agent 运行 CLI 前清理继承身份变量（source fence）；只从 runtime 注入的新 token 获取权限。
- 权限分级：`read`、`workspace-write`、`execute`、`admin`；变更类命令要求对应 capability；破坏性命令额外 `--yes` 与审计。
- 本地 socket 目录 0700，元数据文件 0600，不把 token 写日志/URL/argv。

### A5. 错误与退出码

固定语义：`0` 成功；`1` 业务失败；`2` 参数/用法；`3` 权限；`4` 冲突/状态不满足；`5` 超时；`6` 不可用；`7` 部分失败（逐项结果在 body）。所有命令 `--json` 时机器可读，错误也遵循信封。

### A6. 工程与体验

- 子命令统一 `<resource> <action>`；别名兼容旧名但旧名必须有弃用提示与删除计划。
- `doctor`（自检）、`status`（运行态摘要）、`--dry-run`、`--quiet`、`--force`（仅限明确允许的命令）。
- 配置分层：全局 → 项目 → 环境变量 → flag；密钥走 OS keychain。
- 测试：fake daemon 的协议契约测试、故障注入（断连/超时/重复 requestId/并发冲突）、CLI e2e、schema 快照。

---

## B. Agent 内核架构

### B1. 组件

```
┌──────────── Agent Host ────────────┐
│ Session Manager  ── 事件 Journal    │
│ Context Builder  ── 上下文预算/压缩  │
│ Model Gateway    ── 路由/计数/配额   │
│ Tool Runtime     ── 内置/MCP/PTY/浏览器│
│ Permission Engine ─ 策略/审批/hook   │
│ Orchestrator     ── Run/Task/Worker  │
└────────────────────────────────────┘
```

### B2. 会话事件模型

- **Session**：id、provider、model、effort、workspace/cwd、权限域、状态。
- **Turn**：user input → assistant steps。
- **Item**：`message`、`thinking`、`tool_call`、`tool_result`、`approval`、`file_change`、`subagent`、`error`、`context_compaction`。
- Journal：append-only；视图由事件投影；支持 resume / fork / rewind / provider-switch；写入带序号，客户端可按游标订阅。
- 恢复语义：打开 session → 校验 provider handle → 设备份/租约 → 从 journal 重建；provider 不可用时可「换 provider 继续」但保留历史事件。
- 多客户端并发：单写者租约（lease）+ generation fencing；第二个写入者必须接管/拒绝。

### B3. 上下文装配与压缩

- 分层预算：system/指令、项目规则（AGENTS/CLAUDE）、技能（懒加载）、记忆、工具 schema、历史、检索结果。
- 始终测量 `used / window`：input + cache write + cache read；到阈值触发摘要/压缩，事件记录 compaction 点。
- 大输出（日志、diff、网页）落 artifact store，上下文只放摘要 + 引用。
- prompt cache key 显式管理；同一系统前缀稳定，避免每次请求重写前缀。
- 预算耗尽或上下文溢出：降级（摘要/截断/换小模型）或明确失败，不静默丢历史。

### B4. 工具执行层

- 工具 schema（JSON Schema）+ 超时 + 取消 + 幂等键 + 结构化结果（含 artifact 引用）。
- 执行隔离：只读 / 工作区写 / 全权；网络出站白名单；shell/PTY 受沙箱与审批控制。
- 权限策略：策略引擎判定（allow/ask/deny）；审批记录绑定 tool_call id、参数摘要、审批人、过期时间；deny 优先于缓存审批。
- Hook 点：session_start、user_prompt_submit、pre_tool_use、post_tool_use、stop、subagent_start/stop；hook 失败要有明确策略（fail-open/fail-closed 按风险）。
- MCP 客户端统一接入并做能力协商、命名空间隔离、密钥不进入模型上下文。

### B5. 多 Agent 编排

- 角色：Coordinator + Worker；默认单 Agent，任务可并行且验收独立才拆。
- 数据模型（可参考 ORCA）：
  - `runs`（objective、coordinator、generation）
  - `tasks`（DAG：deps、spec、status）
  - `dispatch_contexts`（assignee、capability、incarnation、depth、retry_of、failure_count）
  - `worker_dispatches`（进程状态机、effects、residual_resources）
  - `messages`（status/dispatch/worker_done/handoff/question/gate/heartbeat）
  - `decision_gates`（pending/resolved/timeout）
- 强制规则：
  - 每个 worker 任务书必须含预算、停止条件、产出路径、报告体量上限、禁止事项；
  - 并发上限、嵌套深度上限（默认 1–2）、最大重试与 circuit breaker；
  - 邮箱单 outstanding delivery + ack；投递与状态机同事务/outbox；
  - 结果按引用回传，禁止把大段报告灌回协调者上下文；
  - 失败隔离：一个 worker 失败不拖垮 Run；取消级联；旧进程被 fencing 后不能提交结果。

### B6. 可观测性

- 每个请求一个 `requestId`，trace 贯穿 gateway → orchestration → worker → provider。
- 指标：会话时长、turn 数、工具调用数、错误率、上下文峰值、token/成本、重试浪费、队列等待。
- 审计：谁（人/Agent）在什么授权下对什么对象做了什么；可导出、不可篡改（追加写）。

---

## C. 前后端结合

### C1. 边界

- 后端持有状态与权限；前端不直连 DB，不内嵌业务规则。
- 共享协议 schema 由后端生成 TS 类型/客户端；前后端同仓库或同版本产物，版本不匹配时能力协商。
- 服务端 capabilities 决定 UI 特性显隐（例如没有 usage 服务就不显示用量面板）。

### C2. 桌面端（Electron 类）

- main 进程：窗口、系统集成、runtime 守护/启动、自动更新；后台任务在 worker thread 或独立进程。
- preload：`contextBridge` 只暴露窄 API（如 `window.api.rpc(method, params)`、订阅），不暴露 Node/ipc 原语。
- renderer：React（或同类）+ 路由级/面板级懒加载；对话列表虚拟化、diff/终端虚拟化；长列表用游标。
- CSP 严格；插件面板用 iframe/worker + 受限 API + 安装审批。

### C3. 实时同步

- 事件流：WebSocket（本地可 unix socket + NDJSON）推送 session item / run 状态 / 队列变化；带 sequence 与 resume cursor。
- 命令：请求-响应；长任务返回 `operationId` 并订阅进度（或 staged reply）。
- 断线：指数退避重连；重连后从 cursor 拉增量；幂等 requestId 防重复提交。
- 乐观 UI 仅限本地草稿；最终状态以服务端事件为准。

### C4. Web / 移动

- Web：OIDC 登录 → API Gateway → 控制面 API + 实时 WS；大文件用对象存储预签名 URL；不要在前端存长期 token（短时会话 + HttpOnly cookie / 刷新）。
- 移动/PWA：与桌面共用 RPC 协议但独立布局；配对用设备密钥；推送走 APNs/FCM。
- 移动端不应承担 Agent 执行；它只是控制面客户端（除非明确做端侧运行）。

### C5. 插件/扩展 UI

- 第三方 UI 运行在隔离容器（iframe 沙箱），只能调用宿主声明的 scoped API；权限在安装时授权（approve），升级需要重新确认新增权限。
- 插件后端代码在独立 worker/进程，受同样资源限制与审计约束。
