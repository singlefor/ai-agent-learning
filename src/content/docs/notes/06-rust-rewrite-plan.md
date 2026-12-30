---
title: "06 · Rust 重写方案（ORCA / 自研 Agent 平台）"
---


> 日期：2026-12-26
> 适用：把 ORCA 这类「多 Agent 工作台 + 本地 runtime + 云端团队控制面」用 Rust 重写，或从零做一套 Rust 版。
> 基线事实：ORCA 公开源码（MIT，Copyright 2026 Lovecast Inc.）**已经有 Rust 原生组件**，核心 runtime 是 TS/Electron；自研自建可参考其协议与状态模型，直接复用代码需保留 MIT 声明。

## 0. 结论先行

1. **不要全栈 Rust 重写。** 推荐：**Rust 做 runtime / daemon / CLI / provider 适配 / 编排 / 存储 / 模型网关 / 云端控制面；UI 保留 TS（Electron 或 Tauri WebView）**。UI 用 Rust（Dioxus/Slint/egui 等）投入大、生态弱、跨平台细节多，收益低。
2. **两条路线二选一**：
   - **路线 A（推荐，新建平台）**：Rust 全量新 core，协议按自己的 schema 设计；云端多租户/预算网关从第一天进架构。
   - **路线 B（替换 ORCA）**：Rust runtime 先兼容 ORCA 的 RPC/CLI，保留现有 Electron/React UI，逐域替换（strangler）；稳定后再考虑换 Tauri。
3. ORCA 已有可复用的 Rust 基础：`native/orca-terminal-host`、`native/orca-sidecar`、`native/windows-agent-hook`、`native/windows-cli-launcher`（Rust 1.101、edition 2021、release 用 LTO + strip + `trim-paths`、clippy 禁止 `dbg!/todo!/unimplemented!/undocumented_unsafe_blocks/mem_forget/rc_mutex`）。这些是起点，不是全部。
4. 关键技术选型：tokio + axum/tokio-tungstenite + serde/schemars + rusqlite（本地）/sqlx+Postgres（云）+ gix/portable-pty + agent-client-protocol（ACP）+ rmcp（MCP）+ wasmtime（插件）+ tracing/OTel。
5. 最容易踩的坑：范围爆炸（ORCA 有 ~50 个 runtime part、数百 RPC 方法、462 条 CLI 命令、~50 种 Agent）、重写 UI、provider 协议漂移、async 中做阻塞操作、SQLite 多写者、Windows/macOS 平台差异、预算并发超支。

---

## 1. 重写边界与目标形态

### 1.1 分层：重写什么，保留什么

| 层 | 建议 | 理由 |
|---|---|---|
| Runtime / daemon（`orcad`） | **Rust 重写** | 唯一事实源：状态机、存储、权限、调度；Rust 的内存安全、单二进制、性能与可控并发收益最大 |
| CLI（`orca`） | **Rust 重写** | 薄壳 + 类型安全 schema；单二进制启动快（目标 < 50ms）；易于分发给 Agent 自用 |
| Provider 适配（ACP / Codex app-server / Claude SDK / PTY） | **Rust 重写** | 进程管理与协议解析是 Rust 强项；用 trait 隔离异种协议 |
| 编排（Run/Task/DAG/Mailbox/Gate/Lease） | **Rust 重写** | 高并发状态机 + 数据库事务 + fencing，Rust 类型系统能固化不变量 |
| 终端 / PTY host / 文件监听 | **Rust**（ORCA 已是） | 原生 helper 已有实现可复用/扩展 |
| 本地用量扫描 / 统计 | **Rust**（可选） | 作为辅助对账，不替代网关计量 |
| 云端控制面 / 模型网关 / 预算账本 | **Rust** | 高并发、强制限流、账本事务；与 runtime 共用 proto/domain crate |
| Desktop UI | **保留 TS**（Electron 或 Tauri 2 WebView） | 生态与开发效率；UI 只是 runtime 的投影 |
| Web / Mobile UI | **保留 TS / React Native** | 与桌面共用 RPC 协议即可 |
| Agent 自身内核（模型循环/工具） | **不自研**（除必要网关与编排） | 直接接 ACP/Codex app-server/SDK；避免重复造轮子 |

### 1.2 两种交付形态

- **A. 新平台（greenfield）**：Rust workspace 从零搭建，含本地 runtime + 云端 cell；适合「团队多人多 Agent + token 治理」产品。
- **B. ORCA 替换（strangler）**：先写 Rust `orcad` 兼容 ORCA 的 RPC（方法名、参数、结果 schema、unix socket/named pipe、元数据文件）；旧 UI 不变。按域逐个切换（session → provider → terminal → orchestration → bots）；每个域可回退到旧 runtime。

**推荐组合**：新平台按 A 的架构设计，但协议/数据模型可兼容 ORCA 的核心概念（session/run/task/dispatch/message/gate），方便导入迁移。

### 1.3 目标进程拓扑

```
Clients                                   Control Plane（可选，云端）
 ├─ Desktop UI (Electron/Tauri, TS)        ├─ API Gateway（OIDC/RBAC）
 ├─ CLI (Rust)                             ├─ 预算/策略/目录/审计
 ├─ Mobile / Web (TS)                      └─ 计费/价格表
 └─ Paired remote runtime
                │ 本地：Unix socket / named pipe（NDJSON）
                │ 远端：WSS + 配对 + E2EE
                ▼
        Rust Runtime (orcad)  ── 单进程，多 actor
         ├─ RPC Server + Schema Registry + Policy
         ├─ Session Manager（会话 actor + Journal）
         ├─ Orchestrator（Run/Task/Lease/Mailbox/Gate）
         ├─ Provider Supervisors ──► Agent 子进程（ACP / app-server / SDK sidecar / PTY）
         ├─ Terminal Daemon ──► orca-terminal-host（PTY）
         ├─ Worktree/Git（gix + git CLI fallback）
         ├─ Storage（SQLite WAL / Postgres）+ Artifact Store
         └─ Usage/Budget（本地限额；云端由 Model Gateway 强制）
```

进程职责与 ORCA 现有架构一致（见 `docs/ARCHITECTURE.md`）：runtime 拥有项目/工作区/终端/Agent 状态；终端 daemon 独立于 app 生命周期；PTY host 只负责 PTY 与子进程；`orca-provider-exec` 类包装器负责进程清理与身份注入。

---

## 2. Cargo Workspace 与 crate 划分

### 2.1 Workspace 结构

