---
title: "07 · 新手边学边做：Rust / Go 重写路线、开发与测试流程"
---


> 日期：2026-12-26
> 目标：给「Rust/Go 新手，想边学边做，重写 ORCA 类 Agent 平台」一条可执行的路线，含语言学习、开发工具、测试门禁、每周交付物与验收命令。
> 现状事实：本机已装 **Go 1.27.2**、`golangci-lint`、`air`；**未安装 Rust 工具链**（无 `rustc/cargo/rustup`）。

## 0. 先说结论

### 0.1 选 Go 还是 Rust

| 你的目标 | 推荐 | 理由 |
|---|---|---|
| 尽快做出可跑的东西（3–4 个月内有 MVP），且已有 Go 基础 | **Go** | 你已会 Go、本机已装 Go 工具；标准库强、编译快、并发模型简单；单机 daemon/CLI/HTTP/WS 都能快速交付 |
| 主要目标是学 Rust，愿意投入 1–2 个月打基础 + 2–3 个月做 MVP | **Rust** | 类型系统、无 GC、性能与内存安全上限高；但 ownership/async 学习曲线明显，第一版速度慢 |
| 长期做核心 runtime，追求最低资源占用与最强不变量 | **Rust**（可先 Go 验证产品） | 适合把状态机/协议/并发不变量固化在类型里；但仍建议先做小切片 |
| 想两个月内重写 ORCA 全功能 | **两者都不现实** | ORCA 有 ~50 runtime part、数百 RPC、462 条 CLI、~50 种 Agent；必须裁剪到 mini-orca |

**给你的建议**：如果你要的是「边学边做、尽快出东西」——**先用 Go 写 mini-orca**（你已有 Go 底子，学习成本主要在并发模式/测试/项目结构，而不是语言本身）；同时如果对 Rust 有兴趣，用**独立小项目**（CLI → 小型 daemon）练 Rust，不要把 Rust 学习绑在第一个大项目上。**不要用两种语言同时写同一个 core**。

### 0.2 两种 language 的共同原则

1. **Walking skeleton 优先**：第 1 周就要有 `CLI → daemon → SQLite` 的端到端可运行版本；每 1–2 天有可验证产物，避免先学完语言/框架再动手。
2. **垂直切片**：按功能域切（CLI → IPC → 存储 → session → provider → orchestration），每片带测试与验收命令。
3. **学习配比 20/80**：每个概念读 30–60 分钟，立刻写代码验证；遇到编译/运行错误先自己读 10 分钟再查/问。
4. **测试先于扩张**：每加一个状态机/协议/存储路径，同时加单测；每完成一个域加一个 e2e 或 fixture 测试。
5. **不碰 UI 重写**：UI 留 TS（Electron 或 Wails/Tauri WebView）；把精力放在 core。
6. **小步提交**：每完成一个可运行切片就 commit；消息写“为什么”。

---

## 1. Rust 新手路线（8–12 周，边学边做）

### 1.1 环境安装

```bash
# 1) 安装 rustup + 最新 stable
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source "$HOME/.cargo/env"
rustup component add rustfmt clippy rust-analyzer

# 2) 常用工具
cargo install cargo-watch cargo-nextest cargo-expand cargo-insta cargo-audit cargo-deny
# 可选：brew install sccache lldb（或直接用 rustup 自带 rust-gdb/rust-lldb）

# 3) 检查
rustc --version && cargo --version && rust-analyzer --version
```

编辑器：VS Code + rust-analyzer（或 RustRover/Neovim + rustaceanvim）。把 `cargo clippy -D warnings` 与 `cargo fmt` 放进保存/提交钩子。

### 1.2 只学「马上要用」的 Rust 子集

先掌握（不要求一次学完）：

- 所有权 / 借用 / 生命周期基础（读 Rust Book 第 4、10 章；Rustlings 对应练习）
- `Option` / `Result` / `?` / `thiserror`（库）/ `anyhow`（bin）
- `struct` / `enum` / `trait` / 泛型 / 迭代器
- 模块与 workspace、`Cargo.toml`、feature
- 智能指针 `Box` / `Arc` / `Mutex` / `RwLock`（先会用，不追内部细节）
- `serde` + `serde_json`、`clap`
- `tokio` 基础：`#[tokio::main]`、`spawn`、`mpsc`、`oneshot`、`watch`、`select!`、`CancellationToken`、`spawn_blocking`

