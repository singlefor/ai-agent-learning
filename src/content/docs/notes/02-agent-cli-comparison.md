---
title: "02 · Agent CLI 对比：omp / opencode / Codex / Claude Code"
---


> 基线：本机实测版本；用途是从「自研 Agent 平台」视角比较它们的进程模型、协议、状态、扩展面与成本控制。
> 结论先行：四者都是「模型循环 + 工具执行 + 会话存储 + 上下文装配」；差异在协议开放度、存储形态、扩展体系与多模型策略。

## 1. 总表

| 维度 | omp 19.8.14 | opencode 1.19.4 | Codex 0.178.0 | Claude Code |
|---|---|---|---|---|
| 运行形态 | Bun 编译单文件 Mach-O（约 362MB） | npm 包装 + 平台原生二进制 `opencode-darwin-arm64` | Rust 原生 `codex`（+ code-mode host） | 本机未装独立 CLI；Orca 发布包内置 `@anthropic-ai/claude-agent-sdk 0.3.346` |
| 交互入口 | TUI、`-p/--print`、`--goal`、RPC | TUI、`opencode run`、`opencode serve`、`opencode web` | TUI、`codex exec`、`codex review`、`codex app-server` | SDK 进程内；Orca 也可用 `claude` CLI 终端模式 |
| 机器协议 | `--mode text/json/rpc/acp/rpc-ui`；`omp acp` server | `opencode acp`、`opencode serve`（HTTP/WS）+ 客户端 `attach` | `codex app-server`（JSON-RPC）、`--remote`、`remote-control` | SDK 事件流 |
| 会话存储 | `~/.omp/agent/sessions/<cwd>/<ts>_<uuid>.jsonl` | `~/.local/share/opencode/opencode.db`（SQLite） | `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl` + `session_index.jsonl` | `~/.claude`（Orca 管理多账号 home） |
| 主要 DB | `~/.omp/agent/agent.db`、`history.db` | `opencode.db`、`drafts.sqlite`、`storage/` | `state_5.sqlite`、`threads`、`logs_2`、`queue_1`、`memories_1`、`goals_1`、`thread_history_1`、`turn_metadata_1` | — |
| 配置 | `~/.omp/agent/config.yml`，支持多份 overlay / profile | `~/.config/opencode/opencode.json(c)`、`agents/`、`plugin(s)/`、`skill/`、`tui.json` | `~/.codex/config.toml`、`-c key=value`、`hooks.json`、`skills/`、`rules/`、`plugins/` | settings / managed settings |
| 扩展面 | extension/plugin/hook/skill/MCP/LSP/PTY shell/TTS/browser relay/auth-broker | agent/plugin/skill/MCP/provider/GitHub agent | MCP/plugin/skill/rules/hooks/sandbox | MCP/skill/hooks/subagent/Agent Teams |
| 多模型 | 角色化：smol/slow/plan + preset + `prewalk`、`plan-yolo`、`--advisor`、subagents | provider/model 选择、内置多模型 cap | model_provider + reasoning effort + catalog | 模型/effort 选项 |
| 成本控制 | `--warn-cost`、`--max-cost`（含 subagents）、`omp stats`、`omp usage` | `opencode stats`、export/import | 无内置硬预算；usage 在 rollout 中，依赖宿主 | 返回用量/限额；由宿主控制 |
| 隔离/审批 | `--profile`、`--no-tools`、`--offline`、approval-mode | `--pure`、permission 表、`--port` 绑定 | `codex sandbox`、approval policy、trust | 权限模式 |
| 观察 | 功能最全、协议最全；复杂度高、二进制巨大 | server+多客户端模型最清晰，数据模型可参考 | app-server + rollout + 多库，执行引擎感最强 | 嵌入最快，但生态绑定 |

## 2. omp（oh-my-pi 系）

实测要点：

- 单文件 Bun 编译；`omp --help` 暴露极宽的能力面：`--mode text|json|rpc|acp|rpc-ui`、`omp acp`（ACP server）、`--print`、`--continue`、`--resume`、`--restore`（恢复中断的 turn 与 subagents）、`--fork`、`--export`、`--no-session`。
- 多模型角色：`--model`、`--smol`、`--slow`、`--plan`、`--preset`、`--prewalk`（计划完成后切到便宜模型）、`--plan-yolo`、`--advisor`。
- 成本护栏：`--warn-cost`、`--max-cost`（含子 Agent 消耗），`--max-time`；`omp stats`、`omp usage`；`agent.db` 有 `usage_history`、`usage_cost_history`、`model_usage`、`command_usage`。
- 会话：`~/.omp/agent/sessions/` 下按 cwd 分目录 JSONL；`omp session` 管理转移/导入；`omp gc` 做存储回收。
- 扩展：`--extension`、`--plugin-dir`、`--hook`、skills、MCP、LSP、内置 bash/zsh、TTS、浏览器 relay、`auth-broker` / `auth-gateway`（凭据库/转发代理）、`--profile` 隔离。
- 安全/审批：`--approval-mode always-ask|always-ask-cached|write|yolo`、`--no-tools`、`--no-extensions`、`--no-skills`、`--no-rules`、`--no-context-files`；注意 `--offline` 文档明确写着「restrict auxiliary services to active provider，不是网络防火墙」。

**借鉴**：角色化模型路由 + 会话级硬成本上限 + 恢复/分支能力 + 多协议输出（尤其 ACP/RPC）。**风险**：功能面过大，配置与行为组合爆炸；单文件体积大；许多能力需平台侧治理（hooks/skills/MCP 易膨胀）。

## 3. opencode