```
rust-workspace/
├─ Cargo.toml                 # workspace, resolver = "2"/"3", shared deps + lints
├─ rust-toolchain.toml        # pin stable toolchain, clippy, rustfmt
├─ crates/
│  ├─ orca-proto/             # wire envelope, method registry, capabilities, errors, schema gen
│  ├─ orca-domain/            # pure domain: IDs, entities, state enums, invariants（无 IO）
│  ├─ orca-journal/           # event model, append/replay/snapshot/compaction
│  ├─ orca-store/             # repository traits + SQLite 实现（+ feature "pg"）
│  ├─ orca-policy/            # capability, callers matrix, approval engine, RBAC/ABAC
│  ├─ orca-session/           # session manager, context budget, compaction, provider switch
│  ├─ orca-provider/          # trait + normalized events
│  │  ├─ orca-provider-acp/
│  │  ├─ orca-provider-codex/
│  │  ├─ orca-provider-claude/   # sidecar bridge
│  │  └─ orca-provider-pty/
│  ├─ orca-orchestrator/      # run/task/dispatch/mailbox/gate/recovery
│  ├─ orca-runtime/           # composition root, RPC dispatch, subscriptions, bincs
│  ├─ orca-ipc/               # local socket/named pipe, WS, framing, auth
│  ├─ orca-cli/               # clap-based CLI（bin: orca）
│  ├─ orca-terminal-host/     # PTY host（可基于 ORCA native）
│  ├─ orca-sidecar/           # file watch 等 native helper
│  ├─ orca-git/               # worktree、status、diff、hooks（gix + git fallback）
│  ├─ orca-sandbox/           # 进程树、rlimits、landlock/seccomp/Job Objects/容器
│  ├─ orca-tools/             # 内置工具（fs/shell/apply_patch）+ MCP client
│  ├─ orca-plugin/            # wasmtime component host + capabilities
│  ├─ orca-usage/             # usage 归一化、价格、聚合（本地/网关共用）
│  ├─ orca-budget/            # 预算层级、预留/结算（本地与云端共用逻辑）
│  ├─ orca-model-gateway/     # 云端：LLM 出口、SSE、限流、预留、计量
│  ├─ orca-cloud-control/     # 云端：auth/RBAC、预算策略、目录、审计 API
│  ├─ orca-telemetry/         # tracing/OTel/metrics
│  └─ orca-testkit/           # fakes、fixtures、状态机测试工具
├─ apps/
│  ├─ desktop/                # TS UI（Electron 或 Tauri 2）
│  ├─ web/                    # 浏览器客户端
│  └─ mobile/                 # React Native（可选）
└─ cloud/                     # 云部署（Terraform/K8s），独立发布节奏
```

**依赖方向（禁止反向/循环）**：

```
proto → domain → {journal, policy}
domain → store(traits) → store-sqlite/store-pg
domain → orchestrator；proto/domain → provider trait → provider impls
runtime 仅做装配：把各 crate 的 part 按顺序构建（借用 ORCA 的 part/contract 思路）
```

规则：

- `orca-domain` 不依赖 tokio、sqlx、axum、Tauri；只放状态与不变量，可用 `#[cfg(test)]` 做纯逻辑测试。
- `runtime` 不直接写 SQL（经 store trait）也不过 provider 私有协议（经 provider trait）。
- `orca-proto` 是前后端唯一契约源，禁止手写第二份 TS 类型。

### 2.2 Workspace Cargo 配置示例

```toml
# Cargo.toml
[workspace]
resolver = "2"
members = ["crates/*"]

[workspace.package]
edition = "2024"
rust-version = "1.85"
license = "MIT"

[workspace.dependencies]
tokio = { version = "1", features = ["rt-multi-thread", "macros", "net", "io-util", "process", "signal", "sync", "time", "fs"] }
tokio-util = { version = "0.7", features = ["rt"] }
serde = { version = "1", features = ["derive"] }
serde_json = "1"
schemars = "1"
thiserror = "2"
anyhow = "1"
tracing = "0.1"
tracing-subscriber = { version = "0.3", features = ["env-filter", "json"] }
uuid = { version = "1", features = ["v7", "serde"] }
chrono = { version = "0.4", features = ["serde"] }
rusqlite = { version = "0.44", features = ["bundled"] }   # 版本以当日 crates.io 为准
sqlx = { version = "0.9", features = ["postgres", "runtime-tokio-rustls", "migrate", "uuid", "chrono", "json"] }
axum = "0.8"
tokio-tungstenite = "0.28"   # 以当日为准
clap = { version = "4", features = ["derive", "env"] }
portable-pty = "0.9"
gix = "0.91"                 # 复杂操作仍走 git CLI
agent-client-protocol = "5"  # ACP
rmcp = "3"                   # MCP
wasmtime = "52"
cedar-policy = "4"           # 或 regorus（OPA/Rego）
rust_decimal = "1"
governor = "0.10"
secrecy = "0.10"
zeroize = "1"
opendal = "0.60"
tracing-opentelemetry = "0.32"
opentelemetry-otlp = "0.30"
```

```toml
# 根 Cargo.toml 的 lint（对齐 ORCA 现有 native crates）
[workspace.lints.clippy]
all = { level = "warn", priority = -1 }
dbg_macro = "deny"
todo = "deny"
unimplemented = "deny"
undocumented_unsafe_blocks = "deny"
mem_forget = "deny"
rc_mutex = "deny"

[workspace.lints.rust]
unsafe_code = "deny"          # 需要 unsafe 的 crate 单独 #[allow]，并写 SAFETY 注释
missing_docs = "warn"
```

Release profile 对齐 ORCA：`lto = true`、`codegen-units = 1`、`strip = true`、`panic = "abort"`（runtime 若需要 panic 捕获恢复可用 `unwind`）、`trim-paths = "object"`（Rust 1.101+）。

工具链固定 `rust-toolchain.toml`（stable，含 clippy/rustfmt）；CI 使用 `cargo nextest` + `cargo clippy -D warnings` + `cargo fmt --check`。

### 2.3 领域模块划分（对应 ORCA 的 runtime parts）

ORCA 的 runtime 由约 50 个 named part 组成（每 part 一对 `*-contract.ts` / `*-part.ts`，按依赖顺序装配）。Rust 版直接映射成 crate 内模块与显式构造函数，不引入运行时 DI 反射：

| 模块/part | 职责 | 依赖 |
|---|---|---|
| `rpc` | 方法注册、schema 校验、权限/caller 矩阵、dispatcher、订阅 | proto, policy |
| `config` | 分层配置、默认值、热生效字段白名单 | domain |
| `store` | SQLite/Postgres、迁移、outbox、幂等表 | domain |
| `journal` | session/run 事件流，replay/projection | domain, store |
| `sessions` | provider handle、lease、resume/fork/switch | journal, provider |
| `providers` | 子进程监管、环境清理、协议适配 | sessions |
| `terminals` | PTY handle、scrollback、attach/detach | ipc |
| `git_worktrees` | worktree 生命周期、diff、状态 | store |
| `orchestration` | runs/tasks/dispatch/mailbox/gates | store, journal |
| `policy` | capability、caller 矩阵、审批、审计 | — |
| `automations` | cron/事件触发、运行历史、隔离会话 | orchestration, sessions |
| `bots` | SOUL/MEMORY、群组、工具授权 | sessions, policy |
| `usage` | 本地统计/对账、账本查询 | journal/store |
| `plugins` | wasm host、权限清单、安装审批 | policy |
| `artifacts` | 内容寻址存储、保留策略 | opendal/local |
| `hooks` | 生命周期 hook 注册与调用（策略端口） | policy |
| `telemetry` | tracing/metrics/audit 出口 | — |

**原则**：像 ORCA 一样「运行时服务本身无状态，状态在各 part」；每个 part 显式接收依赖并返回结果；禁止 part 之间隐式全局单例。

---

## 3. 关键技术选型与理由

### 3.1 异步与并发

