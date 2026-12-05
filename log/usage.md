# 脚本用法

全部用 PowerShell 7 跑，站在仓库根目录。

| 脚本 | 什么时候用 | 退出码 |
| --- | --- | --- |
| `index.ps1` | 改了 `registry.json` 或条目之后 | 0 通过 / 1 预算或字段超限 |
| `install.ps1` | 把 skill 挂到某个宿主 | 0 完成 |
| `doctor.ps1` | 换机器、升级后自查 | 0 通过 / 1 有入口不通 |
| `new-task.ps1` | 每个任务开工前 | 0，输出任务目录 |
| `verify.ps1` | 产物写完之后 | 0 通过 / 1 打回 |
| `push-via-api.ps1` | `git push` 连不上时 | 0 推送成功 / 1 失败 |

---

## index.ps1

生成 `INDEX.md`（L0.5）和 `.localrefs/*.md`（L3 索引），顺带校验预算。

```powershell
pwsh -File scripts\index.ps1            # 生成 + 校验
pwsh -File scripts\index.ps1 -CheckOnly # 只校验，不写文件
```

校验项：`domain` 在枚举内、`doc` 存在、`when` ≤12 汉字、`desc` ≤40 字符、条目 ≤180 token、INDEX ≤400 token、`state=redundant` 必须有 `overlap`。

输出末尾是预算报告，超限会逐条列 FAIL 并退出 1。**`INDEX.md` 是生成物，手改会被下次覆盖。**

---

## install.ps1

```powershell
pwsh -File scripts\install.ps1 -HostName dsh -Domain acquire -DryRun   # 先看
pwsh -File scripts\install.ps1 -HostName dsh -Domain acquire,review    # 真挂
pwsh -File scripts\install.ps1 -HostName doubao -Skill tabbit -Copy    # 复制而非链接
```

- `-HostName`：`doubao` / `dsh` / `claude-code` / `codex` / `cursor`
- `-Domain`：按域挂载，`L0` 常驻注入只算这个域
- `-DryRun`：打印会挂几个、L0 约多少 token，不动文件
- 默认建 Junction 指向仓库本地 `skills/`；目标已存在会跳过，不覆盖

---

## doctor.ps1

```powershell
pwsh -File scripts\doctor.ps1          # 结构检查
pwsh -File scripts\doctor.ps1 -Probe   # 额外跑每个 skill 的探测命令
```

扫本地 `skills/*/manifest.json`：字段齐不齐、`name` 与目录名是否一致、当前系统的入口路径存不存在、环境变量有没有设。新 clone 下来 `skills/` 是空的，返回「全部通过」但没有条目，属正常。

---

## new-task.ps1

```powershell
pwsh -File scripts\new-task.ps1 -Skill tabbit          # 输出任务目录路径
pwsh -File scripts\new-task.ps1 -Skill tabbit -Id 自定义id
```

建 `outbox/<skill>/<yyyy-MM-dd>/<id>/`，写一个空的 `data.json`（含 `items: []`）和 `report.md`。执行者往 `items` 里追加记录。

---

## verify.ps1

```powershell
pwsh -File scripts\verify.ps1 -Task outbox\tabbit\2026-12-06\abc123
pwsh -File scripts\verify.ps1 -Task <目录> -Rules skills\verify-output\rules\default.json
pwsh -File scripts\verify.ps1 -SelfTest
```

检查：必填字段、url 是否 `http(s)://`、时间戳是否 ISO8601、按 `uniqueBy` 去重、条数区间。结果写进任务目录的 `verdict.json`，含 `failures` 和 `rework`（返工指令）。

---

## push-via-api.ps1

```powershell
pwsh -File scripts\push-via-api.ps1 -Message "feat: ..."
pwsh -File scripts\push-via-api.ps1 -Repo owner/name -ThrottleMs 200
```

读 `git ls-files`，逐个 `POST /git/blobs`，建 tree、commit、移动 `main`。带 4 次退避重试（TLS 超时、次级限流）。

注意：推出来的 commit 哈希与本地不同，恢复网络后先 `git fetch origin`，再 `git reset --soft origin/main` 对齐，别直接 push。

---

## 踩过的坑（改了脚本才有现在）

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `gh api --input` 报 Problems parsing JSON | `File.WriteAllText(..., Encoding.UTF8)` 写了 BOM | 用 `UTF8Encoding($false)` |
| `Argument types do not match` | 哈希表字面量里 `@($genericList)` | 改 `.ToArray()` |
| 时间戳被判非法，显示成 `12/05/2026 23:00:00` | `ConvertFrom-Json` 把 ISO 串转成 `DateTime` | 按类型还原成 ISO 字符串再校验 |
| 连续上传 blob 失败 | api.github.com 次级限流 | 退避重试 + 每次 60ms 间隔 |
| 空仓库 `POST /git/blobs` 返回 409 | GitHub 不允许对空仓用 git data API | 先 PUT 一个 README 建初始提交 |