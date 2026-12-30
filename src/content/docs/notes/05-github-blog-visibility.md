---
title: "05 · GitHub 博客 / 私有仓库可见性调研"
---


> 日期：2026-12-26。起因：讨论「新增私有 GitHub 仓库」与「之前的博客能不能只自己看」。

## 1. 本账号现有的博客类仓库

用 GitHub API 查 `singlefor` 名下仓库（2026-12-26）：

| 仓库 | 可见性 | 状态 | 备注 |
|---|---|---|---|
| `singlefor/Blog` | 公开 | fork，2020-04-30 创建，`has_pages=false` | 描述「记录成长的过程」；内容只剩 README 等少量文件，已停更 |
| `singlefor/blogs` | 公开 | fork，2020-04-15 创建，`has_pages=false` | 描述「前端技术博客，不定时更新」；仅 README |
| `singlefor/team-role-lab` | 公开 | 有 GitHub Pages（`singlefor.github.io/team-role-lab/`） | 静态站点 demo，不是博客 |

没有发现 `singlefor.github.io` 仓库；旧博客仓库也没有 Pages 站点。结论：**之前没有在用的私人 GitHub 博客**；旧仓库是公开 fork，且没有部署 Pages。

## 2. GitHub 仓库可见性 ≠ GitHub Pages 可见性

- 私有仓库（Free 套餐可用）：仓库内容只对 owner 和 collaborators 可见；未登录/非成员访问 `github.com/...` 会 404。
- **GitHub Pages 默认公开**：官方文档明确说明，除非使用 Enterprise Managed Users，否则 GitHub Pages 站点在互联网上公开可用，**即使托管仓库本身是 private/internal**。
- **私有 Pages 需要 GitHub Enterprise Cloud**（组织级别访问控制），个人 Free 套餐不支持「只自己看的 Pages」。
- 从 private repo 发布 Pages 的资格：GitHub Free 仅限 public repo；GitHub Pro/Team/Enterprise 才允许 private repo 作为 Pages 源（但站点仍然公开，除非 Enterprise Cloud 私有 Pages）。
- 本账号当前 plan 为 `free`。

参考：
- https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages
- https://docs.github.com/en/enterprise-cloud@latest/pages/getting-started-with-github-pages/about-privately-published-github-pages-sites
- https://docs.github.com/en/enterprise-cloud@latest/pages/getting-started-with-github-pages/creating-a-github-pages-site

## 3. 可选方案

| 目标 | 方案 | 代价/说明 |
|---|---|---|
| 只自己看（笔记/草稿） | **私有仓库 + 本地 Markdown 阅读**（本仓库当前做法） | 免费；GitHub 网页登录后可看；无公开发布链接 |
| 给指定的人看 | 私有仓库 + collaborators（读权限） | 免费；按人授权；可随时移除 |
| 公开博客 | 公开仓库 + GitHub Pages（或私有仓库 + Pro/Team 开 Pages，但站点公开） | 免费可做；内容全网可见，发布前需脱敏 |
| 只自己访问的网页 | 自建/托管站点 + 访问控制（Cloudflare Access、Vercel 密码保护、自托管 Basic Auth/OIDC） | 需要额外服务；免费额度/配置成本 |
| 私有 Pages | GitHub Enterprise Cloud 组织私有 Pages | 付费/组织要求；个人 free 不可用 |

## 4. 建议

1. **调研/草稿/含内部细节的架构分析**：留在私有仓库（如本仓库），Markdown 即可；需要时开 GitHub 网页或本地预览。
2. **想对外发博客**：另建公开博客仓库 + GitHub Pages；从私有仓库挑选、脱敏（去掉内部路径、版本环境细节、私有项目名）后再发布。
3. 不要把「仓库设为 private」误当成「Pages 也私有」；在 Free 套餐下网页一旦发布就是公开的。
4. 若确实需要「只自己看的网页」，用带访问控制的托管（Cloudflare Access 最省事）或本地静态预览，不依赖 GitHub Pages。
