# verify-output

- 来源：本仓库自建
- 作用：独立审核层，读 outbox 产物按规则判定，写 `verdict.json` 与返工指令
- 依赖：`pwsh` 7.x；配套 `scripts/verify.ps1`、`scripts/new-task.ps1`
- 铁律：执行者不自评；fail 必须带可执行的 rework