| 需求 | 选型 | 理由/注意 |
|---|---|---|
| 运行时 | `tokio`（multi-thread） | 生态标准；配置 worker 数与栈 |
| 取消 | `tokio_util::sync::CancellationToken` + `TaskTracker`/`JoinSet` | 请求 deadline 沿调用链传播；supervisor 关闭所有子任务 |
| 通道 | `tokio::sync::{mpsc, oneshot, watch, broadcast}` | `mpsc` 有界做背压；`watch` 推最新状态；`broadcast` 只用于可丢的进度事件 |
| 共享状态 | **actor + 单写者**；只读快照用 `Arc`/`arc-swap` | 避免 `Mutex<…>` 跨 `await`、避免锁竞争 |
| 阻塞操作 | `tokio::task::spawn_blocking`（rusqlite、文件、同步加密） | 严禁在 async 里做同步 IO |
| 锁 | `parking_lot` 只用于极短临界区；不跨 await | clippy 禁止 `std::sync::Mutex` 持锁 await |
| 遗忘/泄漏 | 每个 actor 有 `shutdown`；测试用 `cargo nextest` + `loom`（可选） | 并发错误优先用状态机/actor 消除 |

**并发模型约定**：

- Session actor 是会话内唯一写者：命令通过 `mpsc::Sender<SessionCmd>` 进入，状态由 actor 独占；查询用 `oneshot` 返回值。
- 编排调度器为单写 actor（或按 run 分片），数据库事务短小，**不在事务中做网络/子进程等待**。
- 网络/进程监管在独立 task，结果通过消息回报 actor；超时用 `tokio::time::sleep` + `select!`（绑定 `CancellationToken`）。

```rust
// 会话 actor 骨架
pub enum SessionCmd {
    SendInput { turn_id: TurnId, input: TurnInput, reply: oneshot::Sender<Result<()>> },
    Cancel { turn_id: TurnId, reply: oneshot::Sender<Result<()>> },
    ProviderEvent(ProviderEvent),
    Shutdown { reply: oneshot::Sender<()> },
}

async fn run_session_actor(
    mut rx: mpsc::Receiver<SessionCmd>,
    mut state: SessionState,
    journal: Arc<dyn Journal>,
    provider: Arc<dyn AgentProvider>,
) {
    while let Some(cmd) = rx.recv().await {
        match cmd {
            SessionCmd::SendInput { turn_id, input, reply } => {
                let r = state.begin_turn(turn_id, input);
                // 先落事件，再投递（或先投递再补偿；按语义选择，但需幂等）
                let _ = journal.append(&state.events_pending()).await;
                let r = r.and_then(|_| provider.send(&state.handle, input));
                let _ = reply.send(r);
            }
            SessionCmd::ProviderEvent(ev) => {
                state.apply(ev); // 纯状态迁移
                journal.append(&state.events_pending()).await.ok();
            }
            SessionCmd::Cancel { .. } => { /* ... */ }
            SessionCmd::Shutdown { reply } => { let _ = reply.send(()); break; }
        }
    }
}
```

### 3.2 序列化与协议

- **serde + serde_json**（必要时 `simd-json` 只做读侧优化，不先上）；`schemars` 生成 JSON Schema；`ts-rs`（或 `typeshare`）生成 TS 类型。
- **JSON-RPC 风格的自定义信封**（与 ORCA 兼容/相似）优于直接套 JSON-RPC 2.0：需要能力协商、方法权限矩阵、幂等 request id、staged reply、流式事件。HTTP/云内调用可用 `jsonrpsee` 或 `tonic`。
- **Web**：axum（HTTP/WS）；**本地 IPC**：`interprocess` 或 `tokio::net::UnixListener` + Windows named pipe（`tokio::net::windows::named_pipe` / interprocess）。
- **TLS**：rustls（云网关/WS）；**E2EE**：可用 `snow`（Noise）或 `crypto_box`/`xsalsa20poly1305` + `aes-gcm`，配对时交换设备公钥。
- **Schema 流程**：

```
orca-proto (Rust types + #[derive(JsonSchema, TS)])
  ├─► JSON Schema（docs/agent-context / 参数校验）
  ├─► TS 类型（apps/*/src/generated/proto.ts）
  └─► CLI --help / agent-context --json（由方法表生成）
CI：生成物与提交内容一致（cargo run --bin gen-schema -- --check）
```

### 3.3 存储

| 场景 | 选型 | 说明 |
|---|---|---|
| 本地单机 runtime | **SQLite（rusqlite bundled）+ WAL** | 单进程单写者；`journal_mode=WAL`、`foreign_keys=ON`、`busy_timeout`；写用短事务；读可并发 |
| 本地对象/附件 | 内容寻址目录（blake3）+ `opendal`（可切 S3） | 大文件/工具输出落 artifact，DB 只存元数据 |
| 云端 | **Postgres（sqlx）+ 分区** | `tenant_id` 前缀；事务与行级约束；迁移用 sqlx migrate / refinery |
| 云缓存/限流 | Redis（Lua 原子脚本）或 Postgres 条件更新 | 预算计数器可用 DB 原子 UPDATE 起步，规模上来再上 Redis |
| 分析 | 初期 Postgres 汇总表；量大再 ClickHouse | 不要第一天引入双写复杂度 |

**Rust 存储约定**：

- 本地 SQLite 只用 **runtime 进程**写入；CLI 只走 RPC，不直连 DB（避免多写者撕裂，ORCA 的 `flock` 教训）。
- 所有状态变更「DB 事务 + outbox 事件」同事务提交；dispatcher 发送 outbox；consumer 幂等。
- 迁移文件版本化；升级前自动备份；不支持原地降级（提供导出/回滚流程）。
- 时间统一 UTC；金额用 `rust_decimal`（不要 f64）；ID 用 UUIDv7（时间有序）或 ULID。

### 3.4 进程与终端

- `portable-pty`（Unix PTY / Windows ConPTY）；终端 daemon 独立进程，app 退出不杀 shell（对齐 ORCA）。
- 子进程监管用 `process-wrap` 或自研：Unix `setsid` + 进程组 + `killpg`；Windows **Job Object**（`windows-sys`）保证杀进程树；超时与最大输出限制。
- `orca-process-query` 类功能（进程树、资源占用）用 `sysinfo` + 平台 API；`notify` 做文件监听（ORCA 已有 `orca-sidecar`，可直接迁移/扩展）。
- PTY 流量用批量帧 + 背压；scrollback 持久化在 daemon；大输出不要进 runtime 事件日志。

### 3.5 Git / worktree

- 读操作（status、diff、log、worktree 列表）用 **gix**；复杂写操作（rebase、merge 冲突、cherry-pick、worktree add/remove）优先调 **git CLI** 并解析 `--porcelain=v2`——现实且不易踩边缘语义（ORCA 本身也用 git CLI 辅助）。
- worktree 生命周期：`create/lock/remove` 需校验活跃终端、未提交改动、未合并/未推送，默认只读扫描列出候选，人工/显式 `--apply` 才删除。
- 合并策略：单 owner 写入 + 合并由显式流程处理；禁止多 agent 并发写同一目录。

### 3.6 网络/云

