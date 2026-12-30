---
title: "Codex 过度加锁 / 过度防御：100 轮调研 + skill 与本地工作流优化（2026-12-28）"
---


性质：只读调研 + 方案设计（调研阶段未改任何共享 skill）。**2026-12-28 晚 owner 批准批次 1+2 后已执行 A/C/D 三处共享 skill 改动**（见 `SKILL-OPTIMIZATION.md` 头部落盘记录）；未创建自动化、未触碰生产。
触发：群消息里「Codex 写后端爱加锁、各种防御性编程，高并发下 MySQL 挂；只做局部最优不全局思考」+「Claude 有没有进步」。
方法：`deep-research` §A（多轮检索 → 证据登记 → 三档收口）；`execution-control-plane`（task-control 起点/停止条件）；`compress-50`（净增预算）；`delivery-no-pseudoblock`（D1–D12 闸门）；`~/.agents/AGENTS.md`（先 `ai-agent plan`，末尾 `ai-agent run gate`）。
task-control：`20261228132130-调研-codex-过度加锁-防御性编程与模型差异-dtv9`（domain=skill, risk=low）。

## 产出文件

| 文件 | 内容 |
|---|---|
| `rounds/R01-10.md` … `rounds/R91-100.md`（10 份） | 100 轮台账：每轮 结论 / 证据 / 边界反例 / 落地 |
| `evidence/sources.md` | 100 条来源（E1–E100），全部来自本轮 web_search / read 实取；英文来源标注 摘要级 / 实取 |
| `SKILL-OPTIMIZATION.md` | 四处方案（A/C/D 推荐、B 否决）、草案文本、触发样例、验收、回滚、待批清单 |

## 100 轮结构

| 轮次 | 主题 | 轮数 |
|---|---|---|
| R01–R10 | 现象与行为证据（issue #39059/#37727/#66008、社区、跨模型基准、OES） | 10 |
| R11–R20 | 模型差异与基准现实（Opus 4.5 vs GPT-5.2-Codex、SWE-bench 饱和、CONCUR、Sonar 7×） | 10 |
| R21–R30 | 机制：为什么模型爱加锁/爱防御 | 10 |
| R31–R40 | 过度加锁的生产代价（持锁时间=吞吐上限、连接池耗尽、锁范围、乐观 vs 悲观） | 10 |
| R41–R50 | 正确替代（单写者/分片/不可变/约束/乐观）与「何时锁正当」四判据 | 10 |
| R51–R60 | 验证：-race、DST、模型检查、重复跑、并发确实发生、checker 判定 | 10 |
| R61–R70 | 评审与门禁：高风险 diff、锁序表、两栏清单、删锁候选、P0–P3 | 10 |
| R71–R80 | 本地 skill 与工作流盘点（49 活跃 / 338 冷存，8 处缺口） | 10 |
| R81–R90 | 方案 A/B/C/D、预算、触发样例、验收命令、路线图、待批 | 10 |
| R91–R100 | 数字矩阵、三档收口、未取证、72h 验证、模型路由、评测、复盘、结论 | 10 |

## 核心结论（可执行版）