暂缓：自己写宏、`unsafe`、手写生命周期复杂的 trait object、`Pin`、高级 async 内部原理、复杂泛型约束。用到再查。

### 1.3 每周路线与验收

| 周 | 做什么 | 学到什么 | 验收 |
|---|---|---|---|
| W1 | `mini-orca` CLI：`status/config/todo` 命令，`--json` 输出，配置文件读取 | Cargo、clap、serde、Result/错误、模块、单元测试 | `cargo test`；`mini-orca status --json` 输出合法 JSON；`clippy` 无警告 |
| W2 | 本地 daemon + Unix socket + NDJSON 协议（`status.get`） | tokio 基础、TCP/UnixListener、JSON 分帧、超时/取消、优雅退出 | CLI 连 daemon 返回版本/pid；kill daemon 后 CLI 报明确错误；集成测试通过 |
| W3 | SQLite journal（rusqlite，WAL）：会话表 + 事件追加 + 重启恢复 | `rusqlite`、事务、`spawn_blocking`、WAL、迁移、错误处理 | 重启后会话/事件仍在；崩溃后重放一致；`cargo nextest` 全绿 |
| W4 | Session actor：`mpsc<Cmd>` + `oneshot` + 取消 + 单写者 | actor 模型、有界通道、`CancellationToken`、`async_trait` | 并发发送/取消不损坏状态；proptest 不变量（seq 连续/单写者） |
| W5 | 子进程执行 + PTY（`portable-pty`）：启动/读输出/杀进程树 | 进程管理、`Command`、进程组、`select!`、流式输出 | 能跑 shell 命令并回传输出；超时/取消能杀干净（无孤儿进程） |
| W6 | Provider 适配（先 fake，再 ACP 或 Codex app-server）：事件归一化 | trait 对象/泛型、JSON-RPC、`broadcast`、`async_trait`、事件映射 | fake provider 端到端对话；录制 fixture 回放测试；真实 provider smoke |
| W7 | 编排最小闭环：Run/Task/Dispatch/Message + 条件更新 lease | 状态机 enum、事务、条件 UPDATE、幂等、重试/取消 | 并发 claim 只有一个成功；重试/取消/恢复测试；`cargo nextest` 全绿 |
| W8 | axum HTTP/WS + 简单鉴权 + `tracing` + 基准 + release 构建 | 服务端、订阅流、日志/OTel、性能测量、LTO/strip | WS 断线续传；benchmark 记录；`cargo build --release` 可运行 |

> 12 周版：把 W2/W3 放慢各加一周学 tokio/借用细节；W5/W6 各加一周并补 Windows/macOS 平台差异。

### 1.4 Rust 新手高频坑与对策

| 坑 | 对策 |
|---|---|
| `cannot borrow as mutable` / moved value | 缩小借用作用域；必要时 `clone` 数据边界（先正确再优化）；把状态收进 actor 单写者，减少共享可变 |
| 生命周期标注越写越复杂 | 优先用拥有所有权的 `String`/`Vec`（MVP 阶段）；函数参数用 `&str`/`&[T]`；不让引用跨 async 任务 |
| 在 `async` 里做同步 IO / 持锁跨 `.await` | 用 `spawn_blocking`；不持有 `MutexGuard` 跨 await；clippy 检查 |
| `async_trait` / `Send` 报错 | 用 `#[async_trait]`（trait object 需要时）；确认跨 `.await` 的类型满足 `Send`；避免 `Rc` 跨线程 |
| 过早使用 `Arc<Mutex<...>>` | 默认 actor/消息传递；`Arc` 只在跨任务共享只读或极小临界区 |
| 宏/泛型选型复杂 | 先手写；只有重复模式出现 3 次再抽象 |
| 测试难写 | 业务逻辑放纯函数；IO 用 trait 抽象 + fake；故事驱动集成测试 |
| 编译慢 | 只重编当前 crate；`cargo watch -x check`；dev opt-level 调整；`sccache` |

### 1.5 Rust 测试与调试工具

```bash
cargo check
cargo clippy --workspace --all-targets -- -D warnings
cargo fmt --check
cargo test --workspace            # 小项目
cargo nextest run --workspace     # 推荐，更快更清晰
cargo test -- --nocapture
cargo test --lib <name> -- --exact
cargo test proptest               # proptest 属性测试
cargo test --test e2e             # 集成测试（spawn 二进制）
cargo insta review                # 快照测试（需 cargo-insta）
cargo bench                       # criterion/divan
cargo audit && cargo deny check   # 依赖漏洞/许可证
RUST_LOG=debug cargo run --bin orcad
tokio-console                     # 需要 tokio-console 特性/依赖
```

