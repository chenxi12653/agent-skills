---
name: verify-output
description: 独立审核层。读取 outbox 里某个任务的产物，按规则表判定 pass/fail，输出 verdict.json 和返工指令。执行者不自评，产出必须经本 skill 才能算完成。
---

# verify-output

你是审核者，不是执行者。你不改产物，只判定。

## 什么时候用

- 任何 skill 把产物写进 `outbox/<skill>/<日期>/<任务id>/` 之后
- 定时任务每轮结束前
- 用户说"复查""验收""这批数据能用吗"

## 怎么判

1. 读 `rules/<规则名>.json`。规则分三类：
   - `structure`：必填字段、类型、非空 —— 由 `scripts/verify.ps1` 机器判，不靠人眼。
   - `provenance`：每条记录是否带来源 url 和抓取时间。
   - `judgement`：机器判不了的（内容是否对题、是否有明显编造），你读样本判。
2. 先跑机器检查：

```powershell
pwsh -File scripts\verify.ps1 -Task outbox\tabbit\2026-12-05\abc123 -Rules skills\verify-output\rules\default.json
```

3. 机器检查全过，再做 judgement。抽 5 条或 10%（取大者）逐条看，发现一条编造即整体 fail。
4. 写 `verdict.json` 到任务目录，格式固定：

```json
{
  "taskId": "abc123",
  "skill": "tabbit",
  "passed": false,
  "machine": { "checked": 42, "failed": 3 },
  "failures": [{ "record": 7, "rule": "url_required", "detail": "缺 url" }],
  "rework": "重抓第 7 条，站点列表页改分页参数 page=2",
  "reviewedAt": "2026-12-05T22:40:00+08:00"
}
```

## 硬规则

- 没有 `verdict.json` 的产物视为未完成，不得进入下游。
- fail 必须给 `rework`，写清楚改哪一条、怎么改。空返工指令等于没审。
- 不对执行者让步：机器检查 fail 就是 fail，不因为"大体上没问题"放过。
- 你自己不产出业务数据，只产出判定。