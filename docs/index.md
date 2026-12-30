# AI Agent 学习笔记

AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研的长期笔记。每个文档一页，按目录分组。

来源：私有笔记仓库 `agent-architecture-notes` 自动同步；站点由 MkDocs Material 构建，GitHub Pages 托管。

## 学习笔记

- [01 · ORCA 技术实现、源码原理与架构](01-orca-implementation.md)
- [02 · Agent CLI 对比：omp / opencode / Codex / Claude Code](02-agent-cli-comparison.md)
- [03 · 自研 CLI、Agent 内核与前后端设计](03-cli-agent-frontend-design.md)
- [04 · 云端多人多 Agent 团队架构与 Token 治理](04-cloud-team-agent-token-governance.md)
- [05 · GitHub 博客 / 私有仓库可见性调研](05-github-blog-visibility.md)
- [06 · Rust 重写方案（ORCA / 自研 Agent 平台）](06-rust-rewrite-plan.md)
- [07 · 新手边学边做：Rust / Go 重写路线、开发与测试流程](07-rust-go-beginner-build-plan.md)
- [08 · 行业落地：交易所 / 金融 / 电商 / 互联网 / 跨境 / 销售](08-industry-adaptation.md)
- [09 · 扩展到 Web3 / BTC 挖矿与矿池 / 预测市场 / 公链 / 美股 / 合约 / SaaS](09-web3-mining-prediction-chain-usstocks-contracts-saas.md)
- [10 · 50 个可做方案：广扫、评分与优先落地](10-50-opportunities-research.md)
- [11 · 矿池竞品解剖：蜘蛛矿池（SpiderPool）× 币安矿池（Binance Pool）](11-mining-pool-benchmark-spiderpool-binance.md)

## AI Agent 优化调研

### codex-overlock-100rounds

- [Codex 过度加锁 / 过度防御：100 轮调研 + skill 与本地工作流优化（2026-12-28）](ai-agent-research/codex-overlock-100rounds/README.md)
- [Skill 与本地工作流优化方案（批次 1+2 已执行，2026-12-28）](ai-agent-research/codex-overlock-100rounds/SKILL-OPTIMIZATION.md)
- [证据源登记（2026-12-28）](ai-agent-research/codex-overlock-100rounds/evidence/sources.md)
- [R01–R10 现象与行为证据：Codex 过度加锁 / 防御性编程](ai-agent-research/codex-overlock-100rounds/rounds/R01-10.md)
- [R11–R20 模型差异与基准现实](ai-agent-research/codex-overlock-100rounds/rounds/R11-20.md)
- [R21–R30 机制：为什么模型爱加锁、爱防御](ai-agent-research/codex-overlock-100rounds/rounds/R21-30.md)
- [R31–R40 过度加锁的生产代价：为什么「一把锁」能把 MySQL 拖死](ai-agent-research/codex-overlock-100rounds/rounds/R31-40.md)
- [R41–R50 正确替代：少锁/无锁设计与「何时真需要锁」](ai-agent-research/codex-overlock-100rounds/rounds/R41-50.md)
- [R51–R60 验证：用检查器而不是「跑一次测试」](ai-agent-research/codex-overlock-100rounds/rounds/R51-60.md)
- [R61–R70 评审与门禁：把全局视角写进流程](ai-agent-research/codex-overlock-100rounds/rounds/R61-70.md)
- [R71–R80 本地 skill 与工作流盘点（读路径 + 现状断言）](ai-agent-research/codex-overlock-100rounds/rounds/R71-80.md)
- [R81–R90 优化方案：四处最小改动 + 预算 + 验收](ai-agent-research/codex-overlock-100rounds/rounds/R81-90.md)
- [R91–R100 收敛：数字矩阵、未取证、验证与结论](ai-agent-research/codex-overlock-100rounds/rounds/R91-100.md)

### model-cards-50rounds

- [`model-cards` 全局模型/模式卡库：50 轮多 Agent 梳理与优化台账（2026-12-28）](ai-agent-research/model-cards-50rounds/ROUNDS.md)

### non-consensus-100rounds