- HTTP：`axum` + `tower` 中间件（auth、限流、超时、tracing）；客户端 `reqwest`（rustls）。
- WebSocket：`axum::extract::ws` / `tokio-tungstenite`；事件流带 `seq` + `resume cursor`。
- 云内 RPC：`tonic`（gRPC）可选；对外仍 HTTP/WS（浏览器/移动友好）。
- 对象存储：`opendal`（fs 本地、S3 云）。
- 鉴权：`openidconnect`（OIDC 验证/刷新）、`jsonwebtoken`（内部委托 token，短时 + scope 子集）；SCIM 用 axum handler。
- SSH/远端：`russh`（客户端/服务端）或直接调用系统 `ssh`（保守）；ORCA 用 ssh2；Rust 版先调用系统 ssh + 代理转发，再视需要 `russh`。
- 容器/microVM：`bollard`（Docker API）起步；Firecracker 用其 HTTP API 或 `firecracker` crates/firepilot 生态（自建编排）。

---

## 4. 协议设计（wire 契约）

### 4.1 请求/响应信封

```rust
use serde::{Deserialize, Serialize};

#[derive(Serialize, Deserialize)]
pub struct Request {
    pub v: u16,                                  // 信封版本
    pub id: String,                              // 本次请求唯一 id（UUIDv7）
    pub method: String,                          // e.g. "worker.start"
    pub params: serde_json::Value,               // 由方法 schema 校验
    #[serde(default)]
    pub client_capabilities: Vec<String>,        // ["staged-reply.v1", ...]
    #[serde(default)]
    pub contract_version: Option<u32>,
    #[serde(default)]
    pub request_id: Option<String>,              // 幂等键（变更类必须）
    #[serde(default)]
    pub deadline_ms: Option<u64>,
}

#[derive(Serialize, Deserialize)]
#[serde(tag = "ok", rename_all = "snake_case")]
pub enum Response {
    #[serde(rename = "true")]
    Ok { id: String, result: serde_json::Value },
    #[serde(rename = "false")]
    Err { id: String, error: RpcError },
}

#[derive(Serialize, Deserialize)]
pub struct RpcError {
    pub code: ErrorCode,          // enum，序列化为 snake_case
    pub message: String,
    pub data: serde_json::Value,
    pub next_steps: Vec<String>,
}
```

- **错误码固定语义**（与 CLI 退出码映射）：`invalid_argument`、`permission_denied`、`not_found`、`conflict`、`timeout`、`unavailable`、`method_not_found`、`capability_unsupported`、`budget_exhausted`、`rate_limited`、`internal`。
- **能力协商**：客户端在连接时声明 capabilities，服务端按方法表校验；未知/不支持的能力返回 `capability_unsupported`，不静默降级。
- **幂等**：`request_id` 唯一约束在 `idempotency_keys` 表；重复请求返回首次结果；变更操作未带 `request_id` 直接拒绝（或由 CLI 自动生成）。
- **staged reply**：大结果（日志、diff、transcript）返回 `{ "staged": true, "stageId": "...", "nextOffset": ... }`，客户端按块拉取；避免单帧过大。
- **流式**：`subscribe` 建立事件流（WS/管道），事件带 `seq` 和 `stream_id`；断线可从 `resume_from` 续传；慢客户端超限断开，不阻塞全局。
- **本地传输帧**：NDJSON（一行一帧，最大 1–4MB；大内容走 staged）或 `u32` 长度前缀；握手首包校验 `v` 与 token。
- **方法登记**：显式宏/构建器登记 `MethodSpec { name, params_schema, result_schema, permission, callers, streaming, idempotent }`；启动时构建索引，并生成 `agent-context` 目录（CLI、Agent 自发现）。
- **Caller 权限矩阵**（照 ORCA 思路）：每个方法声明对 `cli / desktop / phone / teammate / automation / subagent` 的准入；默认拒绝（whitelist）。这比单一 "auth" 更安全，也避免遗漏。

### 4.2 版本与兼容

- 信封 `v`、`contract_version`、provider 协议版本分层；**只做加法**：新增可选字段/方法，不删改语义；删除走弃用期 + 能力门。
- 未知字段忽略（`serde` 默认）；未知方法 `method_not_found`；参数校验失败返回 `invalid_argument` 附路径。
- schema 快照测试：`gen-schema --check` 与 TS 生成物必须与提交一致。

### 4.3 本地连接与身份

- socket 元数据文件（如 `runtime.json`）仅所有者可读（0600），目录 0700；socket 对端校验（Unix `SO_PEERCRED`/uid，Windows pipe ACL/SID）。
- CLI 取得 token：从 runtime 元数据读取短期 token（不打印、不进 URL/argv）；或直接依赖 socket 权限 + peer uid。
- **Source fence**：runtime 给 Agent 子进程注入环境变量时，清理继承的 runtime 身份变量（如 `ORCA_*`）；CLI 调用的身份由 runtime 从连接上下文注入，不接受 flag 自报。

---

## 5. 状态模型与核心不变量

### 5.1 Session / Turn / Item

- Session：`id`、`provider`、`model`、`workspace`、`cwd`、`permission_profile`、`status`、`provider_handle`、`lease_owner/generation`。
- Turn：`session_id`、`turn_id`、`input`、`status`、`usage`、`started_at/finished_at`。
- Item/Event：append-only；类型 `user_message | agent_message_chunk | thought_chunk | tool_call | tool_result | approval | file_change | subagent | context_usage | compaction | limit_reached | error`。
- 不变量：一个 session 同时只有一个 write lease 持有者（`lease_owner` + `generation` 条件更新）；事件 seq 严格递增且无空洞；对同一 request_id 的状态迁移幂等。

### 5.2 Run / Task / Dispatch / Message / Gate（照 ORCA 编排模型 + tenant/预算字段）

- `runs`: `id, tenant_id, team_id, objective, coordinator, generation, status, budget_remaining...`
- `tasks`: `id, run_id, parent_id, deps(jsonb), spec, status(pending|ready|dispatched|completed|failed|blocked), result_ref`
- `dispatch_contexts`: `id, task_id, assignee, capability_hash, process_incarnation, depth, retry_of, failure_count, circuit_broken`
- `worker_dispatches`: `id, dispatch_id, state(starting|ready|start_unknown|failed|succeeded|stopping|stop_unknown|stopped|abandoned), effects, residual_resources, stage`
- `messages`: `id, run_id, sender, recipient, kind(status|dispatch|worker_done|handoff|question|decision_gate|heartbeat), priority, thread_id, status, seq, created_at`
- `deliveries`: `id, mailbox, message_id, consumer_generation, state(outstanding|acked|expired)`；唯一约束：每个 mailbox 最多一条 `outstanding`（SQLite 部分唯一索引 / Postgres 同）；`consumer_generation` fencing 使旧 delivery 失效。
- `decision_gates`: `id, run_id, task_id, kind, status(pending|resolved|timeout), resolved_by, resolved_at`。
- `dispatch_contexts.depth` 默认 1；超过 `max_depth`（如 2）拒绝；`failure_count` 超阈值置 `circuit_broken`。

**Rust 类型系统固化**：

- 状态用 enum（`#[serde(tag = "state")]`）+ 迁移函数只允许合法转移；禁止用 `String` 状态。
- ID 用 newtype：`RunId(Uuid)`、`TaskId(Uuid)`、`SessionId(Uuid)`，避免混用。
- `deps` 解析为 `Vec<TaskId>` 并校验引用存在；DAG 环检测在创建时完成。
- 所有条件更新用 `UPDATE ... WHERE status = ? AND generation = ?`，检查 `rows_affected() == 1`；否则返回 `conflict` 并重读，而不是盲目覆盖。

### 5.3 编排调度骨架

