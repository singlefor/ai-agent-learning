import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

export default defineConfig({
  site: 'https://singlefor.github.io',
  base: '/ai-agent-learning',
  integrations: [
    starlight({
      title: 'AI Agent 学习笔记',
      description: 'AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研笔记',
      locales: {
        root: { label: '中文', lang: 'zh-CN' },
      },
      defaultLocale: 'root',
      customCss: ['./src/styles/custom.css'],
      sidebar: [
        { label: '首页', link: '/' },
        { label: '学习笔记', items: [{ autogenerate: { directory: 'notes' } }] },
        { label: 'AI Agent 优化调研', items: [{ autogenerate: { directory: 'ai-agent-research' } }] },
        { label: '每日独立产品雷达', items: [{ autogenerate: { directory: 'ai-radar' } }] },
      ],
      pagination: true,
      tableOfContents: { minHeadingLevel: 2, maxHeadingLevel: 3 },
    }),
  ],
});