- 测试分层：`#[test]` 单元；`tests/*.rs` 集成；`proptest`（`proptest` crate）不变量；`assert_cmd` + `predicates` 做 CLI e2e；`insta` 做协议/JSON 快照。
- 异步测试用 `#[tokio::test]`；涉及时间用 `tokio::time::pause`（或 `tokio-test`）。
- 调试：`tracing` 结构化日志（每请求 request_id）；`rust-lldb` / `rust-gdb`；`cargo expand` 看宏展开；`cargo tree -d` 查重复依赖。

---

## 2. Go 新手/已有基础路线（6–8 周，边学边做）

> 你本机已有 Go 1.27.2、golangci-lint、air；从「会写 Go」到「能维护 daemon/编排」还差：context/并发模式、错误处理约定、测试/bench/fuzz、项目分层与持久化。

### 2.1 环境与工具

```bash
# 已装：go, golangci-lint, air
go install golang.org/x/tools/gopls@latest
go install github.com/go-delve/delve/cmd/dlv@latest
go install honnef.co/go/tools/cmd/staticcheck@latest
go install golang.org/x/vuln/cmd/govulncheck@latest
go install gotest.tools/gotestsum@latest
# 可选：goreleaser、mockgen
go mod init example.com/mini-orca
```

编辑器：VS Code + Go 扩展（或 GoLand）。使用 `go:generate` 生成 mock/schema（可选）。

### 2.2 学习清单（按需）

- 包/模块/workspace（`go.work` 可选）、`internal/` 约定
- 接口（**消费者定义**）、组合优于继承
- 错误：`errors.New` / `fmt.Errorf("...: %w", err)` / `errors.Is/As`；不要 `panic` 处理业务错误
- `context.Context`：超时、取消、请求级值（只放 request-scoped 数据，不放依赖）
- goroutine / channel / `select` / `sync.WaitGroup` / `errgroup`；单写者 actor 用 channel 或 mutex
- `log/slog` 结构化日志、`encoding/json`、`embed`、`time`、`crypto/*`
- `net`、`net/http`（1.22+ 路由模式）、`os/exec`、`database/sql`
- `testing`：表驱动、子测试、`t.Parallel`、`t.Helper`、基准、fuzz、`-race`
- 常用库：`cobra`（CLI）、`modernc.org/sqlite`（纯 Go SQLite）、`pgx/v5`（Postgres）、`coder/websocket`、`chi`（可选）、`slog`、`decimal`、`goleak`

### 2.3 每周路线与验收

| 周 | 做什么 | 学到什么 | 验收 |
|---|---|---|---|
| W1 | CLI `mini-orca status/config`（cobra + JSON 输出 + 配置加载） | 包组织、flag、encoding/json、错误处理、表驱动测试 | `go test ./...`；`golangci-lint run` 通过；`mini-orca status --json` 合法 JSON |
| W2 | daemon + Unix socket + NDJSON（`status.get`）+ 优雅退出 | `net.Listen("unix", …)`、信号处理、并发连接、超时、context | CLI↔daemon 往返；超时/断开测试；`go test -race ./...` |
| W3 | SQLite journal（modernc 纯 Go，WAL）+ 迁移 + 重启恢复 | `database/sql`、事务、embed SQL、`?` 参数、WAL、恢复 | 重启后事件仍在；迁移可升级；DB 测试用临时目录 |
| W4 | Session actor（goroutine + channel + context）+ 取消 + fake provider | 单写者、channel 方向、关闭规则、goroutine 泄漏检测 | 并发/取消测试通过；`goleak` 无泄漏；`-race` 通过 |
| W5 | 子进程/PTY（`go-pty` 或 `creack/pty`）+ 进程组/Windows ConPTY 抽象 | `os/exec`、`SysProcAttr`、信号、流式读取、超时 | 跑 shell、取消后无残留进程；跨平台构建通过 |
| W6 | Provider：ACP（`acp-go` 或自写 JSON-RPC）+ Codex app-server + 事件归一化 | JSON-RPC、stdin/stdout、长连接、事件通道、fixture | fake 回放测试；真实 provider smoke；上下文取消 |
| W7 | 编排最小闭环（Run/Task/Dispatch/Message/Lease） | 条件 UPDATE、事务边界、幂等、重试、状态机 | 并发 claim 仅一个成功；重试/取消/恢复；集成测试 |
| W8 | HTTP/WS（net/http 或 chi）+ 鉴权 + 指标 + benchmark + 交叉编译 | `http.Server`、`http.Hijacker`/WebSocket、pprof、`go test -bench`、GoReleaser/`go build` | `GOOS=darwin/windows/linux go build` 全过；benchmark 记录；CI 通过 |

