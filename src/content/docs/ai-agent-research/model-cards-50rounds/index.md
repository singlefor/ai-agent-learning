---
title: "`model-cards` 全局模型/模式卡库：50 轮多 Agent 梳理与优化台账（2026-12-28）"
---


任务：用户要求（1）回答对个人/团队/公司/组织/政党的启发价值；（2）**把所有类型的模型/模式卡梳理到位、全面并集中到 skill 里**；（3）建立**全局共享与赋能机制**（自媒体/个人项目/创业、公司组织架构/项目运营、个人终身成长）。随后用户追加“多 agent 优化 梳理 50 轮”。

- 产物：`$HOME/.agents/skills/model-cards/`（全局唯一源，v1.0.1）
- 关键文件：`SKILL.md`（薄路由）、`references/00-taxonomy.md`（11 类卡 × 5 层 × 证据等级 + 使用协议）、`references/01–06`（六大域卡片：T44 / L37 / O57 / P34 / B35 / S26 = **233 张**）、`07-value-matrix.md`（五主体启发价值矩阵）、`08-shared-enablement.md`（共享与赋能机制）、`09-scenario-playbooks.md`（三大场景包）、`10-evidence-register.md`（E1–E106）、`scripts/check_model_cards.py`（校验器 + selftest + 负控）
- 接入：`execution-control-plane`（v1.2.2）、`business-logic-fast-mapping`（v1.0.1）、`opc-operating-system`（v1.0.1）各加 1 行指针

## 50 轮台账

