# tabbit

- **来源**：https://github.com/TabbitAi/tabbit-webmcp
- **二手来源**：`playbooks/` 的部分抓取流程改编自 https://github.com/citrolabs/ego-lite（见 `NOTICE.md`）
- **作用**：用 Tabbit 本地 CLI 驱动 Chromium，按站内 playbook 完成抓取、登录态复用和页面交互，覆盖淘宝/京东/闲鱼/小红书/微博/X/YouTube/B站/亚马逊/GitHub/Google/飞书多维表等 14 个站
- **类型**：cli
- **依赖**：`tabbit-cli`（Windows 在 `%LOCALAPPDATA%\Tabbit\LocalAgent\bin\`），多实例时设 `TABBIT_PLAYWRIGHT_INSTANCE`
- **平台**：Windows / macOS / Linux 全量
- **体积**：约 1.1 MB，大头是 14 个站的 playbook 和 references
- **本地路径**：`~/.agents/skills/tabbit`
- **注意**：站点登录态来自浏览器 profile，不进仓库