### 2.4 Go 新手高频坑与对策

| 坑 | 对策 |
|---|---|
| goroutine 泄漏（blocked send/recv、未取消请求） | 所有 goroutine 接收 `ctx`；channel 有缓冲/退出路径；测试用 `go.uber.org/goleak` |
| channel 关闭规则混乱 | **只有发送方关闭**；多发送者用 `sync.WaitGroup` + 关闭；接收方用 `v, ok := <-ch` 判断 |
| `context.Context` 使用错误 | 不把 ctx 存进结构体；传参第一参数；不用 `context.Background()` 处理请求；不依赖 `ctx.Value` 传业务依赖 |
| data race | 共享可变状态加锁或收进 actor；CI 必跑 `go test -race` |
| SQLite 多写者锁冲突 | 单进程写；`PRAGMA journal_mode=WAL`、`busy_timeout`；事务短 |
| `defer` 在循环里 | 用小函数包住或显式关闭；延迟关闭资源避免堆积 |
| 接口/错误设计 | 接口在消费方定义；返回具体类型；哨兵错误 + `errors.Is`；不要把 nil 指针当 nil 接口 |
| JSON 精度/未知字段 | 数字用 `json.Number`/结构体；忽略未知字段（默认）；大对象落 artifact |
| 过早抽象 | 先写 2–3 个具体实现再提取接口；不要为“未来可能”造泛型/反射 |

### 2.5 Go 测试与调试工具

```bash
go test ./... -count=1
go test ./internal/session -run TestActor -v
go test ./... -race -count=1          # CI 必跑
go test ./... -coverprofile=cover.out && go tool cover -html=cover.out
go test -bench=. -benchmem
go test -fuzz=FuzzEnvelope -fuzztime=30s
go vet ./... && staticcheck ./...
golangci-lint run
govulncheck ./...
dlv debug ./cmd/orcad                 # 断点调试
go tool pprof http://127.0.0.1:.../debug/pprof/profile
GODEBUG=gctrace=1 ./bin/orcad          # GC 观察（必要时）
```

- 测试分层：表驱动单测；`httptest`/net.Pipe 做协议测试；`os/exec` 编译真实二进制做 e2e；`testcontainers-go` 做 Postgres/Redis 集成测试；`goleak.VerifyTestMain` 防泄漏。
- 基准比较用 `benchstat`；性能热点先 `pprof` 再优化。
- 热重载用已装的 `air`；配置示例 `.air.toml`（监听 `cmd/orcad`，构建到 `bin/orcad`）。

---

## 3. 「mini-orca」共同能力阶梯（两语言通用）

每完成一阶都有可演示结果；建议按顺序，不要跳：

| 里程碑 | 能力 | 验收（人工/自动） |
|---|---|---|
| M0 | CLI 输出 JSON + 版本/配置 | `orca status --json` 成功退出 0，字段稳定 |
| M1 | 本地 daemon + NDJSON RPC（`status.get`、`echo`） | CLI 能连、能断开、错误码明确；本地往返 p95 < 10ms |
| M2 | SQLite/journal（事件追加、迁移、重启恢复） | 写入→kill→重启→读回一致；损坏 DB 有明确错误 |
| M3 | Session actor + 单写者 + 取消 + 事件流 | 并发命令不会乱序/损坏；取消 2 秒内生效；无泄漏 |
| M4 | 子进程/PTY 执行 + 超时 + 杀进程树 | `terminal.exec` 回传输出；取消/超时后无孤儿进程 |
| M5 | Provider 适配（先 fake，再 ACP/Codex） | 归一化事件（消息/工具/权限/用量/错误）完整；fixture 回放通过 |
| M6 | 编排（Run/Task/Dispatch/Message/Lease） | 并发 claim 仅一个成功；重试有上限；崩溃后恢复可继续 |
| M7 | 权限/配额（工具审批 + 会话成本上限） | 审计日志可见；超预算/拒绝审批不再执行 |
| M8 | HTTP/WS 客户端 + 打包发布 | 三平台构建；WebSocket 断线续传；benchmark 与资源基线记录 |

