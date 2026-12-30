---
title: "证据源登记（2026-12-28）"
---


状态说明：全部 URL 来自本轮 `web_search` 的真实检索返回与 `read` 实取正文；标注「实取」的已核对正文，标注「摘要级」的只核对了检索摘要。**不把摘要级写成全文已核验。**
分级：A=多独立来源/权威一手（官方文档、论文、官方仓库）；B=单源/社区/博客；C=推理或待补证（无对应条目）。

| ID | 文献/页面 | URL | 支撑轮次 | 级别 |
|---|---|---|---|---|
| E1 | openai/codex #39059 · GPT-5.6 Codex 自增强防御/治理机制（实取正文） | https://github.com/openai/codex/issues/39059 | R01 R02 R06 R21 R24 R29 R100 | A |
| E2 | openai/codex #37727 · Performance unacceptable（失去大局观、40% 周配额） | https://github.com/openai/codex/issues/37727 | R03 | A |
| E3 | openai/codex #66008 · excessive defensive engineering, prolonged deliberation | https://github.com/openai/codex/issues/66008 | R04 | A |
| E4 | kiteretsu903/codex-please-stop-overdefending · 57 个真实 PR 的 AGENTS.md 基准 | https://github.com/kiteretsu903/codex-please-stop-overdefending | R01 R86 | A |
| E5 | 该仓库 AGENTS.md 原文（728 词，实取） | https://raw.githubusercontent.com/kiteretsu903/codex-please-stop-overdefending/main/AGENTS.md | R08 R64 R68 R69 R81 R88 R97 | A |
| E6 | 该仓库 anti-patterns.md（实取：三个模型都过度加锁/拆 helper） | https://github.com/kiteretsu903/codex-please-stop-overdefending/blob/main/docs/anti-patterns.md | R06 R07 R17 R19 R64 R68 | A |
| E7 | BSWEN · How Do I Stop Codex from Over-Engineering Solutions | https://docs.bswen.com/blog/2026-03-18-codex-over-engineering-solutions | R05 | B |
| E8 | Reddit r/codex · GPT-5.6 Sol (High+) over-engineering | https://www.reddit.com/r/codex/comments/1uuo6x4/how_to_keep_gpt56_sol_high_from_overengineering | R05 | B |
| E9 | OpenAI Community · Preventing Overengineering and Project Bloat in Codex | https://community.openai.com/t/preventing-overengineering-and-project-bloat-in-codex/1411969 | R05 | B |
| E10 | tianpan.co · The Agent That Refuses to Fail Loud | https://tianpan.co/blog/2026/05/14/agent-refuses-to-fail-loud-fallbacks-mask-regressions | R22 R28 | B |
| E11 | arXiv 2611.19886 · Recovery Gone Too Far: Risky Fallback in LLM Agents | https://arxiv.org/html/2611.19886 | R22 R28 | A |
| E12 | ACL EMNLP 2026 · The Autonomy Tax: Defense Training Breaks LLM Agents | https://aclanthology.org/2026.emnlp-main.52 | R22 R30 R99 | A |
| E13 | Sonar · GPT-5.5's biggest blind spot（并发 bug 密度 7x 差，实取） | https://www.sonarsource.com/blog/gpt-5-5-biggest-blind-spot | R10 R16 R20 R26 R36 R40 R58 R73 R83 R91 | A |
| E14 | Sonar · LLM Leaderboard（并发/各类 bug 密度口径） | https://www.sonarsource.com/the-coding-personalities-of-leading-llms/leaderboard/ | R16 R58 | A |
| E15 | arXiv 2603.03683 · CONCUR 并发代码生成基准 | https://arxiv.org/abs/2603.03683 | R15 R20 R54 | A |
| E16 | si-architecture.org · Concurrent code from a model needs a checker（实取） | https://si-architecture.org/concurrent-code-generation.html | R15 R26 R27 R30 R54 R55 R56 R60 R61 R80 R84 R92 R94 R96 R100 | A |
| E17 | arXiv 2501.14326 · Jain & Purandare：模型读并发代码大量误报 | https://arxiv.org/abs/2501.14326 | R17 R27 R60 R65 R93 | A |
| E18 | arXiv 2504.15637 · Dr.Fix：检测器判定的并发修复（86% 被接受） | https://arxiv.org/abs/2504.15637 | R55 R57 | A |
| E19 | arXiv 2612.04613 · Don't Over-Engineer It（OES，实取摘要） | https://arxiv.org/abs/2612.04613 | R09 R21 R23 R70 R81 R85 R89 R91 R96 R98 R100 | A |
| E20 | i10x · Minimal prompt 对各模型补丁体积与解出率（同 E19 的二手表） | https://i10x.ai/news/ai-coding-agents-over-engineering-minimal-change-prompt-study | R89 R98 | B |
| E21 | arXiv 2602.11988 · Evaluating AGENTS.md（无成功率提升、成本 +20%） | https://arxiv.org/html/2602.11988v3 | R71 R78 R79 R82 R85 R90 | A |
| E22 | aaif.io · Measuring AGENTS.md: Five-Run Benchmark Results | https://aaif.io/blog/measuring-agents-md-what-five-runs-show-that-one-doesn-t | R22 | B |
| E23 | arXiv 2611.20595 · SilentGuard 不变量驱动的 harness 校验 | https://arxiv.org/html/2611.20595 | R28 | A |
| E24 | arXiv 2611.04320 · Planning-Coding Separation in LLM Code Generation | https://arxiv.org/html/2611.04320 | R24 | A |
| E25 | arXiv 2603.03406 · Review Beats Planning（实取正文） | https://arxiv.org/html/2603.03406 | R25 | A |
| E26 | arXiv 2606.20629 · Specialize Roles, Mix Deployments（角色分工与成本） | https://arxiv.org/html/2606.20629 | R26 | A |
| E27 | OpenAI · Why we no longer evaluate SWE-bench Verified | https://openai.com/index/why-we-no-longer-evaluate-swe-bench-verified | R12 | A |
| E28 | OpenAI · Separating signal from noise in coding evaluations | https://openai.com/index/separating-signal-from-noise-coding-evaluations | R12 | A |
| E29 | Jatin Ganhotra · SWE-bench Verified 85.8% 单文件 | https://jatinganhotra.dev/blog/swe-agents/2025/03/30/swe-bench-verified-single-file-saturation.html | R13 | B |
| E30 | Scale AI · SWE-Bench Pro | https://scale.com/research/swe_bench_pro | R14 | A |
| E31 | Epoch AI · SWE-Bench Pro review（约 30% 题目有问题） | https://epoch.ai/benchmarks/swe-bench-pro/review | R14 | A |
| E32 | arXiv 2512.18470 · SWE-EVO 长程演化 | https://arxiv.org/html/2512.18470v6 | R14 | A |
| E33 | arXiv 2610.24206 · SWE-Bench Pro V2 | https://arxiv.org/html/2610.24206v2 | R14 | A |
| E34 | llmbenchmark.ai · Claude Opus 4.5 vs GPT-5.2-Codex | https://llmbenchmark.ai/compare/claude-opus-4-5-vs-gpt-5-2-codex | R11 R95 | B |
| E35 | isitsota · Opus 4.5 vs GPT-5.2-Codex（LMArena WebDev / Terminal-Bench 2.0） | https://isitsota.com/compare/claude-opus-4-5-vs-gpt-5-2-codex | R11 R95 | B |
| E36 | Tensorlake · GPT-5.2-Codex vs Opus 4.5 vs Gemini 3 Pro 实操 | https://www.tensorlake.ai/blog/gpt5-2-codex-high-vs-opus-4-5-vs-gemini-3-pro | R11 | B |
| E37 | OpenAI · Introducing GPT-5.2-Codex | https://openai.com/research/gpt-5-2-codex | R11 | A |
| E38 | Anthropic · Introducing Claude Opus 4.5 | https://www.anthropic.com/news/claude-opus-4-5 | R11 | A |
| E39 | Anthropic · Claude Opus 4.5 System Card | https://www.anthropic.com/document/claude-opus-4-5-system-card | R11 | A |
| E40 | Vals AI · GPT-5.2-Codex（Vibe Code Bench / LiveCodeBench） | https://www.vals.ai/models/openai_gpt-5.2-codex | R11 | A |
| E41 | Artificial Analysis · Claude Code vs Codex | https://artificialanalysis.ai/agents/coding-agents/comparisons/claude-code-vs-codex | R95 | A |
| E42 | zenn · SELECT FOR UPDATE 持有时间 = 吞吐上限 | https://zenn.dev/shinagawa_web/articles/select-for-update-throughput-ceiling | R31 R91 | B |
| E43 | dev.to · FOR UPDATE caps throughput at 1/lock hold time | https://dev.to/shinagawa-web/postgres-for-update-caps-throughput-at-1-lock-hold-time-3598 | R31 R33 | B |
| E44 | DBAGlobe · Lock Contention → Connection-Pool Exhaustion | https://www.dbaglobe.com/2026/10/lock-contention-connection-pool.html | R32 | B |
| E45 | QueryTuning · Too Many Connections（487/500 空闲、11 等锁） | https://querytuning.org/posts/mysql-max-connections-flood | R32 | B |
| E46 | hibug · SELECT FOR UPDATE 无索引锁全表 | https://hibug.me/select-for-update-without-index-locks-table | R34 | B |
| E47 | Carson Ip · MySQL FK & row lock contention | https://carsonip.me/posts/fixing-slow-mysql-1-foreign-key-row-lock-contention/ | R34 | B |
| E48 | MySQL 9.7 Manual · Locking Reads | https://dev.mysql.com/doc/en/innodb-locking-reads.html | R33 R47 | A |
| E49 | breakcart · pool-exhaustion lab（热行吃光连接） | https://github.com/KunalSiyag/breakcart/blob/main/docs/labs/pool-exhaustion.md | R32 | B |
| E50 | HikariCP Wiki · About Pool Sizing（connections ≈ 2×cores + spindles） | https://github.com/brettwooldridge/HikariCP/wiki/About-Pool-Sizing | R35 R48 | A |
| E51 | Microsoft Azure · Generic Best Practices for HikariCP | https://techcommunity.microsoft.com/blog/azuredbsupport/generic-best-practices-for-hikaricp-with-azure-database-for-postgresql/4531059 | R35 R48 | A |
| E52 | VLDB · Mostly-Optimistic Concurrency Control for Highly Contended Workloads | https://www.vldb.org/pvldb/vol10/p49-wang.pdf | R39 R43 | A |
| E53 | VLDB · High-Performance Concurrency Control (single-version locking 仅在低争用短事务好) | http://vldb.org/pvldb/vol5/p298_per-akelarson_vldb2012.pdf | R39 | A |
| E54 | VLDB · Opportunities for Optimism in Contended Multicore Transactions | http://www.vldb.org/pvldb/vol13/p629-huang.pdf | R39 R45 | A |
| E55 | TUM · Scalable and Robust Latches（乐观锁多数负载更优） | https://db.in.tum.de/~boettcher/locking.pdf | R39 R45 R74 R99 | A |
| E56 | VLDB · An Evaluation of Distributed Concurrency Control（热记录决定争用） | http://www.vldb.org/pvldb/vol10/p553-harding.pdf | R39 | A |
| E57 | Tacnode · Single-Writer Principle | http://tacnode.io/glossary/single-writer-principle | R41 | B |
| E58 | Leonardo Benicio · The Single-Writer Discipline | https://blog.lbenicio.dev/post/2026/11/19/the-single-writer-discipline-partitioned-ownership-queue-affinity-and-contention-free-parallel-design | R41 R43 | B |
| E59 | HFT Engineer's Roadmap · The single-writer principle | https://hftengineer.com/posts/single-writer-principle | R41 | B |
| E60 | Marko Živković · Enforcing Invariants Without Locks | http://markozivkovic.ch/articles/genesis/28-enforcing-invariants-without-locks | R46 | B |
| E61 | Akka · Actor model intro（enforce encapsulation without locks） | https://doc.akka.io/libraries/akka-core/current/typed/guide/actors-intro.html | R42 | A |
| E62 | Go Docs · Data Race Detector（-race） | https://go.dev/doc/articles/race_detector | R51 R77 R87 R94 | A |
| E63 | Guido Battiston · Deterministic Simulation Testing in Go with synctest | https://guidobattiston.com/posts/dst-go | R53 | B |
| E64 | engineers-musings · Testing Concurrent Code Without the Flakes | https://engineers-musings.dev/blog/go/concurrency/13-testing-concurrent-code | R52 R87 | B |
| E65 | malskill · fuzzing-and-race（-race ≈2x CPU / 5–10x 内存，单独 lane） | https://github.com/AeonDave/malskill/blob/main/coding/golang-testing/references/fuzzing-and-race.md | R52 | B |
| E66 | Socratopia · AI-Generated Concurrent Code Review Checklist | https://www.socratopia.app/library/concurrent-parallel-programming-en/chapter-31 | R44 R67 | B |
| E67 | Google Eng Practices · What to look for in a code review（并行编程） | https://google.github.io/eng-practices/review/reviewer/looking-for.html | R61 R67 | A |
| E68 | Joe Duffy · Concurrency-oriented code reviews | https://joeduffyblog.com/2008/03/28/concurrencyoriented-code-reviews | R36 R49 R50 R63 R66 | A |
| E69 | freeCodeCamp · Java concurrency code review checklist | https://www.freecodecamp.org/news/code-review-checklist-java-concurrency-49398c326154 | R63 | B |
| E70 | Wavefront-Labs skills-library · reviewing-concurrent-code | https://github.com/Wavefront-Labs/skills-library/blob/main/skills/computing-software/software-engineering/code-review/reviewing-concurrent-code.md | R37 R59 R61 R62 R74 R84 | B |
| E71 | apache/cassandra · concurrency-and-locking review skill | https://github.com/apache/cassandra/blob/trunk/.claude/skills/targeted-review/references/categories/concurrency-and-locking.md | R37 R59 R62 R84 | B |
| E72 | hermes-hq/hodios · review-diff-for-concurrency-bugs prompt | https://github.com/hermes-hq/hodios/blob/main/library/software-engineering/code-review/review-diff-for-concurrency-bugs/prompt.md | R59 R84 | B |
| E73 | madisonmode · Every Line the AI Wrote Was Correct… check-then-act | https://madisonmode.com/articles/reviewing-ai-code-concurrency | R38 | B |
| E74 | kindatechnical · Reviewing AI-Written Concurrent Code | https://kindatechnical.com/concurrency-parallelism-advanced/reviewing-ai-written-concurrent-code.html | R63 R74 | B |
| E75 | technologyonthe.net · Writing Concurrent Code With LLMs (Nov 2026) | https://www.technologyonthe.net/2026/11/writing-concurrent-code-with-llms-in.html | R49 | B |
| E76 | Bitsfolio · ChatGPT Mutex and Locking Code Without Deadlocks | https://bitsfolio.com/chatgpt-mutex-locking-code-deadlocks | R07 | B |
| E77 | NHI Mgmt · Spot unsafe lock usage in AI-generated code | https://nhimg.org/faq/how-do-security-and-engineering-teams-spot-unsafe-lock-usage-in-ai-generated-cod | R07 | B |
| E78 | Buzzsprout · Why Do AI Code Async Patterns Deadlock Under Contention? | https://www.buzzsprout.com/2593606/episodes/19824214-why-do-ai-code-async-patterns-deadlock-under-contention | R36 | B |
| E79 | Testland · Concurrency Critic Agent for Claude Code | https://testland.io/plugins/qa-concurrency/agents/concurrency-critic | R79 | B |
| E80 | commitmerge · Python 排他制御の設計肥大を防ぐ | https://commitmerge.com/review-practice-python/2026-01-30/lock-exclusion-responsibility-design | R80 | B |
| E81 | ones.com · Acceptance criteria before changing lock granularity | https://ones.com/blog/what-acceptance-criteria-should-a-team-define-before-changing-lock-granularity-in-a-concurrent-application-in-2026 | R49 | B |
| E82 | CodeRabbit · Benchmarking GPT-5（并发风险发现示例） | http://www.coderabbit.ai/blog/benchmarking-gpt-5-why-its-a-generational-leap-in-reasoning | R10 | B |
| E83 | Claude Code Docs · Best practices（plan mode、SPEC.md 新会话） | https://code.claude.com/docs/en/best-practices | R61 R76 | A |
| E84 | Claude Help Center · Claude Code power user tips | https://support.claude.com/en/articles/14554000-claude-code-power-user-tips | R76 | A |
| E85 | Anthropic · The new rules of context engineering for Claude 5 | https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models | R90 | A |
| E86 | Bito · Why Claude Code plan mode falls apart on real codebases | https://bito.ai/blog/why-claude-code-plan-mode-falls-apart-on-real-codebases | R24 R97 | B |
| E87 | LangChain · How to Build a Model Router in the Harness | https://www.langchain.com/blog/how-to-build-a-model-router-in-the-harness | R89 | A |
| E88 | arXiv 2612.10245 · CodeRouteBench | https://arxiv.org/html/2612.10245 | R89 R95 | A |
| E89 | Faros AI · Is intelligent model routing enough? | http://www.faros.ai/blog/is-intelligent-model-routing-enough | R90 | B |
| E90 | OpenHands · Stop Choosing Coding Models by Hand | https://www.openhands.dev/blog/stop-choosing-models-by-hand | R90 R95 | B |
| E91 | claude-router · Model routing for coding tasks（routing benchmark） | https://github.com/alexei-led/claude-router/blob/main/docs/reports/routing-benchmark.md | R90 R95 | B |
| E92 | Cohere · Scaling agent teams: reach the frontier at 30% of the cost | https://cohere.com/blog/lessons-from-scaling-teams-of-frontier-coding-agents | R92 | B |
| E93 | openai/codex commit 93eb805 · Add a shared reader-writer lock for Python SDK tools | https://github.com/openai/codex/commit/93eb80596b33c716c3f7250bc828e53086200f11 | R08 | A |
| E94 | The Codex Book ch27 · Reader-writer admission for tools | https://xjli1972.github.io/the-codex-book-public/ch27-patterns.html | R08 | B |
| E95 | DuoBench · planner/implementer pairing benchmark | https://alejandro-ao.com/llm-planner-implementer-benchmark | R95 | B |
| E96 | orchestrator-bench · large–small LLM pair vs single large model | https://github.com/leothiemard/orchestrator-bench | R95 | B |
| E97 | MDPI · Benchmarking Planning in AI Coding Agents（四类 planning surface） | https://www.mdpi.com/2673-4591/153/1/11 | R24 | A |
| E98 | clirimajeti/agent-rules-bench · 规则放 docs 还是 lint 的基准 | https://github.com/clirimajeti/agent-rules-bench | R78 R82 | B |
| E99 | augmentcode · A good AGENTS.md is a model upgrade | https://augmentcode.com/blog/how-to-write-good-agents-dot-md-files | R78 | B |
| E100 | fy-06/agents-md-bench · 删掉无帮助的规则 | https://github.com/fy-06/agents-md-bench | R82 | B |

## 本地事实源（不单独编号，正文直接给路径）

- `~/.agents/skills/INDEX.md`（49 活跃 skill，36 带 references；`.cold` 338 项冷存）
- `~/.agents/skills/safe-concurrency/SKILL.md`（198 行，范围=脚本/CLI/任务编排并发）
- `~/.agents/skills/continuous-code-quality/SKILL.md`（§3 领域证据门禁「并发」行）
- `~/.agents/skills/.cold/backend-code-quality/references/concurrency-coding.md`
- `~/.agents/skills/.cold/go-concurrent-qc/`
- `~/.agents/skills/review-panel/SKILL.md`（P0–P3 唯一定义源 + 红队互审）
- `~/.agents/skills/execution-control-plane/SKILL.md`（task-control 工作流、domain 证据表）
- `~/.codex/skill-share/domains/`（task-control 现有 domain：code/content 等）