```rust
// 调度器 tick（每 run 或全局单个 actor；单写者）
async fn scheduler_tick(state: &OrchestratorState, store: &dyn Store) -> Result<()> {
    // 1. 领取到期 lease（原子 UPDATE ... WHERE status='queued' AND due_at <= now LIMIT n）
    // 2. 检查深度/并发/预算/失败计数 → 决定 dispatch
    // 3. 对每个 ready task：创建 dispatch_context + worker_dispatch，写入 outbox
    // 4. outbox dispatcher 负责启动 worker 进程（进程启动在事务外）
    // 5. 超时扫描：expire lease、标记 stop_unknown/abandoned、回收预算
    // 6. 失败处理：failure_count += 1；超阈值 circuit_broken；必要时创建 decision_gate
    Ok(())
}
```

**恢复语义**（启动时）：

1. 读取 `worker_dispatches` 中 `starting/ready/stop_unknown` 记录；
2. 用 `process_incarnation`（pid + 启动时间/随机 token）核对实际进程；不存在或已不是同一实例 → 标记 `abandoned`；
3. 回收其未结算预算 lease、释放 delivery；把需要人工决定的任务挂起在 `decision_gate`；
4. 重放 outbox 中未发送事件；幂等消费。

---

## 6. Provider 适配层

### 6.1 统一 trait 与事件

```rust
#[async_trait::async_trait]
pub trait AgentProvider: Send + Sync {
    fn id(&self) -> ProviderId;
    fn capabilities(&self) -> ProviderCapabilities; // resume, fork, permission, tools, usage, contextWindow...
    async fn start(&self, ctx: StartContext) -> Result<ProviderHandle>;
    async fn prompt(&self, handle: &ProviderHandle, input: TurnInput) -> Result<()>;
    async fn cancel(&self, handle: &ProviderHandle) -> Result<()>;
    async fn respond_permission(&self, handle: &ProviderHandle, req_id: &str, decision: PermissionDecision) -> Result<()>;
    async fn shutdown(&self, handle: ProviderHandle) -> Result<()>;
    fn subscribe(&self, handle: &ProviderHandle) -> broadcast::Receiver<ProviderEvent>;
}

pub enum ProviderEvent {
    TurnStarted { turn: TurnId },
    MessageDelta { turn: TurnId, text: String },
    ThoughtDelta { turn: TurnId, text: String },
    ToolCall { turn: TurnId, call_id: String, name: String, args: serde_json::Value },
    ToolResult { turn: TurnId, call_id: String, ok: bool, preview: String, artifact: Option<ArtifactRef> },
    PermissionRequested { request_id: String, tool: String, detail: serde_json::Value },
    ContextUsage { used: u64, window: u64, category: ContextCategory },
    Usage { input: u64, cached_input: u64, cache_write: u64, output: u64, cost: Option<Decimal> },
    LimitReached { kind: LimitKind, resets_at: Option<DateTime<Utc>> },
    TurnCompleted { turn: TurnId, stop_reason: StopReason },
    Error { message: String, retryable: bool },
}
```

- 统一归一化后再写 journal；**provider 原始载荷另存**（artifact/raw event）以便调试与回放。
- 能力声明用于 UI 与编排（例如不支持权限交互的 provider 禁止需要审批的工具）。

### 6.2 ACP 适配（首选，覆盖 omp / opencode 等）

- 使用 `agent-client-protocol` crate（Zed 维护，当前 5.x）；客户端侧：启动子进程（stdio）、`initialize`、`session/new`、`session/prompt`、`session/cancel`、`request_permission`、MCP 能力协商。
- 事件映射：`session/update` → `MessageDelta / ThoughtDelta / ToolCall / ToolResult`；`tool_call_update` 包含状态与内容；权限请求阻塞直到决策（超时按策略拒绝）。
- 监督：子进程在 process host 下；崩溃 → 会话标记 `provider_exited`，允许 resume（若 provider 支持）或提示用户。
- 用录制 transcript 做契约测试（成功/失败/权限/取消/上下文超限）。

### 6.3 Codex app-server 适配

- 启动 `codex app-server` 子进程（JSON-RPC over stdio）；`initialize` 带 `clientInfo: { name: "orca-runtime", title: "Orca Runtime", version }`；校验返回的 server capabilities。
- 失败分类要细：CLI 不存在、不支持 app-server、handshake early-exit、RPC error、握手后进程未退出（ORCA 已有对应分类），便于 UI 给出可操作错误。
- thread/turn 生命周期、审批请求、模型/effort 设置、hook 信任状态管理（若需要）。

### 6.4 Claude 适配（sidecar 桥）

- **不要用 Rust 重写 Claude Agent SDK**：SDK 是 TS 生态且与 Anthropic 账号/工具强耦合。
- 方案：打包一个小型 Node/TS sidecar（`claude-bridge`），输入/输出走 JSON-RPC over stdio（或 unix socket），由 Rust supervisor 管理；event 归一化到 `ProviderEvent`。
- 若只需纯模型对话（无 Claude Code 工具），可直接用 Anthropic Messages API（`reqwest` + SSE），但会失去 Claude Code 的文件/命令/权限体系——按产品定位选择。
- 账号/限额：保留 Claude 的 `5h/7d/credits` 窗口映射到 `LimitReached`。

### 6.5 PTY 兜底

- `portable-pty` 启动任意 Agent CLI；按 CLI 配置提示注入（argv/flag/stdin）、就绪信号与信任预检；标注 `capabilities = { structured: false }`。
- 仅作为过渡/兜底；核心编排与预算治理不应依赖屏幕解析。

### 6.6 Provider 子进程治理

- 子进程 env 白名单 + source fence（清除上层 runtime 身份变量）；密钥仅通过受控通道传入（短期 token 或 fd），不进日志。
- 超时/取消：先发协议 cancel，再 wait 超时，再杀进程组/Job Object，最后标记 abandoned；每一步记录到 journal。
- 资源限额：Linux cgroup v2 / rlimit；Windows Job Object（CPU/内存/进程数）；macOS rlimit + 进程组。

---

## 7. 会话上下文与压缩

- 计量：`used = input_tokens + cache_write_tokens + cache_read_tokens`（与 ORCA 的 `contextTokensFromUsage` 一致）；窗口来自 model catalog。
- 阈值：`auto_compact_at_tokens`（可配百分比，如 80%）；原子压缩步骤 = 生成摘要 → 写 `compaction` 事件 → 新上下文从摘要 + 最近轮次重建；保留可审计的原始 transcript。
- 预算：每次请求预留 `max_output_tokens`；网关/本地限额阻断时返回明确错误，不偷偷截断。
- 大输出：工具结果超过阈值（如 64KB）写 artifact，模型只看到引用/摘要；避免上下文污染。
- Provider switch：保留 canonical transcript，重建目标 provider 历史；记录能力差（如失去 permission 事件）。
- 续跑：lease + generation 确保只有一个 runtime 实例写入同一 session；重连后按 `seq` 续传客户端事件。

---

## 8. 权限、安全与沙箱

### 8.1 本地信任模型

- runtime 是本地信任根；socket 权限 + peer uid/SID + 短期 token；不接受任意网络绑定（默认 loopback / unix socket）。
- CLI/Agent 身份由 runtime 注入与校验；**不要**让 Agent 通过参数/环境变量自称身份。
- 多用户/多客户端（手机/teammate）：`callers` 矩阵 + 配对准入 + scoped token；默认拒绝。

