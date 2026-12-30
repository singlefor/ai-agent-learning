---
title: "04 · 云端多人多 Agent 团队架构与 Token 治理"
---


> 目标：团队内多个用户、每人多个 Agent / Bot、共享项目与频道；可审计、可隔离，并且 **token 消耗可计量、可归因、可强制限制**。
> 前提结论：ORCA 的开源 `cloud/` 只做 mobil relay / push / connector wake；生产部署在私有仓库。下面是在 ORCA 经验之上补齐控制面与模型网关的完整设计。

## 1. 总体拓扑（cell 架构）

```
                         ┌─────────────── Control Plane ───────────────┐
 用户 / SSO / SCIM ─────►│ API Gateway → 身份(RBAC/ABAC) · 组织/团队/项目 │
                         │ 席位与预算策略 · 模型/Agent/技能目录 · 审计 · 计费 │
                         └───────────────────┬─────────────────────────┘
                                             │ 下发策略（只读快照 + 版本）
                         ┌───────────────────▼──────────── Data Plane Cell ───────────┐
                         │ Realtime Gateway (WSS) → Session Runtime 池（沙箱）         │
                         │        │                         │                       │
                         │  Orchestrator              Model Gateway  ◄── 所有 LLM 流量 │
                         │ (Run/Task/DAG/Lease)       (计量 · 预留 · 路由 · 限流 · 降级) │
                         │        │                         │                       │
                         │  Postgres（状态）   对象存储（transcript/artifact/diff）     │
                         │  Redis / NATS（队列、租约、预算计数）  Usage 账本/分析存储     │
                         │  Tool / MCP Gateway · Secrets Broker · Egress Proxy          │
                         └────────────────────────────────────────────────────────────┘
```

- **Cell 按租户/区域切分**：单 cell 故障不扩散；支持数据驻留与独立升级。
- **控制面只存策略与目录**；用户数据/执行在数据面。
- **强制网关**：沙箱的出站网络只允许模型网关、工具网关与必要上游；禁止 Agent 直连模型 provider（否则无法计量与限额）。

## 2. 组件职责

### 2.1 Control Plane

- **身份**：用户（OIDC/SAML SSO、SCIM）、Agent/Service Account、设备；委托关系（human → agent → subagent）。
- **授权**：RBAC + 资源级 ABAC（项目、环境、连接器、密钥、生产变更）；策略引擎（OPA/Cedar 等）。
- **预算策略**：按 org / team / project / user / agent / run 定义额度、窗口、动作（warn / degrade / block）与例外审批。
- **目录**：模型与价格表版本、Agent 模板、Skill/Plugin/MCP 白名单与签名、工具权限清单。
- **审计与计费**：不可变审计日志、账单归因、席位/订阅/额度、BYOK 凭据元数据（密钥本体在 KMS）。

### 2.2 Data Plane

- **Realtime Gateway**：客户端长连接、认证、能力协商、事件订阅（cursor 续传）。
- **Orchestrator**：Run/Task/DAG/消息/决定门，租约与 fencing，调度到 Session Runtime。
- **Session Runtime 池**：每会话/工作区一个容器或 microVM（Firecracker/gVisor/Kata）；运行 Agent CLI、PTY、文件、git worktree；空闲回收；挂载持久卷。
- **Model Gateway**：所有 LLM 请求的唯一出口：provider 适配、密钥注入、路由/降级、速率限制、配额预留/结算、usage 记账、内容脱敏日志。
- **Tool / MCP Gateway**：集中管理连接器与 MCP（每用户 OAuth、scope、审计）；沙箱不直接拿用户令牌。
- **Secrets Broker**：短时凭据签发，KMS 托管；可审计、可吊销。
- **对象存储**：transcripts、artifact、diff、附件；按租户前缀加密；生命周期与保留策略。
- **状态库**：Postgres（事务状态）+ Redis/NATS（队列、租约、滑动窗口计数）+ 分析库（ClickHouse/BigQuery 或分区 PG）。

## 3. 核心数据模型

- 租户与身份：`tenants`、`teams`、`users`、`memberships(role)`、`service_accounts`、`delegations(scopes, budget_subset, expires_at)`。
- 项目与执行：`projects`、`workspaces`、`environments`、`sessions`、`turns`、`items`、`artifacts`。
- 编排：`runs`、`tasks(parent_id, deps, status)`、`dispatch_contexts(depth, incarnation, retry_of)`、`worker_dispatches(state, effects, residual_resources)`、`messages(type, priority, thread)`、`deliveries(outstanding unique)`、`decision_gates`（可直接参考 ORCA 的 schema 并加 `tenant_id` / `team_id`）。
- 预算与用量：`budgets(scope_type, scope_id, window, limit, action)`、`budget_leases(id, scope, reserved_tokens, expires_at)`、`usage_events`、`usage_aggregates`、`price_catalog(model, effective_at, input_price, output_price, cache_prices)`。
- 治理：`approvals`、`audit_log`、`policy_bindings`、`connector_grants`、`credentials(provider, kms_ref)`。

