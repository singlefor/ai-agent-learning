---
title: "相关 Skill 优化方案（只读盘点 + 待批方案）"
---


日期：2026-12-28 · 状态：**未改动任何共享 skill**（owner 确认后按批次执行）。
盘点对象：`$HOME/.agents/skills/`（53 项，2026-12-28 实测）+ 本地关键 skill 全文已读：`execution-control-plane`、`review-panel`、`business-logic-fast-mapping`、`opc-operating-system`、`communication-leadership`、`skill-governance`、`delivery-no-pseudoblock`、`compress-50`、`deep-research`。

## 1. 现状：模型库在 skill 里的承载度

| 主题 | 现状 | 判定 |
|---|---|---|
| 第一性原理/证据阶梯/预注册/停止条件 | `execution-control-plane` 已有（五问、L0–L6、staged-continuous-optimization 100 轮协议） | 已有，不重复写 |
| 红队/多角色评审/严重度 | `review-panel` 已有（P0–P3 单源 + 红队互审） | 已有，缺“非共识/异议”3 问 |
| 业务流程建模（结果/事件/规则/数据/系统） | `business-logic-fast-mapping` 已有 | 已有，但**不含组织设计**（决策权/团队切分/激励） |
| 一人公司经营 OS（方向/记忆/执行/接口/学习） | `opc-operating-system` 已有 | 已有，但**不含人生/行为层**（id-then、runway、组合、复盘节律） |
| 表达主线/受众契约 | `communication-leadership` 已有 | 已有，与书面化叙事可互链 |
| 非共识判定/ACH/概率化/失败模式 | **无** | 缺口 |
| 组织设计卡（Conway/Team Topologies/双元/决策权/激励/组织学习） | **无** | 缺口 |
| 人生行为（if-then/组合/人生设计/复盘节律/知识） | **无**（仅 opc 的经营向） | 缺口 |

结论：缺的不是第 54 个 skill，而是**一份可检索的模型 reference**——本地 82 张卡里 68 张无承载、14 张部分承载（见 `INVENTORY.md`）。

## 2. 方案对比

| 方案 | 做法 | 成本 | 风险 | 结论 |
|---|---|---|---|---|
| **A（推荐）** | 新增 `execution-control-plane/references/thinking-org-life-models.md`（≤180 行），`SKILL.md` 参考索引 +1 行指针 | 1 个文件 + 1 行 | reference 膨胀→设行数上限与复核日 | P0 |
| B | 新建独立 skill `thinking-models`（SKILL.md + references + scripts） | 高：触发词与 3 个已有 skill 冲突、上下文预算、维护队列 | 新触发词互相抢路由，且无真实使用数据证明需要 | 观察，条件触发 |
| C | `review-panel` 增补 3 个固定问题（pre-mortem / 证伪证据 / 真实异议） | 3 行 | 形式化风险 | P1（A 之后） |
| D | `opc-operating-system` 增补 `references/life-and-behavior.md`（≤120 行） | 1 个文件 + 1 行指针 | 医疗/心理越界→写明“不做临床建议” | P1 |

### 为什么 A 排在前面（不是“偷懒”）
1. `execution-control-plane` 是任何非 micro 任务的入口，挂参考索引不新增触发词（无路由冲突成本）。
2. compress-50：净增 = 1 行指针（`SKILL.md`）+ 1 个 reference（非代码，行数硬上限 180）；符合“普通任务净增 ≤0 允许有 `reason+owner+失效条件` 的棘轮理由”。
3. 单一事实源：模型卡只写一次；其它 skill 只放指针不复制正文（skill-governance 硬规则 6）。

## 3. 批次与改动清单（owner 确认后执行，一次一个 owner）

### 批次 1（P0）：A 方案
- 新建：`$HOME/.agents/skills/execution-control-plane/references/thinking-org-life-models.md`
  - 结构（≤180 行）：`0 用法与证据等级` → `1 非共识判定卡` → `2 认知/思维卡` → `3 个人行为卡` → `4 组织设计卡` → `5 人生行为卡` → `6 待补证清单` → `7 复核日/删除条件`。
  - 每张卡 4 字段（≤4 行）：`结论 / 证据(IDs+等级) / 边界反例 / 落地动作`。
  - 内容来源：本目录 `rounds/R01-82.md` 与 `INVENTORY.md`；C 级卡片必须显式带“启发式/待补证”。
  - 示例两条（写入时仍保留证据 ID）：
    - `R08 非共识判定卡：可证伪 / 有机制 / 有优势 / 有时间窗 / 下注可承受；缺 2 项即否决。[C]`
    - `R36 实施意图：把目标写成“当 Y 出现时做 X”；642 项检验 d=.27–.66。[A: E29–E31]`
