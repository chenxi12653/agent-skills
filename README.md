# agent-skills

skill 索引仓。不放正文，只放「谁做的、干什么用、什么时候用」；正文在本地 `skills/`，不入 Git。

## 怎么读（五层，单向，不回头）

| 层 | 读什么 | 预算 |
| --- | --- | --- |
| L0 | 宿主注入的 `when` 一句话 | 30 token/条 |
| L0.5 | `INDEX.md` 一页 | 400 |
| L1 | 域目录下的条目，8 行封顶 | 180 |
| L1.5 | `registry.json`、`manifest.json`：**脚本读，模型不读** | 0 |
| L2 | `skills/<name>/SKILL.md` | 1.2k |
| L3 | 先读 `.localrefs/<name>.md`，点名才进单文件 | 按文件 |

三道闸门：单任务 ≤1.5k token 且 ≤3 层；一次只展开 1 个 skill；L3 禁止遍历目录，只许点名。

## 三条命令

```powershell
pwsh -File scripts\index.ps1                                  # 生成 INDEX.md + .localrefs，校验预算
pwsh -File scripts\install.ps1 -HostName dsh -Domain acquire   # 按域挂载，先加 -DryRun 看会挂几条
pwsh -File scripts\push-via-api.ps1 -Message "..."             # github.com 连不上时推送
```

域：获取 / 加工 / 交付 / 审核 / 编排 / 分析，另有宿主清单在 `hosts/`。改条目先改 `registry.json`，再在 `log/CHANGELOG.md` 补一条；脚本参数看 `log/usage.md`。