**先不做**：多租户、云网关、插件市场、完整 UI、50 个 provider 适配、全量 ORCA CLI 兼容。

---

## 4. 如果用 Go 重写 ORCA：架构映射

整体架构与 `docs/06-rust-rewrite-plan.md` 相同；只是实现语言/库不同。

### 4.1 目录结构

```
mini-orca/
├─ go.mod
├─ cmd/
│  ├─ orca/            # CLI
│  └─ orcad/           # daemon
├─ internal/
│  ├─ proto/           # 信封/方法定义/错误码/JSON Schema、TS 生成
│  ├─ domain/          # 纯领域类型/状态机（无 IO）
│  ├─ store/           # SQLite（modernc）仓库层 + 迁移（embed）
│  ├─ journal/         # 事件 append/replay/projection
│  ├─ session/         # session actor + context 预算
│  ├─ provider/        # Provider 接口 + 事件
│  │  ├─ acp/
│  │  ├─ codex/
│  │  └─ pty/
│  ├─ orchestrator/    # Run/Task/Dispatch/Message/Lease
│  ├─ rpc/             # 本地 NDJSON + WS 传输、方法注册、权限矩阵
│  ├─ policy/          # capability/审批
│  ├─ terminal/        # PTY/进程管理
│  ├─ gitwt/           # worktree（go-git + git CLI fallback）
│  └─ telemetry/       # slog + OTel/metrics
└─ Makefile / justfile / .golangci.yml / .air.toml
```

### 4.2 Rust → Go 库映射（均已核对版本，日期 2026-12-26）

| 能力 | Rust | Go（可直接用） |
|---|---|---|
| CLI | `clap` | `github.com/spf13/cobra v1.10.2`（或 stdlib `flag`） |
| JSON/协议 | `serde` + `schemars` + `ts-rs` | `encoding/json` + `github.com/invopop/jsonschema v0.14.0` + `github.com/gzuidhof/tygo v0.2.21` |
| 本地 IPC | `tokio` UnixListener/named pipe | `net.Listen("unix",…)`；Windows：`github.com/Microsoft/go-winio v0.6.4` |
| HTTP/WS | `axum` + `tokio-tungstenite` | `net/http`（1.22+ 路由）或 `github.com/go-chi/chi/v5 v5.5.0`；`github.com/coder/websocket v1.8.17` |
| SQLite | `rusqlite` | `modernc.org/sqlite v1.64.0`（纯 Go，CGO_ENABLED=0 可交叉编译）或 `mattn/go-sqlite3`（CGO） |
| 迁移 | `sqlx`/refinery | `github.com/pressly/goose/v3 v3.30.2` 或 `github.com/golang-migrate/migrate/v4 v4.20.1` |
| Postgres | `sqlx` | `github.com/jackc/pgx/v5 v5.14.0`（+ `sqlc v1.32.0` 可选） |
| Redis | `redis` crate | `github.com/redis/go-redis/v9 v9.24.1` |
| PTY | `portable-pty` | `github.com/aymanbagabas/go-pty v0.2.3`（跨平台）或 `github.com/creack/pty v1.1.24`（Unix） |
| Git | `gix` + git CLI | `github.com/go-git/go-git/v5 v5.19.5` + git CLI fallback |
| 文件监听 | `notify` | `github.com/fsnotify/fsnotify v1.10.1` |
| MCP | `rmcp` | **官方** `github.com/modelcontextprotocol/go-sdk v1.9.1`（与 Google 合作） |
| ACP | `agent-client-protocol v5` | `github.com/BrokkAi/acp-go v0.15.1`（社区；或自写 JSON-RPC stdio，协议小） |
| 插件沙箱 | `wasmtime` | `github.com/tetratelabs/wazero v1.12.0`（纯 Go WASM）或子进程插件 |
| 策略 | `cedar-policy`/`regorus` | `github.com/casbin/casbin/v2 v2.135.0` 或 `github.com/open-policy-agent/opa v1.23.3`（Rego） |
| UUID / 金额 | `uuid` / `rust_decimal` | `github.com/google/uuid v1.6.0` / `github.com/shopspring/decimal v1.6.0` |
| 错误包装 | `thiserror`/`anyhow` | `fmt.Errorf("%w")` + `errors.Is/As`；测试 `stretchr/testify v1.12.1`（可选） |
| 指标/追踪 | `tracing` + OTel | `log/slog` + `go.opentelemetry.io/otel` + `prometheus/client_golang v1.25.0` |
| 泄漏检测 | （排查工具） | `go.uber.org/goleak v1.3.0`（测试用） |
| 集成测试 | testcontainers-rs | `github.com/testcontainers/testcontainers-go v0.45.0` |
| Desktop UI | Tauri 2 + TS | **Wails v2.17.4 / v3.2.0** + TS（或 Electron + Go daemon；UI 不建议 Go 写） |