- 修改：`execution-control-plane/SKILL.md` 参考索引加一行：
  `- 思维/组织/人生模型卡（非共识判定、TOC、双环组织、决策权、if-then、人生设计）：references/thinking-org-life-models.md。`
- 版本：`execution-control-plane` version patch +1；记录 owner 与复核日 **2027-03-31**；删除条件：>180 行或 3 个月无人引用 → 合并/降级。

### 批次 2（P1）：C 方案（review-panel 3 问）
在 `review-panel/SKILL.md`「多 Agent 红队互审」节的输出矩阵前加 3 条（不新增角色/脚本）：
- 若这个方案已经失败，最可能原因是什么？（pre-mortem，E12）
- 哪条证据是在“证实”而非“证伪”？哪条是未知却写成已知？（ACH，E80）
- 反对意见是真实异议还是形式角色（devil's advocate）？（E47/E48）
验收：用 3 个历史评审记录回放，3 问各至少产出 1 条可执行发现或明确“无发现”。

### 批次 3（P1）：D 方案（opc 人生/行为 reference）
新建 `opc-operating-system/references/life-and-behavior.md`（≤120 行）：R36 if-then、R39/R82 复盘节律、R45 runway、R71 组合（健康/关系/事业/财务/意义）、R42 停止清单、R47 边界；声明“不构成医疗/心理/法律建议”；SKILL.md 参考索引 +1 行。
验收：`check_os_brief.py --selftest` 仍通过；2 条 if-then 样例可填。

### 批次 4（观察）：B 方案升级条件
- 触发条件（任一）：① 月触发 ≥5 次“思维模型/非共识/组织设计/人生规划”且 A 方案命中率 < 50%；② A reference 被证明超 180 行且无法裁剪；③ 出现 ≥3 个不同 skill 引用同一模型卡。
- 不满足 → 不做。复核日 2027-03-31。

## 4. 触发样例（验收用，5 正 5 反）

正例（应触发 A/C/D 中的入口，读到模型卡或 review-panel 3 问）：
1. “帮我看看这个判断是不是真正的非共识。”
2. “多数人都说 X，我想知道我怎么检验它。”
3. “我们公司现在 30 人，组织该怎么设计、决策权怎么分？”
4. “我今年复盘该从哪几个维度看？定几条 if-then。”
5. “用 ACH / pre-mortem 把这个方案过一遍。”

反例（不应触发，走原有 skill）：
1. “把 README 的标题改成小写。”
2. “跑一下单测。”
3. “这个 Go 函数为什么 nil？”
4. “把表格字段对齐一下。”
5. “今天天气怎么样？”

## 5. 验收命令（落地时执行并留存输出）

```bash
# 1) 结构/引用/指纹（按 skill-governance 规定泳道）
node "$HOME/.codex/skill-share/scripts/skill-governance.mjs" audit --summary
# 2) 参考索引与文件存在性（skill-governance 的 refs 检查；具体入口按本地脚本）
ls -l "$HOME/.agents/skills/execution-control-plane/references/thinking-org-life-models.md"
# 3) 行数预算
wc -l "$HOME/.agents/skills/execution-control-plane/references/thinking-org-life-models.md"   # 期望 ≤180
# 4) 防膨胀（compress-50）
node "$HOME/.codex/skill-share/scripts/compress-50.mjs" snapshot --root "$HOME/.agents/skills" --target execution-control-plane --name ecp-models
# 5) 触发样例：5 正 5 反人工/脚本评（记录命中率）
```

未执行的命令一律记 `NOT_RUN`，不得写成 PASS。

## 6. 非目标与回滚
- 不改 `review-panel` 的 P0–P3 定义；不改任何既有正文规则；不加定时自动化（skill-governance 硬规则 5）。
- 不写死设备家目录（用 `$HOME`）。
- 回滚：删除新增 reference + 还原 SKILL.md 的一行指针（改动前先 `cp` 备份到 `~/.orca/shared/skill-backups/`）。
- 最坏影响面：误触发 → 只多读一份 reference 的上下文；不会改生产、不会写外部系统。