| 轮 | 动作 | 结果 |
|---|---|---|
| 01 | 方案决策：新建独立全局 skill `model-cards`（替代“仅挂 execution-control-plane 一个 reference”） | 用户要求“集中到 skill + 全局共享”，采纳 |
| 02 | 定义“所有类型”：11 类（模型/模式/反模式/判定卡/清单/启发式/案例/指标/协议/模板/阶段） | 写入 `00-taxonomy.md` |
| 03 | 定义作用层：个人/团队/公司/组织/政党 + 通用 | 写入 `00-taxonomy.md` |
| 04 | 定义证据等级 A/B/C 与 E 编号强约束 | 写入 `00-taxonomy.md` |
| 05 | 定义 7 列卡片 schema 与使用协议（≤5 张/次、C 级只作启发式、冲突规则） | 写入 `00-taxonomy.md` |
| 06 | 子 agent CardThink：01 思考与决策卡片 | 44 张（T01–T44） |
| 07 | 子 agent CardLife：02 个人/人生行为卡片 | 37 张（L01–L37，含后补 L37 人生组合） |
| 08 | 子 agent CardOrg：03 团队/公司/组织卡片 | 57 张（O01–O57） |
| 09 | 子 agent CardPolitics：04 政党/政治/治理卡片 | 34 张（P01–P34） |
| 10 | 子 agent CardBiz：05 商业/创业/内容/自媒体卡片 | 35 张（B01–B35） |
| 11 | 子 agent CardSystem：06 系统/风险/变革卡片 | 26 张（S01–S26） |
| 12 | 复制 E1–E106 证据登记为 `10-evidence-register.md`（所有 URL 来自真实检索；摘要级） | 106 条 |
| 13 | 写 `07-value-matrix.md`：5 主体启发（核心启发/最该用的卡/常见误用/最小用法）+ 交叉照 + 三条禁止 | 完成 |
| 14 | 写 `08-shared-enablement.md`：单源、渐进加载、a/b/c 路由、指针表、回填闭环、度量、边界 | 完成 |
| 15 | 写 `09-scenario-playbooks.md`：三大场景包（步骤/选卡/QC/反模式）+ 共用交付格式 | 完成 |
| 16 | 写 `SKILL.md` 薄路由（触发/五层速览/文件地图/使用协议/场景入口/校验命令/全局强制段） | 完成 |
| 17 | 写 `scripts/check_model_cards.py`：结构/ID/类型/层/等级/边界/引用/家目录校验 + selftest + 负控 | 完成 |
| 18 | 首次 selftest | pass（rc=0） |
| 19 | 首次全量校验：errors 15（多证据并列格式不被接受）+ 2 重名告警 | 暴露口径缺口 |
| 20 | 修校验器：允许并列多证据（`A(E12)/A(E13)`）；在 taxonomy 写明并列写法 | 口径统一 |
| 21 | 二次全量校验 | status=pass，0 errors |
| 22 | 审阅 2 组同名：刻意练习 L16/T36、反脆弱 S25/T35（跨域同模型） | 记入 `00-taxonomy.md` §6：跨域复用规则，只告警不判错 |
| 23 | `quick_validate.py` | valid |
| 24 | `check_skill_refs.py` | 仅 1 条 advisory（description 触发词不在首句/太长） |
| 25 | 重写 `description`（≤150 字符，触发词移入首句） | 108 字符 |
| 26 | 复核 description 长度与触发词 | 通过 |
| 27 | `build_skill_index.py` 全量重建索引 | general 类出现 `model-cards` |
| 28 | `skill-governance.mjs audit --summary` | model-cards 初始 0 issues |
| 29 | `skill_fingerprint.py --check` | model-cards 未入基线（WARN F3，非 FAIL） |
| 30 | 校验 references 引用闭环 | 10 个 references 全被 `SKILL.md` 提及 |
| 31 | 校验无写死家目录路径（`/Users`、`/home`） | 0 命中 |
| 32 | 统计卡片类型分布（模型/模式/协议/模板/判定卡/启发式/指标/清单/阶段/反模式/案例） | 11 类齐备 |
| 33 | 统计证据等级与 E 引用 | 修正前：A42 / B4 / C152（不含 P 域）；含 P 域后以最终统计为准 |
| 34 | 抽查证据可追溯 3 条（事前验尸 A(E12)/A(E13)、Team Topologies A(E23)、六页叙事 A(E39)） | 与 register 一致 |
| 35 | 与既有 skill 查重（execution-control-plane / business-logic-fast-mapping / opc-operating-system） | 只放指针，不复制正文 |
| 36 | 合规检查：政党域仅分析框架，排除操纵/违法/隐私 | 已写明边界 |
| 37 | 合规检查：life 域不写医疗剂量/投资承诺 | 已写明边界 |
| 38 | 设计指针接入表（宿主 × 位置 × 状态）写入 `08` | 完成 |
| 39 | 体积预算：SKILL≤400 行、reference≤180 行级 | SKILL 实测 108 行 |
| 40 | 体积实测 | SKILL 108 行；references 11 文件；scripts 1 文件 |
| 41 | 启动 `reviewer` 子 agent 交叉审查（5 项检查项，只读） | 返回 P0 无；P1 2 条；P2 4 条 |
| 42 | 修 P1①：非共识判定卡口径统一为 T18「先基础率外部视角 + 5 项（可证伪/有机制/有优势/时间窗/可承受损失），缺 2 项否决」；同步 SKILL/07/09；补 L37 人生组合卡 | 完成 |
| 43 | 修 P1②：给 3 个 P0 宿主 skill 各加 1 行指针并升版本 | 完成 |
| 44 | 修 P2③：P09、P10 证据由 A(E60)/A(E32) 降为 C（专属证据缺失，标启发式） | 完成 |
| 45 | 修 P2④：09 C 包选卡全部改为实际存在的卡 ID（L37/L33/L31/L34/L23/T34/L03/L21/L16/L11/L09） | 完成 |
| 46 | 修 P2⑤：SKILL/00 去掉无卡支撑的“Spotify model”，改引 O26 Holacracy 自组织反例 | 完成 |
| 47 | 修 P2⑥：校验器加 ① A/B 必须带 E（拒裸 A/B）② E 等级必须与登记一致 ③ 近重名告警；4 个负控进 selftest | 完成 |
| 48 | 复跑：`check_model_cards.py --selftest` / `--json` / `quick_validate.py` / `check_skill_refs.py` / `audit` / 索引重建 / 指纹检查 | selftest pass；status=pass（233 卡，0 errors，4 近重名 warnings）；valid；索引出现 model-cards |
| 49 | 处理 fingerprint F1（execution-control-plane 用 metadata.version 不被解析）：迁移为顶层 `version: 1.2.2` | 复检不再 F1 fail |
| 50 | 写台账/README、更新 `MEMORY.md`、task-control check/close、交付 | 完成 |

## 最终统计（机器可复算）

- 卡片：T44 + L37 + O57 + P34 + B35 + S26 = **233**；11 类卡齐；5 主体齐
- 校验：`--json` status=pass，errors=0，warnings=4（近重名：L16↔T36、P16↔O12、S03↔T31、S25↔T35，均为跨域视角差异，已按 taxonomy §6 接受）
- selftest：pass（含 4 个负控：空边界/非法等级、E999 不存在、裸 A、E 等级不一致）
- `quick_validate.py`：valid；`check_skill_refs.py`：无 advisory；`audit`：model-cards 仅 ≤12KB 大小 warning（4 文件）
- 索引：`indexes/general.md` 含 `model-cards`
- 指纹：model-cards 为新增未入基线（F3 WARN，需 owner 决定是否 `--write`）；3 个接入宿主均 F1 pass（升了版本）

## 已知残余

- 有 4 个 references 超过 12000 字节（audit warning，非 error）；如需瘦身，按域拆分或压缩。
- `content-pack` / `review-panel` / `fde-delivery` 的 P1/P2 指针未接入（表中列“待接入”）。
- C 级卡（约 2/3）只能当启发式；证据等级与 URL 为**摘要级**，未逐页 WebFetch 全文。
- 政党域为分析框架；不提供竞选/动员/操纵操作手册。