### 8.2 审批与策略

- 本地起步：Rust enum 策略（allow/ask/deny）按工具 + 路径/命令模式；再将策略外置到 Cedar（`cedar-policy`）或 Rego（`regorus`）。
- 审批对象绑定：`tool_call_id` + 参数摘要（hash）+ 过期时间；approval 不能复用到另一个调用；deny 优先于缓存批准（吸取 ORCA/Skill 中 `ask` 被自动批准绕过的教训）。
- 策略/审批/hook 决定全量写审计日志（append-only；与业务表分离）。

### 8.3 沙箱

- Linux：`landlock`（文件系统/网络限制）+ `seccomp`（系统调用白名单，可配合 `seccompiler`）+ 进程组；强隔离走容器（bollard）。
- macOS：`sandbox-exec`（可用但需评估）或 App Sandbox / 独立用户；代码签名与 Hardened Runtime。
- Windows：Job Object + AppContainer（受限令牌）+ ACL；不要依赖路径黑名单。
- 云端：每会话容器/microVM（Firecracker）；默认拒绝出站，仅放行模型网关/工具网关/DNS 白名单；工具网关统一代理外部 API。
- 插件：wasmtime Component Model；按需授予 host function（fs/net/env 均需 capability）；memory limit、epoch interruption/fuel 防死循环；插件签名 + 安装审批；升级需重新确认新增权限。

### 8.4 密钥与日志

- `secrecy`/`zeroize` 包装敏感字符串；错误信息/日志/tracing span 禁止打印 token/key/URL 用户信息。
- OS keychain（`keyring` crate）或云 KMS；本地文件只能 0600；仓库禁止存放凭据。
- 日志默认脱敏（正则 + 字段级），审计日志与运行日志分离。

### 8.5 供应链与发布

- `cargo deny`（许可证/漏洞/重复依赖）、`cargo audit`、`cargo vet`（可选审核）、`cargo machete`（未用依赖）；锁 `Cargo.lock`。
- 生成 SBOM（`cargo cyclonedx`）、可复现构建（`trim-paths`、固定工具链）。
- 更新签名（ed25519/minisign）+ macOS notarization + Windows code signing；Tauri updater 或自研 updater 都要验签。
- 许可证注意：ORCA 为 MIT（Copyright 2026 Lovecast Inc.）；复制其代码/配置需保留 copyright/license 文本，并在分发中附带。

---

## 9. 前端与前后端结合

### 9.1 Desktop shell 选择

| 方案 | 优点 | 代价 | 建议 |
|---|---|---|---|
| Electron（保留） + Rust runtime sidecar | UI 与生态不变；风险最低；先让 Rust 接管 core | 包体/内存高（Electron） | **路线 B 的首选** |
| Tauri 2（Rust） + TS WebView | 包体小、内存低、Rust 直接做 shell | WebView 差异（WKWebView/WebView2/WebKitGTK）；部分 API 需 Rust 实现；Linux 依赖 | 路线 A 或 B 稳定后迁移 |
| 全 Rust UI（Dioxus/Leptos/Slint/egui） | 无 Web 层 | 生态/富文本/终端/插件生态弱，开发慢 | **不推荐** |

Tauri 注意：

- 不要用 Tauri 3 alpha；用当前稳定 Tauri 2。
- Tauri commands 只做 shell（窗口、对话框、更新、系统集成）；业务请求全部经 runtime 协议（本地 IPC 或内嵌调用），保证 CLI/Web/桌面同源。
- 如果内嵌 runtime，用 `tauri::async_runtime` 启动 tokio runtime，注意退出与崩溃回收；也可保持 orcad 独立子进程（隔离更好、可共用 CLI 启动）。

### 9.2 协议客户端（TS）

- `orca-proto` 生成 `proto.ts`（类型）与薄客户端；renderer 通过 `window.api.rpc(method, params)`（Electron preload）或 WS。
- 订阅接口：`subscribe(stream, { resumeFrom })` 返回异步迭代器；断线自动重连 + cursor 续传。
- UI 特性按 `capabilities` 显示；`method_not_found` 显示“当前 runtime 不支持”而不是崩溃。
- 状态管理：服务端为唯一事实源；本地仅缓存投影；提交 mutation 后以服务端事件校正（乐观更新只用于输入草稿）。

### 9.3 Web / 移动

- 浏览器：OIDC 登录 → API Gateway（axum）→ 控制面 API + WS 事件；大文件用预签名 URL；会话 cookie HttpOnly + CSRF；不要把长期 token 放 localStorage。
- 移动：React Native 客户端复用同一协议（可生成 TS 客户端）；推送走 APNs/FCM 网关；远端连接可用 relay（设备出站 WS）+ E2EE。

---

## 10. 云端：模型网关、预算账本、多租户（Rust 重点）

> 详见 `docs/04-cloud-team-agent-token-governance.md`；这里给出 Rust 侧具体实现方案。

### 10.1 Model Gateway（每个请求强制经过）

```
Client/Agent ──► axum Gateway
   ├─ 认证/租户/委托 scope
   ├─ 限流（governor 本地 + Redis 分布式）
   ├─ 预算预留（atomic reserve）──► Budget Ledger（Postgres/Redis）
   ├─ 路由（model → provider，fallback/降级）
   ├─ 转发（reqwest + SSE 流式透传；parse usage final frame）
   ├─ 结算（settle actual usage；幂等 request_id）
   └─ usage_event 写账本（异步批量 + 同步兜底）
```

- 入口协议：OpenAI `/v1/chat/completions` 兼容 + Anthropic Messages 兼容 + 内部 gRPC/JSON；便于现有 Agent CLI 无改造接入（改 base_url）。
- 流式：原样转发 SSE 帧给客户端，同时 tee 解析 usage；provider 不返回 usage 时用 `tiktoken-rs`/`tokenizers` 本地估算并标记 `estimated=true`。
- 计费：`rust_decimal::Decimal`；价格表按 `effective_from` 版本化；cached input / cache write / output 分别定价。
- 幂等：`Idempotency-Key` 或内部 `usage_id = request_id` 唯一；重试复用同一 request id，避免重复扣费/漏记。
- 降级/路由：按预算策略（软限）换便宜模型或降 `max_tokens`；硬限返回 `budget_exhausted`（429 + `Retry-After`/reset 时间）。
- **Fail-closed**：账本/Redis 不可用 → 拒绝新请求（或只允许管理员白名单），不允许“先放行后补账”。

### 10.2 预算账本（Rust 类型 + SQL）

```rust
pub struct BudgetKey {
    pub tenant: TenantId,
    pub scope: BudgetScope,   // Org | Team(TeamId) | Project(ProjectId) | User(UserId) | Agent(AgentId) | Run(RunId)
    pub window: BudgetWindow, // Minute, Hour, Day, Week, Month, BillingCycle, Run
}

pub struct Reservation {
    pub id: Uuid,
    pub key: BudgetKey,
    pub amount: Decimal,      // 最坏情况预估
    pub expires_at: DateTime<Utc>,
}
```

Postgres 原子预留（简化）：

```sql
-- 计数器表：每个 (scope, window_start) 一行
UPDATE budget_counters
SET reserved = reserved + $1
WHERE scope_id = $2 AND window_start = $3
  AND spent + reserved + $1 <= limit;
-- rows_affected == 1 才能继续；否则返回 budget_exhausted/降级
```