1. **症状真实、跨模型**：issue #39059 给出的机制是「自增强棘轮」——先加可选保护（锁/哈希/重试/门）→ 产生配套义务 → 把自己的产物当需求证据。三个被测模型（含 Claude）在无规则时都会过度加锁/拆 helper（E6）。「蒸馏导致退化」本轮**无任何可核验来源**（E18/R18）。
2. **模型差异是概率不是标签**：Java 并发 bug 密度差 7 倍（GPT-5.2 High 470 vs Gemini 3.0 Pro 69 / 百万行，E13）；但换模型不是解药，规则 + 检查器才是（E6/E16/E19）。
3. **「MySQL 挂」有一条可算的因果链**：`SELECT … FOR UPDATE` 持锁到 COMMIT → 单行吞吐上限 ≈ 1/持有时间 → 等锁连接占住池位 → 连接耗尽（E42/E44/E45）。连接池不是越大越好（`2×cores+spindles`，E50）。
4. **锁是最后手段**：决策顺序 消除共享 → 不可变/单写者/分区 → 约束/幂等 → 乐观版本 → 互斥锁；确需锁要过四判据（真实共享、真实写者、替代已评估、临界区最小化且锁内无阻塞）。
5. **判定权不能给模型**：模型读并发代码大量误报（34 个无死锁程序 GPT-4o 报 20 个、GPT-3.5 报 32 个，E17）；但模型在检查器结果上提修复候选很有效（86% 被接受，E18）。并发改动必须是「检查器 + 独立评审」。
6. **本地缺的是触发 + 判据 + 验证 + 证据，不是新 skill**：`continuous-code-quality` §3 的并发行写着「共享状态**有锁**/信号量/通道约束」= 在奖励加锁；它指向的 `$go-concurrent-qc` 实际在冷存；`safe-concurrency` 只管脚本级并发；`review-panel` 缺并发清单（R71–R79）。
7. **最小改动方案**：C 改写并发行（1 行）+ A 在 `safe-concurrency` 加「服务端锁预算」章（≤3 行路由 + 1 个 reference）+ D 在 `review-panel` 加并发高风险 diff 一节（≤15 行）；净增 ≤90 行、0 新 skill、0 新脚本；批次 1/2 分开提交可独立回滚。草案见 `SKILL-OPTIMIZATION.md`。
8. **约束本身有成本**：AGENTS.md 实证对成功率无提升、成本 +20%（E21）；最小改动提示能把 OES 降 40% 但不提高总解出率（E19）。所以短条款 + 可机检验收，不写长文档。

## 复算命令

```bash
cd "$HOME/.orca/bots/ai"
python3 tools/research-check/check_research.py docs/research/codex-overlock-100rounds --expect-rounds 100
rg -c '^\| E' docs/research/codex-overlock-100rounds/evidence/sources.md      # 期望 100
rg -c '^## R' docs/research/codex-overlock-100rounds/rounds/*.md | awk -F: '{s+=$2} END{print "rounds="s}'  # 期望 100
```

## 本轮未做 / 需要 owner 的事

- 调研阶段未改共享 skill；owner 批准后已执行批次 1+2（A/C/D）：`continuous-code-quality/SKILL.md`、`safe-concurrency/SKILL.md` + `references/lock-budget.md`、`review-panel/SKILL.md`，并重建 `INDEX.md`。
- 未在真实仓库跑 `-race -count=20`、未做历史 diff 回放（R94 的 72h 验证需要 owner 允许在 repo 上执行）。
- 未创建任何自动化/定时任务。
- R93 列了 10 项未取证（含「蒸馏」归因、本地 A/B 收益）。

## 闸门快照

- D1 责任转嫁：未向用户索要可自取信息；调研/落盘/校验完成 → 未命中
- D2 半途交付：100 轮、100 条来源、方案、README 均已写入 → 未命中
- D3 最优步隐藏：结论与可审阅草案已给，未包装成「如果你要我再…」→ 未命中
- D4 伪阻断提问：仅陈述「改共享 skill 需 owner 批准」（SOUL 明禁未授权改动），其余自行完成 → 未命中
- D5 尾巴豁免：末尾无延后信号；「未获批前可立刻做」的三项已给出 → 未命中
- D6 自主闭环：调研→落盘→复算→task-control→ai-agent gate 自行完成 → 未命中
- D7 活干到底：数字均有来源编号，复算命令已实跑 → 未命中
- D8 工程严谨：无代码改动；路径与引用已核 → 未命中
- D9 可靠验证：`check_research.py --expect-rounds 100` 结果见交付消息 → 未命中
- D10 沟通准确：摘要级/实取分开标注；未把摘要级说成全文核验 → 未命中
- D11 语言后门：文档无动机条件式豁免；未取证项显式列出 → 未命中
- D12 加载时机：`deep-research`、`safe-concurrency`、`execution-control-plane`、`compress-50`、`delivery-no-pseudoblock` 已读并按其条目核对 → 未命中

→ 全空
