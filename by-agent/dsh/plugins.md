# dsh 宿主专有

dsh（DeepSeek Harness）的能力以**插件 + 运行时**组织，不是 skill 目录。以下都是宿主侧组件，不能搬走。

- **配置根**：`~/.dsh`
- **profile**：`profiles/desktop`（桌面）、`profiles/web`
- **插件清单**：`profiles/desktop/cordis.yml`

| 组件 | 作用 | 备注 |
| --- | --- | --- |
| `dsh-market` | 插件市场，装/更新插件 | 走 pnpm workspace，国内要配镜像源 |
| `dsh-purge` | 清理会话与缓存 | 删的是 `sessions/`、`session-trash/` |
| `dsh-pocket` | 便携/口袋模式 | — |
| `plugins/rea-bundle` | REA 的引擎缓存 | 里面是 Ghidra 12.2 的 zip |
| `workbuddy-vault` / `whale-*` | 私有数据目录 | 不进任何仓库 |

**skill 支持现状**：`cordis.yml` 里 `@deepseek-ai/dsh-skill` 开着，`@deepseek-ai/dsh-skill-filesystem` 是 `disabled: true`，而且这个包本机没装。所以 dsh 目前扫不到任何 `SKILL.md`。

`@deepseek-ai/dsh-skill-filesystem` 默认扫这些根（按优先级）：项目内 `.dsh/skills` → 项目内 `.agents/skills` → `customSkillDirs` → `~/.dsh/skills` → `~/.agents/skills`。要求 `<name>/SKILL.md`、不递归、frontmatter 里 `name` 必须是 kebab-case 且带 `description`。

要接通通用 skill：`cd ~/.dsh/profiles/desktop && pnpm add @deepseek-ai/dsh-skill-filesystem`，再去掉 `cordis.yml` 里的 `disabled`。