### 4.3 Go 版并发与错误模型

```go
// 会话 actor：单 goroutine 拥有状态，命令走 channel
type SessionCmd struct {
    Kind  string
    Input TurnInput
    Reply chan Result
}

func (s *SessionActor) Run(ctx context.Context, cmds <-chan SessionCmd) {
    for {
        select {
        case <-ctx.Done():
            s.persist(); return
        case cmd, ok := <-cmds:
            if !ok { s.persist(); return }
            s.handle(cmd) // 只在这里改 s.state
        }
    }
}
```

- 取消：`ctx, cancel := context.WithCancel(parent)`；所有子进程 `exec.CommandContext(ctx, ...)`；对不接受 ctx 的阻塞读，用 goroutine + `select`。
- 超时：`context.WithTimeout`；每请求 `context` 从 RPC 入口贯穿到 provider/DB。
- 单写者：每个 session/run 一个 goroutine 拥有可变状态；跨 actor 用带缓冲 channel + `select`；不要用全局大锁。
- 错误：域层返回哨兵错误或带 code 的 error 类型；RPC 边界统一转 `RpcError`；不要吞错，日志记录 `request_id`。
- 背压：channel 有界；慢客户端通过单独写 goroutine + 队列上限，满了断开订阅而不阻塞核心。
- 进程回收：`SysProcAttr{Setpgid:true}` + `syscall.Kill(-pid, SIGKILL)`（Unix）；Windows 用 Job Object 或 `taskkill /T /F`（后续加 `golang.org/x/sys/windows`）。

### 4.4 Go 版存储注意

- SQLite 单写者：连接池建议 `db.SetMaxOpenConns(1)`（现代 SQLite 驱动），或写路径单独串行；`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;`。
- 条件更新做 lease 认领：
  ```sql
  UPDATE tasks SET status='dispatched', lease_owner=?, lease_generation=lease_generation+1
  WHERE id=? AND status='ready' AND (lease_expires_at IS NULL OR lease_expires_at < ?)
  ```
  检查 `RowsAffected()==1`；失败则重读/重试。
- `database/sql` 事务里不要做网络调用；长任务拆成状态迁移 + outbox。
- 用 `embed` 嵌入迁移 SQL；启动时按版本顺序执行；升级前备份。

### 4.5 Go 版测试/CI 门禁

```yaml
# CI 顺序
- gofmt -l .            # 必须无输出
- go vet ./...
- staticcheck ./...
- golangci-lint run
- go test ./... -race -count=1 -coverprofile=cover.out
- go test -run=^$ -bench=. -benchmem   # 按需
- govulncheck ./...
- GOOS=darwin GOARCH=arm64 go build ./...
- GOOS=windows GOARCH=amd64 go build ./...
- GOOS=linux GOARCH=amd64 go build ./...
```

- 关键单测：状态机合法/非法迁移表、NDJSON 分帧（含断包/粘包）、lease 并发认领（`-race` + N 并发）、取消传播、重启恢复、预算预留回滚。
- 用 `testcontainers-go` 只在 nightly/本地跑 Postgres 集成；日常 SQLite 内测。
- 性能基准：`BenchmarkEnvelopeRoundtrip`、`BenchmarkJournalAppend`、`BenchmarkOrchestratorTick`；用 `benchstat` 比较。

---

## 5. Rust vs Go 对「重写 ORCA」的取舍

