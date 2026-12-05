# reverse-engineer-anything

- **来源**：https://github.com/morluto/rea
- **npm**：`rea-agents`
- **作用**：对原生、Electron/JS、固件、Android、浏览器目标做逆向分析；能从实例或抓包构建应用的 AgentEnv 包
- **类型**：mcp（274 个工具），另有 CLI 兜底 `npx -y rea-agents analyze-javascript-application <path> --json`
- **依赖**：Node、Ghidra（本机 `~/.dsh/plugins/rea-bundle` 已缓存 12.2）、JDK；Android 目标另需 JADX；IDA 可选
- **平台**：Windows / macOS / Linux 全量
- **体积**：约 250 KB，主要是 references 下的分析手册
- **本地路径**：`~/.agents/skills/reverse-engineer-anything`
- **注意**：装 skill 不等于注册 MCP 服务端，还要 `rea setup`，否则只能走 CLI