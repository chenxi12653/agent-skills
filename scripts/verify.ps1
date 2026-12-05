# 机器审核：按规则表检查一个任务目录里的产物，写 verdict.json
# 用法: pwsh -File scripts\verify.ps1 -Task outbox\tabbit\2026-12-05\abc123 -Rules skills\verify-output\rules\default.json
#       pwsh -File scripts\verify.ps1 -SelfTest
param(
  [string]$Task,
  [string]$Rules = '',
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$tsPattern = '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2})?(\.\d+)?(Z|[+-]\d{2}:\d{2})$'

function Get-Records([string]$path) {
  $json = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
  if ($json -is [Array]) { return @($json) }
  foreach ($p in $json.PSObject.Properties) {
    if ($p.Value -is [Array]) { return @($p.Value) }
  }
  return @($json)
}

function Invoke-Check {
  param([string]$TaskDir, [string]$RulesPath)

  if (-not (Test-Path -LiteralPath $TaskDir)) { throw "任务目录不存在: $TaskDir" }
  $r = Get-Content -LiteralPath $RulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

  $dataFile = Join-Path $TaskDir 'data.json'
  if (-not (Test-Path -LiteralPath $dataFile)) {
    $cand = Get-ChildItem -LiteralPath $TaskDir -Filter '*.json' | Where-Object { $_.Name -ne 'verdict.json' } | Select-Object -First 1
    if (-not $cand) { throw "没有可审的 json 产物: $TaskDir" }
    $dataFile = $cand.FullName
  }

  $records = Get-Records $dataFile
  $failures = New-Object System.Collections.Generic.List[object]
  $add = { param($i, $rule, $detail) $failures.Add([pscustomobject]@{ record = $i; rule = $rule; detail = $detail }) }

  if ($records.Count -lt [int]$r.minItems) { & $add 0 'minItems' "只有 $($records.Count) 条，低于 $($r.minItems)" }
  if ($r.maxItems -and $records.Count -gt [int]$r.maxItems) { & $add 0 'maxItems' "共 $($records.Count) 条，超出 $($r.maxItems)" }

  for ($i = 0; $i -lt $records.Count; $i++) {
    $rec = $records[$i]
    foreach ($f in @($r.requiredFields)) {
      $v = $rec.$f
      if ($v -is [datetime]) { $v = $v.ToString('yyyy-MM-ddTHH:mm:sszzz') }   # ConvertFrom-Json 会把 ISO 串转成 DateTime
      if ($null -eq $v -or ($v -is [string] -and $v.Trim() -eq '')) { & $add $i 'required' "缺字段 $f"; continue }
      if ($f -in @($r.urlFields) -and $v -notmatch '^https?://') { & $add $i 'url_required' "不是合法 url: $v" }
      if ($f -in @($r.timestampFields) -and $v -notmatch $tsPattern) { & $add $i 'fetchedAt_invalid' "不是 ISO8601: $v" }
    }
  }

  if ($r.uniqueBy) {
    $seen = @{}
    for ($i = 0; $i -lt $records.Count; $i++) {
      $k = [string]$records[$i].($r.uniqueBy)
      if (-not $k) { continue }
      if ($seen.ContainsKey($k)) { & $add $i 'duplicate' "与第 $($seen[$k]) 条重复: $k" } else { $seen[$k] = $i }
    }
  }

  $passed = $failures.Count -eq 0
  $rework = $null
  if (-not $passed) {
    $first = $failures[0]
    $hint = $r.reworkHints.($first.rule)
    $rework = "第 $($first.record) 条 $($first.rule)：$($first.detail)。" + $(if ($hint) { $hint } else { '' })
  }

  $taskId = Split-Path -Leaf $TaskDir
  $skill = Split-Path -Leaf (Split-Path -Parent $TaskDir)
  $meta = Join-Path $TaskDir 'data.json'
  if (Test-Path -LiteralPath $meta) {
    try {
      $h = Get-Content -LiteralPath $meta -Raw -Encoding UTF8 | ConvertFrom-Json
      if (($h.PSObject.Properties.Name -contains 'skill') -and $h.skill) { $skill = $h.skill }
    } catch { }
  }
  $verdict = [pscustomobject]@{
    taskId     = $taskId
    skill      = $skill
    passed     = $passed
    machine    = [pscustomobject]@{ checked = $records.Count; failed = $failures.Count }
    failures   = $failures.ToArray()
    rework     = $rework
    reviewedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
  }
  [IO.File]::WriteAllText((Join-Path $TaskDir 'verdict.json'), ($verdict | ConvertTo-Json -Depth 6), $utf8)
  return $verdict
}

if ($SelfTest) {
  $tmp = Join-Path $env:TEMP ("verify-selftest-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
  $dir = Join-Path $tmp 'tabbit\2026-12-05\abc123'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $bad = @{
    items = @(
      @{ url = 'https://a.com/1'; fetchedAt = '2026-12-05T22:00:00+08:00' },
      @{ url = 'https://a.com/1'; fetchedAt = '2026-12-05T22:00:00+08:00' },
      @{ url = ''; fetchedAt = '2026-12-05' }
    )
  }
  [IO.File]::WriteAllText((Join-Path $dir 'data.json'), ($bad | ConvertTo-Json -Depth 6), $utf8)
  $v = Invoke-Check -TaskDir $dir -RulesPath (Join-Path $root 'skills\verify-output\rules\default.json')
  $ok = (-not $v.passed) -and ($v.failures.Count -ge 3) -and (Test-Path (Join-Path $dir 'verdict.json'))
  Remove-Item $tmp -Recurse -Force
  if ($ok) { Write-Host "SelfTest OK（识别出 $($v.failures.Count) 项问题）" -ForegroundColor Green; exit 0 }
  Write-Host 'SelfTest FAIL' -ForegroundColor Red; exit 1
}

if (-not $Task) { throw '需要 -Task <任务目录> 或 -SelfTest' }
if (-not $Rules) { $Rules = Join-Path $root 'skills\verify-output\rules\default.json' }
$verdict = Invoke-Check -TaskDir $Task -RulesPath $Rules
$verdict.failures | Format-Table -AutoSize
if ($verdict.passed) { Write-Host "PASS  $($verdict.machine.checked) 条" -ForegroundColor Green; exit 0 }
Write-Host "FAIL  $($verdict.machine.failed) 项未通过 / $($verdict.machine.checked) 条记录" -ForegroundColor Red
Write-Host "返工: $($verdict.rework)"
exit 1