| 维度 | Rust | Go |
|---|---|---|
| 新手学习成本 | 高（ownership/借用、async、trait/生命周期） | 中（语法少；难点在并发/项目结构/测试） |
| 你当前准备度 | Rust 未安装；需 1–2 周入门 | **Go 1.27 已装；有 Go 经验** |
| 开发速度（首版） | 较慢（编译/借用反复） | 快（编译秒级、标准库全） |
| 编译速度 | 中慢（大项目/宏/泛型/LTO） | 快 |
| 运行时性能 | 更优（无 GC、内存布局可控） | 足够（daemon/协议/IO 为主；GC 毫秒级） |
| 内存占用 | 低、可预测 | 略高（GC 开销），但远低于 Electron |
| 并发安全 | 编译期防数据竞争；`Send/Sync` 约束 | 运行期 `-race` 检测；需要纪律（actor） |
| 表达力/类型安全 | 强（enum/模式匹配/Results/Traits） | 中（interface + 显式校验；Go 1.18+ 泛型可用但不滥用） |
| 二进制度 | 单二进制（~几 MB 到几十 MB） | 单二进制（小，`CGO_ENABLED=0` 易交叉编译） |
| Provider 生态 | `agent-client-protocol` 官方 Rust、`rmcp`、`wasmtime` | MCP 官方 Go SDK、`acp-go`（社区，需评估）、`wazero`、`go-pty` 等均可用 |
| 跨平台 | 需要处理 Windows/macOS 细节；交叉编译需 target/toolchain | 交叉编译最简单（`GOOS/GOARCH`） |
| UI 生态 | Tauri（TS WebView） | Wails（TS WebView）或 Electron + Go |
| 调试 | lldb/gdb、tracing、tokio-console | dlv、pprof、slog、`-race` |
| 云/网关 | axum/tonic 强；性能优 | net/http + goroutine 足够；云原生部署生态成熟 |
| 适合你的结论 | 想认真学 Rust / 长期核心不变量的长期投入 | **想尽快做出可用产品 / 已有 Go 积累** |

**建议决策**：

- **选择 Go**：如果你现在更想「先做出来」——用 Go 8 周内做出 mini-orca；把 Rust 作为兴趣/副线（用 Rustlings + 小 CLI/daemon 练手，不碰主线）。
- **选择 Rust**：如果你明确要「用 Rust 学 + 做长期产品」，接受前 4 周产出慢、先做不依赖 UI 的 CLI/daemon；第一版仍只做 mini-orca，不追 ORCA 全功能。
- **协议与数据格式先独立**：不管选哪个，proto/schema/DB 设计保持一致，未来换语言只替换实现；不要让 UI/协议和语言绑定。

---

## 6. 开发工作流（两种语言通用）

### 6.1 日常循环（每天 2–4 小时）

1. 取一个可验收的小切片（≤ 1 天粒度）。
2. 先写/改测试或最小复现（可选但推荐）。
3. 写最小可工作实现（先正确，再整洁）。
4. 跑相关测试（秒级）→ 跑 `race`/lint（必要时）。
5. 小步 commit（显式路径），提交信息写“做了什么/为什么”。
6. 更新当天 `LEARNING.md`：1 条错误、1 条模式、1 条待办。

### 6.2 分支与提交

- 个人项目也建议：`main` 始终可运行；新功能用短分支；合并前跑完整门禁。
- 不 `--no-verify`；不提交生成物/密钥/本地路径；`.gitignore` 先写好（`target/`, `bin/`, `*.db`, `.env`, `coverage.out`）。
- 使用固定格式提交信息：`feat(session): add actor mailbox` / `fix(store): lease condition update`。

### 6.3 测试金字塔（验收标准）

| 层 | 内容 | 何时跑 |
|---|---|---|
| L1 单元 | 纯函数/状态机/编解码/日期/ID | 每次改动 |
| L2 属性测试 | fencing、seq、预算不为负、并发认领唯一 | 核心状态机变更 |
| L3 协议契约 | JSON envelope/方法 schema/TS 生成物、错误码 | 协议变更 |
| L4 集成 | SQLite/journal、actor、provider fixture、CLI↔daemon | 每天/PR |
| L5 E2E | 真实二进制、终端/PTY、真实 provider smoke | 每周/发布前 |
| L6 混沌/负载 | kill -9、断连、lease 过期、DB busy、并发压力 | 里程碑/发布前 |

### 6.4 调试与可观测性（从第一天起）

