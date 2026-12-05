# agent-skills

skill 索引仓。**这里不存 skill 本体**，只存「谁做的、干什么用、装在哪」——正文跟着上游仓库走，本地副本不进 Git。

## 目录

```
universal/              通用：任何一个宿主都能跑
  tabbit.md
  reverse-engineer-anything.md
  verify-output.md
by-agent/               宿主专有：只能在该宿主里用，登记备查
  doubao/official-skills.md
  dsh/plugins.md
scripts/                配套工具（小，几十 KB）
schema/                 manifest 字段契约
outbox/                 运行产物，本地，不入库
skills/                 skill 正文，本地，不入库（已 gitignore）
```

## 总表

| 通用 skill | 类型 | 作用 | 体积 |
| --- | --- | --- | --- |
| [tabbit](universal/tabbit.md) | cli | 驱动 Chromium，14 个站的抓取 playbook | 1.1 MB |
| [reverse-engineer-anything](universal/reverse-engineer-anything.md) | mcp | 二进制 / Electron / 固件 / Android 逆向 | 250 KB |
| [verify-output](universal/verify-output.md) | hosted | 独立审核层，出 `verdict.json` | 10 KB |

| 宿主专有 | 说明 |
| --- | --- |
| [豆包](by-agent/doubao/official-skills.md) | 飞书全家桶、Office、creative、浏览器与桌面自动化，云端同步，不可移植 |
| [dsh](by-agent/dsh/plugins.md) | 插件 + 运行时结构，skill 加载器目前是关的 |

## 上下两条线

通用 skill 正文放本地 `skills/<name>/`，由 `scripts/install.ps1` 挂到各宿主；仓库里只有一条索引。这样仓库常年几 KB，v1.3 MB 的 tabbit 也不会把 clone 拖慢。

```powershell
# 拉一个 skill 到本地（以 tabbit 为例）
git clone https://github.com/TabbitAi/tabbit-webmcp $env:TEMP\tabbit-upstream
Copy-Item "$env:TEMP\tabbit-upstream" "$PWD\skills\tabbit" -Recurse
pwsh -File scripts\install.ps1 -HostName doubao -Skill tabbit
```

## 工具脚本

```powershell
pwsh -File scripts\doctor.ps1                  # 体检本地 skills 的 manifest 与入口
pwsh -File scripts\new-task.ps1 -Skill tabbit  # 开任务目录
pwsh -File scripts\verify.ps1 -Task <目录>      # 审核，返回码 0 = 过
pwsh -File scripts\push-via-api.ps1 -Message "..."   # github.com 连不上时的推送兜底
```

`doctor.ps1` 扫的是本地 `skills/`，新 clone 下来是空的，属于正常。

## 推送

`github.com:443` 在国内经常连不上，`api.github.com` 通常可用：

```powershell
git push                                                   # 能连上时
pwsh -File scripts\push-via-api.ps1 -Message "..."          # 兜底，走 REST 逐个传 blob
```

兜底通道推出来的 commit 哈希与本地不同。恢复网络后先 `git fetch origin`，再 `git reset --soft origin/main` 对齐，别直接 push。

## 历史体积

删掉的 `skills/` 约 1.3 MB，仍留在旧提交里。要彻底瘦身得重写历史（`git filter-repo`），一般没必要——clone 只拉最新树。