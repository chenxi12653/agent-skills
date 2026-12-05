# agent-skills

跨宿主可移植的 skill 仓。一个 skill = 一份纯文本 SOP + 一份机器可读的 `manifest.json`。
宿主（豆包 / Claude Code / Codex / Cursor）只负责把目录挂进去，skill 自己不写平台专属的工具名。

## 为什么 manifest 用 JSON 而不是 YAML

`scripts/doctor.ps1` 要零依赖运行。PowerShell 没有内置 YAML 解析器，装模块会把自检本身变成一个新的失败点。JSON 用 `ConvertFrom-Json` 就能校验，代价只是多几个引号。

## 目录约定

```
skills/
  <name>/
    SKILL.md          # 判断与流程，纯文本，模型无关
    manifest.json     # 依赖、入口、凭证、平台可用性、审核规则
    references/       # 需要时才读的长文档
    playbooks/        # 可选的站内操作手册（tabbit 用）
schema/manifest.schema.json
scripts/
  doctor.ps1          # 校验 manifest + 入口路径 + 环境变量，-Probe 跑一次真探测
  install.ps1         # 把 skills 挂到某个宿主的 skill 根目录
  new-task.ps1        # 开任务目录，产物统一落这里
  verify.ps1          # 机器审核，按规则表出 verdict.json
  push-via-api.ps1    # git 连不上时的推送兜底
outbox/               # 运行产物，按 <skill>/<日期>/<任务id>/ 落盘，不入库
```

## 六条命令

```powershell
pwsh -File scripts\doctor.ps1                        # 体检
pwsh -File scripts\doctor.ps1 -Probe                 # 体检并调用每个 skill 的探测命令
pwsh -File scripts\install.ps1 -HostName dsh -Skill all        # 挂到 dsh（另有 doubao / claude-code / codex / cursor）
$t = pwsh -File scripts\new-task.ps1 -Skill tabbit   # 开任务目录，输出路径
pwsh -File scripts\verify.ps1 -Task $t               # 审这个任务，写 verdict.json
pwsh -File scripts\verify.ps1 -SelfTest              # 审核器自检
```

## dsh 侧接入

skill 挂在 `~/.dsh/skills`，用 Junction 指向本仓库，改仓库即刻生效。

但 dsh 现在**不会读它**。`~/.dsh/profiles/desktop/cordis.yml` 里：

```yaml
- id: skill-filesystem
  name: '@deepseek-ai/dsh-skill-filesystem'
  disabled: true
```

`@deepseek-ai/dsh-skill` 是开着的，真正扫描文件系统的 `dsh-skill-filesystem` 是关的——这就是为什么整个 `.dsh` 目录里一个 `SKILL.md` 都没有。

这个包的源码不在 `node_modules` 里，配置字段（扫描哪些目录、要不要 frontmatter 校验）无从确认，所以没直接改 `cordis.yml`。两种做法：

- 在 dsh 客户端的插件面板里启用 `skill-filesystem`，配置指到 `~/.dsh/skills`，然后重启宿主；
- 或者确认它的 config schema 之后，在 `cordis.yml` 里把 `disabled: true` 去掉并补 config。

在它启用之前，`manifest.json` 里 dsh 这一行的 `status` 一律保持 `untested`。

### 补齐：插件没装

从 npm 拉了 `@deepseek-ai/dsh-skill-filesystem@0.0.1-rc.3` 的包来看，它的行为是这样：

| 项 | 值 |
| --- | --- |
| 扫描根（按优先级） | `<项目>/.dsh/skills` → `<项目>/.agents/skills` → `customSkillDirs` → `~/.dsh/skills` → `~/.agents/skills` |
| 支持格式 | `<name>/SKILL.md` 或 `<name>.md`，**不递归**找嵌套 SKILL.md |
| frontmatter | 必须有 `name`（kebab-case）和 `description` |
| 关键配置 | `includeDefaultRoots`、`customSkillDirs`、`dshHome`、`agentsHome`、`watch` |

也就是说 `~/.dsh/skills` 正是它默认会扫的目录，本仓库的三个 skill 挂上去就能被发现，不用配 `customSkillDirs`。

但 `@deepseek-ai/dsh-skill-filesystem` 这个包**本机根本没装**——`profiles/desktop/node_modules` 和 `dsh-runtimes` 里都找不到，`cordis.yml` 里只是引用了名字。所以现在把 `disabled` 改成 false 只会得到一个解析失败的插件，而不是能用的加载器。要真跑通，顺序是：

```powershell
cd $env:USERPROFILE\.dsh\profiles\desktop
pnpm add @deepseek-ai/dsh-skill-filesystem
# 再把 cordis.yml 里 skill-filesystem 的 disabled 去掉，重启 dsh
```

`install.ps1` 默认建目录联接（Junction），仓库改动立刻反映到宿主；加 `-Copy` 则复制一份独立副本。

## 加一个新 skill

1. 建 `skills/<name>/`，写 `SKILL.md`：只写什么时候用、按什么顺序判断、什么情况下停。
2. 写 `manifest.json`，字段照 `schema/manifest.schema.json`。`name` 必须等于目录名。
3. 跑 `doctor.ps1`，入口路径不通就不算完成。
4. 至少在一个宿主上标 `verified`，其余先留 `untested`。

## 审核怎么接

`manifest.json` 里的 `review.checks` 是给**另一个 agent** 看的验收清单，`review.verifier` 指向独立审核 skill 的名字。
原则：执行者不给自己打分。审核者只读产物 + 清单，输出 pass/fail 写回同一张表；fail 时带返工指令回到执行者。

已接上 `verify-output`：机器检查跑 `verify.ps1`（必填字段、url 合法性、ISO 时间戳、去重、条数区间），机器判不了的交给审核 agent 抽样判断。判定写到任务目录的 `verdict.json`，没有这个文件视为未完成。

流程是三条命令串起来：

```powershell
$t = pwsh -File scripts\new-task.ps1 -Skill tabbit
# ... 执行者往 $t\data.json 的 items 里写记录 ...
pwsh -File scripts\verify.ps1 -Task $t     # 返回码 0 = 过，1 = 打回
```

打回时 `rework` 字段写清了改哪一条、怎么改；执行者按它返工后重跑，直到返回 0。

## 推送

`github.com:443` 在国内经常连不上，而 `api.github.com` 通常可用。两条通道：

```powershell
git push                                      # 能连上时用
pwsh -File scripts\push-via-api.ps1 -Message "..."   # 连不上时的兜底
```

兜底通道走 REST API 逐个上传 blob，推出来的 commit 哈希与本地不同。恢复网络后先 `git fetch origin`，再 `git reset --soft origin/main` 对齐，别直接 push，否则会留下两条历史。

## 当前收录

| skill | 类型 | Windows | macOS | Linux | 状态 |
| --- | --- | --- | --- | --- | --- |
| tabbit | cli（Chromium + 站内 playbook） | full | full | full | 本机已验证 |
| reverse-engineer-anything | mcp（REA，需注册服务端） | full | full | full | 本机已验证 |
| verify-output | hosted（审核器） | full | partial | partial | 本机自检通过 |

REA 的 skill 安装不等于 MCP 服务端已注册。装完还要跑 `rea setup`，或者走 CLI 兜底路径。