## 4. Token 消耗治理（核心）

三层目标：**事前能拦住、事中能止损、事后能对账、随时能归因**。

### 4.1 计量口径

每个 LLM 请求在 Model Gateway 落一条 `usage_event`，唯一键 `idempotency_key = request_id`：

| 字段 | 说明 |
|---|---|
| 维度 | tenant / team / project / user / agent / run / task / session / turn |
| 模型 | provider / model / price_version |
| 计数 | `input_tokens`、`cached_input_tokens`、`cache_write_tokens`、`output_tokens`、`reasoning_tokens` |
| 结果 | `cost_usd`、`cache_saving`、`latency_ms`、`status`、`retry_of`、`streamed` |
| 标签 | `source=interactive|automation|subagent`、`task_key`、`automation_id` |

- **首选口径**：provider 返回的 usage（流式最后一帧给最终值；provider 分阶段上报则合并）。
- **辅助口径**：Agent 本地日志扫描（ORCA 风格）用于校验/离线分析，**不作为预算扣减依据**——会漏计、滞后、受格式变化影响。
- **价格表**：版本化、带生效时间；历史账单不因调价回溯；缓存输入/写入分别定价。
- **失败与重试**：按请求 id 分别记账；重试归因到原请求；已产生 token 的错误请求也要计费。

### 4.2 预算层级与窗口

- 层级：`org → team → project → user → agent → run/session/turn`；子 Agent 消耗计入父 Run 的预算池，同时可设单个子任务的子上限。
- 窗口：每分钟/每小时/天/周/月/计费周期；支持时区与固定/滑动窗口。
- 每级预算有：`soft_limit`（告警或降级）、`hard_limit`（拒绝）、动作策略（warn / degrade / queue / block）。
- 预算类型：token 数、金额、请求数、并发数；支持「席位套餐 + 超额按量」与 BYOK（平台仍计 token 用于治理，费用归客户 key）。
- 例外：管理员提额必须带 TTL、原因、审批人；到期自动恢复；全程审计。

### 4.3 事前：原子预留（防并发超支）

对每个请求在网关执行：

```
estimate_max_cost =
    est_input_tokens  * price_in(model)
  + max_output_tokens * price_out(model)
  (按模型倍率/价格版本计算；缓存输入按缓存价估算)

reserve(scope, estimate_max_cost) 原子成功 → 签发 budget_lease(TTL) → 转发请求
若失败 → 策略：降级模型 / 降 max_tokens / 排队 / 返回 429（带 reset 时间）
完成后 → settle(actual_cost)：
   actual <= reserve：释放差额
   actual >  reserve：按策略从软额度补扣或标记超支，记录 event
lease 超时 → 回收预留（防进程崩溃造成预算泄漏）
```

- 并发安全：Redis Lua 或 DB 可串行化事务；预算计数器按 `(scope, window)` 分片；注意避免单 key 热点。
- **fail-closed**：预算/账本不可用时拒绝新请求（或降级到只读/小模型），不能放行。
- 网关同时实施：RPM/TPM、请求体上限、`max_tokens` 上限、并发上限、模型白名单。

### 4.4 事中：Agent 循环与编排层限制

- 会话级：`max_turns`、`max_wall_clock`、`max_cost_usd`、`max_consecutive_errors`。
- 上下文：窗口硬上限、自动压缩阈值、工具输出截断并落 artifact、历史摘要。
- 子 Agent：最大嵌套深度（如 2）、最大并发、每子任务预算、父取消级联；禁止无限 fan-out。
- 循环检测：重复工具调用/重复 prompt/无进展步骤检测，触发停止或要求人工介入。
- 模型路由：规划/摘要/简单工具用便宜角色（smol/plan），复杂推理才用强模型；prompt cache；相同输入去重；重试指数退避且计入预算。
- 自动化（cron / Bot look-around / 事件触发）：独立预算行项、默认静默时段、非紧急批处理；禁止自动提额。
- 队列与背压：超预算/超并发时排队或拒绝，返回 `Retry-After`；网关/队列过载时优先保护交互请求。

### 4.5 事后：对账、异常与归因

- **日对账**：网关账本 vs provider usage/账单 API vs 可选本地日志；差异超阈值告警并冻结异常租户的自动任务（可选策略）。
- **看板**：按 team/user/agent/model 的 tokens 与费用；每任务/每交付物成本；缓存节省；429 率；失败重试浪费；上下文峰值。
- **告警**：50/80/100% 预算阈值；单任务 token 突增；异常模型切换；EWMA/z-score 拐点；单用户并发异常。
- **反滥用**：速率限制、循环/递归检测、异常长 prompt、重复相同请求、疑似 prompt injection 或密钥外泄（DLP）、模型/工具白名单。
- **归因**：所有事件带 `run_id/task_id/automation_id/team_id/user_id`；可导出 CSV/API 对接财务；按成本中心出账。

### 4.6 与 ORCA 现状的对照

