# AI Agent 学习笔记

AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研的长期笔记站点。

- 博客地址：https://singlefor.github.io/ai-agent-learning/
- 构建：Astro + Starlight（`astro.config.mjs`），GitHub Actions 自动部署到 GitHub Pages
- 内容来源：私有笔记仓库 `agent-architecture-notes` 的 `docs/`，由 `scripts/sync-from-notes.sh` 同步到本站 `src/content/docs/`（自动加 title front matter、生成左侧菜单与首页索引）

## 本地预览

```sh
npm ci
npm run dev      # 本地开发
npm run build    # 构建到 dist/
```

## 自动更新

1. 本机 launchd 任务每 5 分钟运行私有笔记仓库的 `scripts/autopush.sh`：同步研究笔记 → 提交推送私有仓库 → 调用本站 `scripts/publish.sh` 重新同步、提交并推送本站。
2. 本站收到 push 后 GitHub Actions 自动构建并发布 Pages。

手动发布：`bash scripts/publish.sh`。