实测要点：

- 版本 `1.19.4`；npm 包 `opencode-ai` 仅做包装，真正二进制由平台可选依赖 `opencode-darwin-arm64` 等提供。
- 清晰的 **server + client** 架构：
  - `opencode serve` 启动 headless server；`attach <url>` 让 TUI/客户端接入；`opencode web` 提供 Web UI；
  - `opencode acp` 提供 ACP server，可被 Orca 这类宿主嵌入；
  - `opencode run [message]` 一次性执行。
- 子命令完整：`providers`（auth）、`agent`、`mcp`、`plugin`、`models`、`stats`、`session`、`export/import`、`github`、`pr`、`db`。
- 存储：`~/.local/share/opencode/opencode.db`（SQLite）：`session`、`message`、`part`、`session_message`、`project`、`project_directory`、`workspace`、`todo`、`permission`、`account`、`account_state`、`credential`、`event`、`event_sequence`、`session_share`、`session_context_epoch`、`session_diff`、`session_input` 等；另有 `storage/` 文件、`drafts.sqlite`、`log/`。
- 配置：`~/.config/opencode/opencode.json(c)`、`agents/`、`plugin(s)/`、`skill/`、`tui.json`、`builtin-model-caps.json`。

**借鉴**：server 为一等公民，多客户端（TUI/Web/宿主 ACP）共享状态；数据模型（session/message/part 拆分）适合作为自研会话库参考；`stats`/`export` 让用量与历史可携带。

## 4. Codex

实测要点：

- 原生 Rust CLI `codex-cli 0.178.0`；默认交互 TUI，子命令含 `exec`、`review`、`mcp`、`plugin`、`app-server`、`remote-control`、`sandbox`、`resume`、`fork`、`queue`、`archive`、`delete`、`migrate-rollouts`、`doctor`、`features`。
- 协议：`codex app-server` 是 JSON-RPC 服务（Orca 结构化 chat 用它：`initialize` clientInfo `orca_desktop`）；支持 `--remote` 连接到 app server（ws/unix）以及 `remote-control`。
- 配置：`~/.codex/config.toml`（`model_provider`、`model_catalog_json`、`model_reasoning_effort`、`model_auto_compact_token_limit`、`model_post_turn_compact_threshold_percent`、notify 等），`hooks.json`（session_start/user_prompt_submit/pre/post_tool_use/stop 等），`skills/`、`rules/`、`plugins/`、`memories/`。
- 存储：
  - 会话：`sessions/YYYY/MM/DD/rollout-*.jsonl`（首行 `session_meta`，含 cwd、originator e.g. `orca_desktop`、cli_version、model_provider、instructions 等）+ `session_index.jsonl`；
  - SQLite 多库：`state_5.sqlite`（`threads`、`projects`、`project_roots`、`thread_sections`、`thread_spawn_edges`、`remote_control_enrollments`…）、`logs_2.sqlite`、`queue_1.sqlite`、`memories_1.sqlite`、`goals_1.sqlite`、`thread_history_1.sqlite`、`turn_metadata_1.sqlite`。
- 安全：`codex sandbox`、approval policy、trust 持久化、hooks 信任链（Orca 会通过 app-server 管理 hook 信任）。

**借鉴**：JSONL rollout（可读、可回放、易压缩/迁移）+ SQLite 索引（线程检索、状态）；app-server 协议适合宿主深度集成；hooks 提供策略插槽。**注意**：无原生团队预算，需宿主/网关补齐。

## 5. Claude Code

- 本机未安装独立 CLI；Orca 发布包内带 `@anthropic-ai/claude-agent-sdk 0.3.346`，并以两种方式支持：
  - TUI 模式：检测 `claude` 命令、trust 预检、提示词预填与状态检测；
  - 结构化模式：SDK 事件流（`import('@anthropic-ai/claude-agent-sdk')`）。
- 限额模型（在 Orca 中映射）：`5h`、`7d`、`fableWeekly`、`ordinaryWeekly`、`credits`；说明其计费/限额是账号订阅窗口型。
- 另有 `claude-teams`（Orca 提供 `orca claude-teams` 包装，启动 Claude Code Agent Teams）。

## 6. 共性原理（四家一致）

1. **Agent 内核**：模型请求循环、工具调用、上下文装配、会话持久化；扩展点集中在工具/MCP、技能、hook、子 Agent。
2. **本地优先、单人状态**：凭据、历史、用量都在用户 home 或本机 SQLite；没有跨用户共享预算。
3. **可嵌入协议**：ACP（stdio JSON-RPC）、Codex app-server、`--mode rpc/json`、`opencode serve`、SDK——自研平台应把「Agent 运行时」与「Agent 协议适配」解耦。
4. **安全三层**：审批模式 + 沙箱 + hooks；但真正的强制边界仍在宿主/沙箱/网络层，不能只靠 Agent 自报。
5. **成本能力**：omp 做到会话级 hard cap；opencode 有统计；Codex 暴露用量事件但无预算；Claude 由订阅窗口约束。**团队级预算必须在平台网关实现**。

## 7. 对自研平台的选型建议

- **优先支持 ACP**（覆盖 omp/opencode 等），第二优先 Codex app-server；Claude 通过 SDK 或 CLI。
- 统一会话事件模型，Provider 适配只做事件映射与能力协商，不复制各家循环逻辑。
- 以「gateway 记账」为唯一计量口径；Agent 自带日志仅用于对账与离线诊断。
- 对 TUI-only Agent 保留 PTY 兜底，但标记为低能力通道（无结构化工具事件/审批），避免核心链路依赖。