- [非共识思维 × 个人/公司/组织/人生 模型库：100 轮梳理与 Skill 优化（2026-12-28）](ai-agent-research/non-consensus-100rounds/README.md)
- [模型/模式沉淀清单（82 张卡）](ai-agent-research/non-consensus-100rounds/INVENTORY.md)
- [相关 Skill 优化方案（只读盘点 + 待批方案）](ai-agent-research/non-consensus-100rounds/SKILL-OPTIMIZATION.md)
- [证据源登记（2026-12-28）](ai-agent-research/non-consensus-100rounds/evidence/sources.md)
- [R01–R10 非共识思维：定义、证据、边界](ai-agent-research/non-consensus-100rounds/rounds/R01-10.md)
- [R11–R20 非共识技术：识别、检验、下注、组织化](ai-agent-research/non-consensus-100rounds/rounds/R11-20.md)
- [R21–R34 认知 / 思维模型库（14）](ai-agent-research/non-consensus-100rounds/rounds/R21-34.md)
- [R35–R48 个人行为模式（14）](ai-agent-research/non-consensus-100rounds/rounds/R35-48.md)
- [R49–R62 公司 / 组织模式（14）](ai-agent-research/non-consensus-100rounds/rounds/R49-62.md)
- [R63–R70 组织模式（续）：规模、指挥、学习](ai-agent-research/non-consensus-100rounds/rounds/R63-70.md)
- [R71–R82 人生行为模式（12）](ai-agent-research/non-consensus-100rounds/rounds/R71-82.md)
- [R83–R92 Skill 侧：把模型变成可执行的 Skill 优化](ai-agent-research/non-consensus-100rounds/rounds/R83-92.md)
- [R93–R100 收敛：矩阵、分级、证据状态、路线图、复盘](ai-agent-research/non-consensus-100rounds/rounds/R93-100.md)

### not-working-100years

- [不上班 · 自媒体 · AI 内容 ∞ 时代：100 年长期收益方案（100 轮多 Agent 调研，2026-12-28）](ai-agent-research/not-working-100years/README.md)
- [R01–R10 基线：问题定义、边界与成功标准](ai-agent-research/not-working-100years/rounds/R01-10.md)
- [R11-25 需求侧：AI 内容→∞ 时，人为什么还付钱、付钱买什么](ai-agent-research/not-working-100years/rounds/R11-25.md)
- [R26-R40 供给侧：普通人能做几十年的“东西”类别与壁垒](ai-agent-research/not-working-100years/rounds/R26-40.md)
- [R41-55 商业模式、定价与长期收益结构](ai-agent-research/not-working-100years/rounds/R41-55.md)
- [R56–R70 风险、平台机制、监管与抗脆弱设计](ai-agent-research/not-working-100years/rounds/R56-70.md)
- [R71-85 长期路线图与执行体系（1/5/10/50/100 年）](ai-agent-research/not-working-100years/rounds/R71-85.md)
- [R86–95 五套互斥的长期方案 + 决策卡](ai-agent-research/not-working-100years/rounds/R86-95.md)
- [R96–R100 收敛：方案排序、反例、90 天验证、接口与复盘](ai-agent-research/not-working-100years/rounds/R96-100.md)

### text-media-100rounds

- [纯文案自媒体 × 深度调研能力：100 轮调研（2026-12-28）](ai-agent-research/text-media-100rounds/README.md)
- [证据源清单（E001–E144）](ai-agent-research/text-media-100rounds/evidence/sources.md)
- [R01–R10｜纯文案平台盘点（一）：微信生态、小红书、知乎](ai-agent-research/text-media-100rounds/rounds/R01-10.md)
- [R11–R20｜纯文案平台盘点（二）：微博、头条系、海外与付费，以及总表](ai-agent-research/text-media-100rounds/rounds/R11-20.md)
- [R21–R30｜变现经济学：广告主预算、单价与真实到账](ai-agent-research/text-media-100rounds/rounds/R21-30.md)
- [R31–R40｜变现结构与平台长期性（算法、封号、合规、AI 治理）](ai-agent-research/text-media-100rounds/rounds/R31-40.md)
- [R41–R50｜AI 内容治理、搜索环境变化与长期资产结论](ai-agent-research/text-media-100rounds/rounds/R41-50.md)
- [R51–R60｜现状诊断：为什么"调研不深、只做 demo"](ai-agent-research/text-media-100rounds/rounds/R51-60.md)
- [R61–R70｜诊断（续）与深度调研方法论](ai-agent-research/text-media-100rounds/rounds/R61-70.md)
- [R71–R80｜调研方法论（续）与工作流改造](ai-agent-research/text-media-100rounds/rounds/R71-80.md)
- [R81–R90｜Skill / 工作流 / 架构优化方案（先调研，再落地）](ai-agent-research/text-media-100rounds/rounds/R81-90.md)
- [R91–R100｜收敛：平台答案、账号架构、30 天试点、风险与复盘](ai-agent-research/text-media-100rounds/rounds/R91-100.md)

## 每日独立产品雷达

- [每日全网独立产品雷达（总览）](ai-radar/README.md)
- [2026-12 · 4 天](ai-radar/2026-12.md)

