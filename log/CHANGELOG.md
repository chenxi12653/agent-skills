# 变更日志

倒序。每条按 `log/README.md` 的五项写。

---

## v1.1 · 2026-12-06 · 加日志目录

- **改了什么**：新增 `log/README.md`、`log/CHANGELOG.md`、`log/usage.md`；README 加一行「改完补一条」的约束
- **为什么**：前五轮改动只留在提交信息和对话里，回头查「这条命令当初为什么这么设计」要翻十几屏聊天
- **怎么用**：改完跑 `pwsh -File scripts\index.ps1`，然后在 `log/CHANGELOG.md` 顶部补一条五项
- **影响**：+3 个文件，约 6 KB；不影响 INDEX 与 L0 预算（日志不进加载路径）

---

## v1.0 · 2026-12-06 · 五层渐进披露 + 精细分类

- **改了什么**：
  - 目录改成 6 个能力域（`acquire/` `transform/` `deliver/` `review/` `orchestrate/` `analyze/`）+ `hosts/`
  - 新增 `registry.json` 作为唯一机器源，含 `when`（≤12 汉字）与 `desc`（≤40 字符）
  - 新增 `scripts/index.ps1`：生成 `INDEX.md`（L0.5）与 `.localrefs/*.md`（L3 索引），并做预算校验
  - `install.ps1` 增加 `-Domain`、`-DryRun`，可按域挂载
  - README 砍到 26 行，只留五层表 + 三条命令
- **为什么**：装 20 个 skill 就是 20 条描述常驻上下文；读一遍 README 加条目要 1200 token；`references/` 没有索引，容易被整目录翻
- **怎么用**：
  ```powershell
  pwsh -File scripts\index.ps1
  pwsh -File scripts\install.ps1 -HostName dsh -Domain acquire -DryRun
  ```
- **影响**：INDEX 374 token（原 549）；L0 常驻 28 token；单条目压到 106–179 token（原 230–621）；远端 17 个文件

---

## v0.3 · 2026-12-05 · 仓库改索引仓

- **改了什么**：`skills/` 正文加入 `.gitignore` 并 `git rm --cached`；目录改成 `universal/` 与 `by-agent/`；每个 skill 只留一个 8 行的 md
- **为什么**：tabbit 的 playbooks 有 1.1 MB，仓库被她撑成「又一个代码仓」，clone 变慢，且更新要跟上游同步
- **怎么用**：从上游 clone 到本地 `skills/<name>/`，跑 `scripts\install.ps1` 挂到宿主
- **影响**：仓库从 86 个文件降到 14 个、约 8 KB 文本；历史里仍留 1.3 MB

---

## v0.2 · 2026-12-05 · 审核层

- **改了什么**：新增 `skills/verify-output/`（SKILL.md + `rules/default.json`）、`scripts/verify.ps1`、`scripts/new-task.ps1`；tabbit 与 REA 的 manifest 加 `review.verifier`
- **为什么**：执行者自己给自己打分等于没有审核；产物散落各处，没有统一落点和验收标准
- **怎么用**：
  ```powershell
  $t = pwsh -File scripts\new-task.ps1 -Skill tabbit
  pwsh -File scripts\verify.ps1 -Task $t      # 0=过 1=打回
  ```
- **影响**：审核从人工看变成机器判 + 抽样判；修掉三个跨机必现的坑（见 `usage.md`）

---

## v0.1 · 2026-12-05 · 建仓

- **改了什么**：建 `agent-skills` 仓库，收录 `tabbit` 与 `reverse-engineer-anything` 两份 manifest（依赖/入口/凭证/平台可用性），加 `schema/manifest.schema.json`、`scripts/doctor.ps1`、`scripts/install.ps1`、`scripts/push-via-api.ps1`
- **为什么**：skill 散在 `.agents/skills` 与 `.dsh` 两处，换机器就重装一遍，没人知道哪个能用
- **怎么用**：`pwsh -File scripts\doctor.ps1 -Probe`
- **影响**：manifest 用 JSON 不用 YAML，因为 PowerShell 没有内置 YAML 解析器；`github.com:443` 不可达，改用 api.github.com 推