| 能力 | ORCA 本机 | 云端目标 |
|---|---|---|
| 统计 | 扫描本机 Agent 日志，事后聚合（`usage-service`、各 `*-usage` scanner） | 网关逐请求 usage + 账本 |
| 限额 | provider 账号窗口提示（Claude 5h/7d/credits；Codex credits/window） | 多级预算 + 硬/软限制 |
| 强制点 | 无（Agent 直连 provider） | 强制 Model Gateway + egress 阻断 |
| 并发/递归 | 编排层 depth/failure_count/circuit_broken | 叠加预算 lease、并发与 fan-out 配额 |
| 多租户 | 设备配对 / paired server（`peer_runs` 等） | 组织、RBAC/ABAC、席位、计费、审计 |
| 可靠性 | SQLite WAL + generation/incarnation fencing | Postgres + outbox + 事件日志 + 多区域 |

## 5. 多人多 Agent 协作与安全

### 5.1 身份与委托

- 人类用户、Agent（服务主体）、委托（human → agent → subagent）三级；委托令牌必须**降权**（scope 子集、预算子集、到期时间），Agent 不能自我提权。
- Agent 默认只读；写/发布/资金/密钥操作需要显式授权或人工审批。
- 每个 Bot/Agent 有 owner、预算、工具权限、可见项目；离职/停用即时吊销令牌与租约。

### 5.2 协作面

- 频道/群组（消息 + 提及 Agent）、任务看板、共享项目与工作区。
- Bot 是长期身份：SOUL/记忆/技能/预算；与一次性 Run 分离。
- 工作区隔离：每个任务独立 worktree 或容器；合并走 gate；禁止多个 Agent 并发写同一可变目录。
- 资产治理：Skill/Plugin/MCP 版本化、签名、白名单；全局一份真源，避免每 Agent 复制导致漂移。

### 5.3 安全与合规

- 沙箱：不可信代码/仓库在隔离容器中运行；默认拒绝出站，仅放行网关与白名单。
- 密钥：KMS 托管，短期 token 注入；不进入提示词与日志；禁止写入仓库。
- 数据隔离：租户前缀加密、独立密钥（可选）、保留/删除策略、审计不可篡改。
- 提示注入防护：外部内容（网页、issue、聊天）标记为不可信数据；模型输出不能直接触发高权限工具；所有副作用走策略校验。
- **E2EE 取舍**：端到端加密（如 ORCA 的设备配对）让服务端看不到内容，但也无法做内容级审计与前置预算；团队云建议「TLS 到网关 + 服务端持有密钥」；设备中继通道可保留 E2EE。

## 6. 可靠性与扩展性

- **Lease + fencing**：run/task/worker 全程带 generation/incarnation；旧进程即使恢复也不能提交结果。
- **幂等**：request id 覆盖消息投递、任务状态迁移、用量计费；outbox 保证状态与事件一致。
- **背压**：队列长度、并发上限、429 + Retry-After；依赖（Redis/账本）不可用时 fail-closed。
- **崩溃恢复**：事件日志重放；worker 重启后从检查点继续；未完成 lease 超时回收。
- **观测**：OpenTelemetry trace 贯通 requestId → run → task → worker → LLM request。
- **伸缩**：无状态网关水平扩展；orchestrator 按租户分片；session runtime 按需扩缩；cell 级隔离。

## 7. 分阶段落地路线

| 阶段 | 范围 | 验收标准 |
|---|---|---|
| P0（能控钱） | 控制面最小版（组织/团队/用户/RBAC + 预算策略）、Model Gateway（计量、预留/结算、限流、降级）、Orchestrator（Run/Task/Lease/Message，照 ORCA 状态机） | 任意请求超 budget 必被拒；账本与 provider usage 日对账偏差在阈值内；并发请求不超支 |
| P1 | 沙箱 Runtime 池、ACP/app-server Provider 适配、Tool/MCP 网关、对象存储、实时网关、CLI/Web/桌面三端同协议、审计 | 多用户并发使用；会话可恢复；工具权限可审计；单会话沙箱逃逸不可达宿主 |
| P2 | 计费与席位、provider 账单对账、异常检测、BYOK、多 cell/多区域、插件/技能市场、SSO/SCIM | 成本可按团队/项目归因出账；异常自动冻结并告警；租户隔离审计通过 |
| P3 | 跨组织联邦、精细化 FinOps 策略、市场生态 | 联邦授权可控；成本优化有可验证指标 |

## 8. 立即可以做的五条硬规则

1. **所有模型调用必须经过网关**；沙箱网络策略阻断直连 provider。
2. **预算按层级 + 窗口**定义，request 前原子预留（最坏情况），完成后结算；账本不可用则拒绝。
3. **子 Agent 计入父预算**，并限制深度、并发、重试；任务书必须带预算与停止条件。
4. **上下文有硬上限**：大输出落 artifact，只回引用；自动压缩阈值可观测。
5. **每日对账 + 异常告警**：网关账本、provider 账单、本地日志三方对比；超阈值即降级/冻结自动任务。