结算：

```sql
UPDATE budget_counters
SET reserved = GREATEST(reserved - $reserve, 0),
    spent    = spent + $actual
WHERE scope_id = $1 AND window_start = $2;
-- 若 actual > reserve 且超限：记录 overrun；按策略阻断后续请求
-- lease 超时（sweeper）：reserved -= amount；写审计事件
```

- 层级预算：请求前按 **所有祖先 scope**（org→team→project→user→agent→run）都预留；任意一层失败即拒绝/降级；结算同步更新所有层。
- 窗口计数：用 `[window_start, window_end)` 的物化行 + 滚动窗口（如 5h/7d 账号窗口可用 `window_start` 对齐或滑窗表）；到期清理。
- 子 Agent：编排器把父 `run_id` 与剩余预算写入子任务上下文；网关校验子请求携带的 `run_id` 与 token 声明一致（由网关签发短期 budget token，子进程不能伪造）。
- 并发：Postgres 条件更新已可串行化单行；高并发热点用 Redis Lua 做预留，再异步落账，需处理 Redis 丢数据风险（用 durable stream 或定期对账）。预算属于钱：优先 DB 原子性，水平分片 `scope_hash`。

### 10.3 多租户与权限（Rust）

- 表结构所有行含 `tenant_id`；仓储层强制带上 tenant 过滤（类型上用 `TenantContext` 参数，不提供“无租户”查询 API）。
- RBAC/ABAC：`cedar-policy` 或 `regorus` 评估（Principal/Resource/Action/Context）；策略版本化 + 审计。
- OIDC：`openidconnect` 校验 ID/access token，映射到本地 user/team；SCIM 2.0 供企业同步用户。
- 委托令牌：human→agent 令牌带 `scope ⊆ user scopes`、`budget ≤ parent remaining`、`exp`；子 agent 再降权；不能自我提权。
- 审计：`audit_log` append-only（DB 触发器禁 UPDATE/DELETE 或仅 INSERT 角色），包含 actor、on_behalf_of、action、resource、decision、request_id。

### 10.4 云部署形态

- 控制面：无状态 axum 服务 + Postgres（多可用区）+ OIDC；部署用 K8s/ECS。
- 数据面 cell：每个 cell 有 runtime 池 + 网关 + 队列；cell 间隔离；租户按 cell 固定（数据驻留）。
- 会话运行时：Kubernetes Pod 或 microVM；挂载持久卷；空闲回收；预热池降低启动延迟。
- 事件/队列：NATS JetStream 或 SQS/Kafka；outbox → 发布器；消费幂等。
- 可观测：OpenTelemetry trace（requestId → run → task → worker → LLM request）+ Prometheus 指标 + 日志脱敏。

---

## 11. 测试、CI、性能与运维

### 11.1 测试体系

- **纯逻辑**：domain 状态机单测（合法/非法迁移）、`proptest` 不变量（fencing、DAG 无环、预算不为负、seq 连续）。
- **模型测试**：`proptest-state-machine` 对 orchestrator / session 做随机操作序列，对比参考模型。
- **协议契约**：schema 快照 + 生成 TS 一致性；请求/响应 fixture；错误码与退出码映射。
- **Provider 契约**：ACP/Codex 用录制 JSON-RPC transcript 回放（fakes 子进程）；真实二进制 smoke（CI 可选/有网络时）。
- **存储**：SQLite/Postgres 两实现跑同一套 repository 测试（testcontainers 或本地 PG）；迁移升级测试；损坏/恢复测试。
- **故障注入**：kill -9 worker、断 socket、DB busy、lease 过期、重复 request_id、磁盘满、时钟回拨（UTC）；校验恢复语义。
- **Fuzz**：`cargo-fuzz` 针对协议帧/JSON-RPC 解析器、provider 事件解析。
- **E2E**：CLI 对真实 daemon；Tauri/Web UI 用 Playwright；跨平台 CI（macOS/Linux/Windows）。
- **性能基准**：`criterion`/`divan`：本地 RPC 往返 p50/p95、journal 追加/回放、编排 tick、网关吞吐；目标：CLI 启动 < 50ms、本地 RPC p95 < 10ms、idle 内存（daemon）< 150MB。

### 11.2 CI 门禁

```
cargo fmt --check
cargo clippy --workspace --all-targets -- -D warnings
cargo deny check
cargo audit
cargo nextest run --workspace
cargo run -p gen-schema -- --check     # schema/TS 漂移
cargo build --release --target ...      # 交叉编译矩阵
```

- `cargo vendor`/离线缓存加速 CI；`sccache` 共享缓存；拆分慢测试（smoke / nightly）。
- 平台专属测试（Windows Job Object、ConPTY、macOS 签名）在对应 runner 上跑。

### 11.3 性能与编译期管理

- 编译时间：workspace 拆得适中（不要 100 个小 crate）；`sccache`；dev profile `opt-level=0` + 依赖 `opt-level=2`；feature gate 可选重型模块（`wasmtime`、`gix` 全功能、Postgres）。
- 运行时：避免不必要拷贝（`Bytes`/`Arc<str>`）；JSON 大对象走 artifact；PTY 输出批量；日志异步非阻塞（`tracing-appender`）。
- 内存：泄漏排查用 `dhat`/heaptrack；长时间会话注意 transcript 订阅缓冲（有界 + 丢弃/落盘）。
- 数据库：SQLite 事务批量写；避免 N+1；索引覆盖查询；WAL checkpoint 监控。

---

## 12. 迁移路线（从 ORCA / TS 到 Rust）

### 12.1 Strangler 策略

1. **兼容层**：Rust runtime 实现 ORCA 的本地 IPC（unix socket/named pipe、元数据文件）与 RPC 方法名/参数/返回 schema（可由 ORCA 的 `rpc-contract` 导出 JSON Schema 作为黄金样本）。旧 Electron UI 通过 preload 不改即可连上。
2. **双跑对比（shadow）**：同一组只读请求分别发旧 runtime 和新 runtime，diff 结果；差异按方法记录；切换前一轮“只读影子期”。
3. **数据迁移**：只读导入 ORCA SQLite/JSON（bots 目录、orchestration.db、settings）；**不原地修改旧库**；首次启动 Rust 时复制+迁移+备份；可一键回退旧二进制。
4. **按域切换开关**：`providers`、`terminals`、`orchestration`、`usage` 各自 feature flag/命令开关；出问题切回 TS runtime（保留旧 runtime 一个版本周期）。
5. **CLI 双实现**：旧 `orca` CLI 保留；Rust CLI 先作为 `orca-rs` 并行验证，再通过 `orca` 替换（或包装分发）；`agent-context` 保持同一命令目录。

### 12.2 阶段与工作量（粗估）