- 每个 RPC 带 `request_id` 并进日志/事件/trace；错误结构含 code/message/nextSteps。
- 日志：Rust `tracing` 结构化；Go `log/slog`（JSON handler）。默认信息级，debug 靠环境变量开启。
- 本地指标：每方法调用次数/耗时/错误数；会话活跃数；队列长度；SQLite 慢查询。
- 调试入口：`orca doctor` 打印 runtime 路径/socket/DB 版本/权限；`orca doctor --json`。

### 6.5 环境与依赖管理

- 本地开发依赖用 `docker compose`（Postgres/Redis 可选；本地阶段只用 SQLite）；`.env.example` 不含真实密钥。
- Rust：`rust-toolchain.toml` 锁版本；`Cargo.lock` 提交；`cargo deny`。
- Go：`go.mod`/`go.sum` 提交；`go.work` 仅在多模块时用；`tool` 指令/`tools.go` 管理开发工具版本（Go 1.24+ `go tool` 可用）。
- 不把大文件/二进制/生成物提交；artifact 存储目录 `.gitignore`。

---

## 7. 推荐学习资源

**Rust**

- The Rust Book（中文版也在线）：所有权/借用/生命周期/错误/trait/迭代器
- Rustlings（练习）：按章节做，遇到不会先看编译器错误
- Rust by Example：小例子速查
- The Rust CLI Book（命令行应用）
- Tokio Tutorial（异步入门，按章节做 echo server/select/channel）
- Effective Rust（进阶习惯，晚点看）

**Go**

- A Tour of Go、Effective Go、Go by Example
- Go 官方博客：context、slog、testing、fuzzing、generics
- Learn Go with Tests（quii）——边写测试边学
- 100 Go Mistakes and How to Avoid Them（踩坑清单，建议做完 W3 后读）
- Go 标准库文档：`net`、`net/http`、`os/exec`、`database/sql`、`testing`
- Go 官方 MCP SDK 文档与 `acp-go` 仓库（选择前先看维护活跃度与协议版本）

---

## 8. 你的第一步（可今天开始）

### 如果选 Go（推荐先跑通）

```bash
mkdir -p ~/projects/mini-orca && cd ~/projects/mini-orca
go mod init example.com/mini-orca
mkdir -p cmd/orca cmd/orcad internal/{proto,domain,store,session,rpc}
# W1 任务：CLI `status --json` + 一个表驱动测试
go test ./... -race
golangci-lint run
```

**W1 验收**：`go run ./cmd/orca status --json` 输出固定字段；测试覆盖参数解析与 JSON 序列化；`golangci-lint` 零告警；提交一次。

### 如果选 Rust（先装工具链 + 小练习）

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source "$HOME/.cargo/env"
rustup component add rustfmt clippy rust-analyzer
cargo new mini-orca && cd mini-orca
cargo add clap --features derive
cargo add serde --features derive
cargo add serde_json anyhow thiserror
# W1 任务：CLI `status --json` + 单元测试；同时做 Rustlings 前 30 题
cargo test && cargo clippy -- -D warnings
```

**W1 验收**：`cargo run -- status --json` 合法 JSON；至少 3 个测试；Rustlings 所有权/借用部分完成；提交一次。

### 共同里程碑

- 第 2 周：本地 daemon + Unix socket + NDJSON（`status.get`）
- 第 3 周：SQLite journal + 重启恢复
- 第 4 周：session actor + 取消 + fake provider
- 第 5 周：PTY/子进程
- 第 6 周：真实 provider（ACP 或 Codex app-server）
- 第 7 周：orchestration 最小闭环（lease/消息/重试）
- 第 8 周：HTTP/WS + 打包 + benchmark + 复盘

---

## 9. 附录：本机检查结果（2026-12-26）

- `go version` → `go1.27.2 darwin/arm64`
- `golangci-lint`、`air` 已安装；`gopls`/`dlv`/`staticcheck`/`govulncheck` 未安装（按 §2.1 安装）
- `rustc` / `cargo` / `rustup`：未安装（按 §1.1 安装）
- Go 库版本（`go list -m -versions` 查询）：MCP 官方 SDK `v1.9.1`、`acp-go v0.15.1`、`go-pty v0.2.3`、`modernc.org/sqlite v1.64.0`、`cobra v1.10.2`、`wails v2.17.4 / v3.2.0`、`go-git v5.19.5`、`wazero v1.12.0`、`pgx v5.14.0`、`go-redis v9.24.1`。
- Rust 库版本见 `docs/06-rust-rewrite-plan.md` §15（crates.io 当日查询）。
