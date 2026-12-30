---
title: "Skill 与本地工作流优化方案（批次 1+2 已执行，2026-12-28）"
---


> owner 于 2026-12-28 在 item 47 批准「批次 1+2 全部（A/C/D）」，已按下列草案落盘：
> - C：`~/.agents/skills/continuous-code-quality/SKILL.md` §3 并发行改写（1 行）
> - A：`~/.agents/skills/safe-concurrency/SKILL.md` 新增「服务端锁预算」章（3 行路由）+ 新建 `references/lock-budget.md`（51 行）
> - D：`~/.agents/skills/review-panel/SKILL.md` 新增「并发高风险 diff（P0 优先）」一节（8 行）
> - `~/.agents/skills/INDEX.md` 由 `build_skill_index.py` 重建（references 36→37）
> 回滚注意：`~/.agents/skills` 是 git 仓库且本次编辑前已有他人未提交改动（ccq/review-panel 当天 15:3x 的改动），
> **不要** 直接 `git checkout -- <file>`（会连带回退别人的改动）；按本文件的草案段手工反向编辑即可。
> 对应轮次：R81–R90。判据正文见 `rounds/R41-50.md`（R49 四判据）与 `rounds/R61-70.md`（R63 两栏清单）。

## 0. 一句话

不是「加一条规则禁止加锁」，而是把**锁的必要性**变成必须先回答的问题、把**锁的正确性**变成可机检的问题、把**判定权**从模型手里拿走。

## 1. 四处变体对比

| 方案 | 做什么 | 成本 | 判断 |
|---|---|---|---|
| A（推荐） | `safe-concurrency` 加「服务端锁预算」章（正文 3 行路由 + `references/lock-budget.md` ≈60 行） | 1 文件 + 1 新 reference，无新 skill/脚本 | 建议批 |
| B（否决） | 新建并发设计 skill | 新触发面、新索引项 | 否决（E21/E98） |
| C（推荐） | 改写 `continuous-code-quality` §3 并发行（1 行） | 1 行 | 必须批（当前措辞反向激励） |
| D（推荐） | `review-panel` 加「并发高风险 diff」一节（≈15 行） | 1 文件 | 建议批 |

净增 ≤90 行；不新增 skill、不新增独立脚本、不新增自动化；批次 1 与批次 2 分开提交，可独立回滚。

## 2. 草案文本（供 owner 审阅）

### C：`continuous-code-quality/SKILL.md` §3 领域证据门禁 · 并发行

原文：

```
| 并发 | 共享状态有锁/信号量/通道约束，无 goroutine 泄漏（对应 SIGKILL 摩擦）；Go 竞态专项（`-race` 归因 / 锁层级）→ `$go-concurrent-qc` |
```

改为（一行）：

```
| 并发 | 先证明共享必要并选最低结构（不可变/单写者/分片/约束/乐观锁）；确需互斥时给四判据证据（真实共享、真实并发写者、替代已评估、临界区最小化且锁内无 I/O/await/sleep/调用）+ 锁序；无 goroutine 泄漏（对应 SIGKILL 摩擦）；`-race -count=20` 未红 + 并发确实发生；判据表 → `$safe-concurrency` 服务端锁预算章，语言铁律 → `.cold/backend-code-quality/references/concurrency-coding.md` |
```

### A：`safe-concurrency/SKILL.md` 末尾新增章（≤3 行路由）

```
## 服务端锁预算（必须先进这里）

当改动触及共享可变状态、锁、事务、goroutine/任务池、async 资源：先过 `references/lock-budget.md`（四判据 + 决策表 + 审五问 + 失败动作）。缺证据不批；`-race` 只能证伪不能证明。
```

`safe-concurrency/references/lock-budget.md`（≈60 行）骨架：

1. **四判据**（缺一不批）：真实共享可变状态；真实并发写者；替代方案已评估且给出不选理由；临界区最小化且锁内无 I/O/await/sleep/外部调用、锁序已声明。
2. **决策表**：消除共享 → 不可变/值拷贝 → 单写者/分区/Actor → 唯一约束/幂等键 → 乐观版本 + 有限重试 → 互斥锁。
3. **审五问**：锁保护什么/谁写；持锁多长（吞吐上界 ≈1/持有时间）；锁内有没有阻塞调用；锁对象是否私有（禁 Boolean/Integer/字面量）；锁序表是否更新。
4. **反例 3 条**：锁内 `sleep`/`races`；无索引 `FOR UPDATE` 锁表；`check-then-act` 加锁仍竞态。
5. **验证**：`go test -race -count=20`（单个包）、并发 lint、数线程证明并发真实发生；模型可提修复，不可宣布「无竞态」。
6. **指针**：语言铁律 = 冷存 `backend-code-quality/references/concurrency-coding.md`；检查器 = `.cold/go-concurrent-qc`。

### D：`review-panel/SKILL.md` 新增一节（≤15 行）

```
## 并发高风险 diff（P0 优先）

触发：`git diff` 命中锁/事务/goroutine/task/channel/共享可变状态/async 资源，或任务文本含「并发/锁/竞态/幂等/事务」。
必填：锁→保护对象→获取点→顺序→锁内调用；事务边界与索引；连接池上限与等锁风险。
两栏清单（权威表见 `$safe-concurrency` 的 lock-budget，不在此复制）：必要性 5 条 / 正确性 5 条。
输出必须含「删锁候选」一节（可为空 → 写明原因）。
关闭条件：检查器结果（-race / 并发 lint / 重复跑）或人工确认；禁止「模型认为安全」。
严重度沿用本文件 §1；示例：死锁/连接耗尽/数据损坏=P0；锁内 I/O、锁序不清=P1；多余锁=P2。
```

## 3. 触发样例（回归用）

正例（必须触发）：`给库存扣减加个锁` / `并发下会重复扣款` / `把 Mutex 换成 RWMutex` / `订单查询加 FOR UPDATE` / `起个 goroutine 池跑批` / `这里要加事务`。
反例（不应触发）：`改一下页面样式` / `这个纯函数解析 JSON` / `只读报表查询` / `更新 README`。

判据优先级：`git diff` 命中 > 任务文本命中；误触发按台账记录，连续 2 次误触发等价规则需改写。

## 4. 验收与回滚

- 验收命令：见 R87（research-check 100 轮；`-race -count=20` 单包；并发 lint；触发判据自检；skill-audit；3 例历史 diff 回放；`ai-agent run gate`）。
- 生效判据：3 例回放里清单能给出可执行结论，且「删锁候选」至少命中 1 例为真候选；`-race` 在 20 例回放中至少发现 1 个真实问题或 0 误报。
- 回滚：三处均为文本条款，`git checkout -- <file>` 撤回即可；无数据/部署残留。批次 1、2 分开提交。

## 5. 需要 owner 说的那句话

「批次 1/2 可以改」（或「只改 X」）。未获批前，R92 的「可立刻做」三项仍可在评审里手工执行。