| 阶段 | 内容 | 验收 | 参考工期（2–3 Rust + 1 platform + 1 FE） |
|---|---|---|---|
| P0 spike | workspace、proto/schema 生成、本地 IPC、1 个 RPC、benchmark、CI | CLI→daemon 往返 < 10ms；schema 漂移门禁 | 1–2 周 |
| P1 core | orcad 进程/配置/日志/错误模型、SQLite store/journal、权限矩阵、CLI 基础命令 | 重启恢复；幂等；CLI 覆盖率（核心域） | 3–5 周 |
| P2 sessions+providers | session actor、ACP、Codex app-server、Claude bridge、PTY 兜底、usage/limit 事件 | 三种 provider 正常流式对话/工具/权限/取消；崩溃恢复 | 4–6 周 |
| P3 terminal+git+tool | terminal daemon、PTY host 集成、worktree/gix、hooks/skills、基础工具 | 终端断线重连；worktree 安全清理；工具审计 | 3–5 周 |
| P4 orchestration | runs/tasks/dispatch/mailbox/gate/lease/恢复 | 并发/嵌套/超时/崩溃测试全绿；消息不丢不重 | 4–6 周 |
| P5 usage+cloud（可选） | usage 账本、budget engine、Model Gateway、控制面 RBAC/OIDC | 预算不超支（压测）；账本与 provider 对账；租户隔离审计 | 8–12 周 |
| P6 收口 | UI 切接（Electron bridge 或 Tauri）、打包/签名/更新、跨平台、性能 | 全平台安装包；端到端验收；回滚演练 | 4–8 周 |

- **MVP（本地 runtime + CLI + 一个 provider）**：约 2–4 个月（小团队）。
- **完整本地工作台**（含终端/编排/插件）：约 5–8 个月。
- **团队云（多租户 + 网关 + 预算 + 计费）**：再 4–8 个月。
- 工期依赖功能裁剪：把 462 条 CLI/50 provider 全量对齐会显著加长；先做 20% 高频功能。

### 12.3 先迁移的高价值域（建议顺序）

1. `proto/ipc/cli`（骨架与契约）
2. `sessions + ACP provider`（拿下最通用的 Agent 协议）
3. `terminal host`（ORCA 已有 Rust 可复用）
4. `store/journal + session resume`
5. `Codex app-server / Claude bridge`
6. `orchestration`
7. `git worktree / bots / automations`
8. `usage/budget/gateway`
9. 其余连接器/插件/长尾 CLI

---

## 13. 风险清单与对策

| 风险 | 现象 | 对策 |
|---|---|---|
| 范围爆炸 | ORCA 有 ~50 parts、数百 RPC、几十个集成 | 优先域切片；显式“不做清单”；每个域有验收与开关；禁止一开始对齐全部命令 |
| 重写 UI 陷阱 | Rust UI 生态弱，团队耗时在 UI 细节 | UI 保留 TS；Rust 只做 shell 或 runtime |
| Provider 协议漂移 | Agent CLI 升级导致事件解析失败 | provider 适配层 + capability 检测 + 录制 transcript 契约测试；未知字段容忍；失败时明确降级/禁用 |
| async 死锁/阻塞 | 持锁跨 await、在 runtime 里做同步 IO | actor 模型、禁止 `std::sync::Mutex` 跨 await、`spawn_blocking`、clippy/审查清单 |
| SQLite 多写者 | 数据撕裂/`database is locked` | runtime 单写者；CLI 只走 RPC；WAL + busy_timeout；写事务短 |
| Windows/macOS 差异 | named pipe、ConPTY、Job Object、路径大小写、签名 | 平台抽象层 + 三平台 CI；先 Linux/macOS，再 Windows 成熟度门 |
| 预算并发超支 | 两个请求同时读到“还剩 1 美元” | 原子预留 + DB 条件更新/Redis Lua；预留 TTL 回收；压测验证；fail-closed |
| 依赖/供应链风险 | crate 崩溃/漏洞/许可 | `cargo deny/audit`；锁版本；少而稳的依赖；包装抽象便于替换 |
| Tauri WebView 差异 | 某些 API/终端/媒体行为异常 | 稳定后迁移；核心走协议；E2E 覆盖三平台 WebView |
| 编译时间/团队上手 | 编译慢、async 生命周期难看懂 | 适中 crate 数；避免宏魔法；显式依赖注入；文档与模板 |
| 合规/许可 | 复用 ORCA 代码需保留 MIT 声明 | 保留 LICENSE/版权；自研代码避免直接拷贝未知许可代码 |

---

## 14. 第一天可以落地的骨架

```bash
mkdir rust-orca && cd rust-orca
cargo new --lib crates/orca-proto
cargo new --lib crates/orca-domain
cargo new --lib crates/orca-store
cargo new --lib crates/orca-session
cargo new --lib crates/orca-provider
cargo new --lib crates/orca-orchestrator
cargo new --lib crates/orca-runtime
cargo new --bin crates/orca-cli
cargo new --bin crates/orcad
```

首个可验证闭环（P0 验收）：

1. `orcad` 启动并监听 Unix socket（macOS/Linux）或 named pipe（Windows），写出 0600 元数据文件（socket 路径 + 短期 token）。
2. `orca status --json` 通过 NDJSON 发 `status.get`，返回版本/pid/uptime/能力。
3. `orca-proto` 的 `gen-schema` 生成 JSON Schema 与 `proto.ts`；`--check` 在 CI 防止漂移。
4. 一个 session 骨架：`session.create` + `session.prompt` + 事件流 `subscribe`（先用 fake provider 回显）。
5. 压测脚本：本地 RPC 往返 p95 < 10ms；kill -9 后重启恢复会话状态（SQLite journal）。

验收命令（示例）：

```bash
cargo test --workspace
cargo clippy --workspace --all-targets -- -D warnings
cargo run -p gen-schema -- --check
cargo run -p orcad -- --help
```

---

## 15. 证据与参考

- ORCA 源码仓库 `docs/ARCHITECTURE.md`（进程表、runtime parts、RPC 方法/权限/callers、CLI 扩展点、端到端数据流）。
- ORCA 现有 Rust：`native/orca-terminal-host/`、`native/orca-sidecar/`、`native/windows-agent-hook/`、`native/windows-cli-launcher/`、`native/rust-toolchain.toml`、各 `Cargo.toml`（edition 2021、release LTO/strip/trim-paths、clippy 禁项）。
- ORCA 许可证：`LICENSE`（MIT，Copyright 2026 Lovecast Inc.）。
- 协议参考：ACP（`agent-client-protocol` crate / agentclientprotocol.com）、MCP（`rmcp` / modelcontextprotocol.io）、Codex app-server（ORCA 的 JSON-RPC 适配实现）、Claude Agent SDK（`@anthropic-ai/claude-agent-sdk`）。
- 其他分析：`docs/01-orca-implementation.md`、`docs/02-agent-cli-comparison.md`、`docs/03-cli-agent-frontend-design.md`、`docs/04-cloud-team-agent-token-governance.md`。
- 关键 crate（crates.io 2026-12-26 查询）：`agent-client-protocol 5.10.0`、`rmcp 3.17.0`、`portable-pty 0.9.0`、`cedar-policy 4.16.0`、`regorus 0.15.0`、`opendal 0.60.0`、`russh 0.67.1`、`gix 0.91.0`、`schemars 1.2.3`、`ts-rs 12.0.1`、`typeshare 1.0.5`、`governor 0.10.4`、`wasmtime 52.0.1`、`landlock 0.4.8`、`jsonrpsee 0.26.2`、`tiktoken-rs 0.12.1`、`axum 0.8.9`、`sqlx 0.9.1`、`rusqlite 0.44.0`、`tokio 1.55.0`。
  - 注：crates.io 当日 `tauri` 的 `max_version` 返回 3.0.0-alpha；生产建议使用最新的 **Tauri 2.x 稳定版**，不要用 alpha。
