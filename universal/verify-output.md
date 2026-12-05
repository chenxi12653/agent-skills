# verify-output

- **来源**：本仓库自建
- **作用**：独立审核层。读 `outbox` 里某个任务的产物，按规则表判定 pass/fail，写 `verdict.json` 和返工指令。执行者不自评，产出必须过这一层才算完成
- **类型**：hosted（纯 SOP + PowerShell 校验脚本）
- **依赖**：`pwsh` 7.x
- **平台**：Windows 全量；macOS / Linux 需自备 pwsh，脚本路径要改分隔符
- **体积**：约 10 KB
- **本地路径**：`~/.agents/skills/verify-output`
- **配套**：`scripts/verify.ps1`（机器检查）、`scripts/new-task.ps1`（开任务目录）