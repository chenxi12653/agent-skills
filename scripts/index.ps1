# 由 registry.json 生成 INDEX.md(L0.5) 与 .localrefs/*.md(L3 索引)，并做预算校验
# 用法: pwsh -File scripts\index.ps1 [-CheckOnly]
param([switch]$CheckOnly)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$regPath = Join-Path $root 'registry.json'

$domains = @('acquire', 'transform', 'deliver', 'review', 'orchestrate', 'analyze', 'host')
$domainName = @{
  acquire = '获取'; transform = '加工'; deliver = '交付'
  review = '审核'; orchestrate = '编排'; analyze = '分析'; host = '宿主'
}
$stateName = @{ installed = '已装'; indexed = '已登记'; planned = '计划'; redundant = '可删' }

# token 估算：中文约 1.6 字/token
function Get-Tokens([string]$s) { if (-not $s) { return 0 }; return [int][math]::Ceiling($s.Length / 1.6) }
function Get-CjkCount([string]$s) { if (-not $s) { return 0 }; return ([regex]::Matches($s, '[\u4e00-\u9fff]')).Count }

$reg = Get-Content $regPath -Raw -Encoding UTF8 | ConvertFrom-Json
$errors = New-Object System.Collections.Generic.List[string]
$warns = New-Object System.Collections.Generic.List[string]

$rows = @()
foreach ($p in $reg.PSObject.Properties) {
  $k = $p.Name; $v = $p.Value

  if ($domains -notcontains $v.domain) { $errors.Add("$k : domain 非法 ($($v.domain))") }
  if (-not (Test-Path (Join-Path $root $v.doc))) { $errors.Add("$k : doc 不存在 ($($v.doc))") }
  if (-not $v.when) { $errors.Add("$k : 缺 when") }
  elseif ((Get-CjkCount $v.when) -gt 12) { $errors.Add("$k : when 超 12 个汉字 ($((Get-CjkCount $v.when)))") }
  if (-not $v.desc) { $errors.Add("$k : 缺 desc") }
  elseif ($v.desc.Length -gt 40) { $errors.Add("$k : desc 超过 40 字符 ($($v.desc.Length))") }
  if ($v.state -eq 'redundant' -and -not $v.overlap) { $errors.Add("$k : state=redundant 必须写 overlap") }

  $rows += [pscustomobject]@{ key = $k; o = $v }
}

# ---------- INDEX.md ----------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# 索引')
[void]$sb.AppendLine('> 生成物，勿手改。改 `registry.json` 后跑 `scripts/index.ps1`。')
[void]$sb.AppendLine()
[void]$sb.AppendLine('| 域 | 名字 | 何时用 | 一句话 | 状态 |')
[void]$sb.AppendLine('| --- | --- | --- | --- | --- |')
$l0Total = 0
foreach ($d in $domains) {
  $group = $rows | Sort-Object { $_.key } | Where-Object { $_.o.domain -eq $d }
  foreach ($r in $group) {
    [void]$sb.AppendLine("| $($domainName[$d]) | [$($r.key)]($($r.o.doc)) | $($r.o.when) | $($r.o.desc) | $($stateName[$r.o.state]) |")
    $l0Total += Get-Tokens "$($r.o.when)"
  }
}
$idxText = $sb.ToString()
$idxTokens = Get-Tokens $idxText

# ---------- .localrefs ----------
$refDir = Join-Path $root '.localrefs'
if (-not $CheckOnly) { New-Item -ItemType Directory -Force -Path $refDir | Out-Null }

function Get-Line([string]$file) {
  $head = Get-Content -LiteralPath $file -Encoding UTF8 -TotalCount 30 -ErrorAction SilentlyContinue |
    Where-Object { $_ -match '^#{1,2}\s+' } | Select-Object -First 1
  if (-not $head) { return '' }
  $t = ($head -replace '^#{1,2}\s+', '').Trim()
  if ($t.Length -gt 30) { $t = $t.Substring(0, 30) + '…' }
  return $t
}

$refStats = @()
foreach ($r in $rows) {
  if (-not $r.o.local) { continue }
  $skillDir = Join-Path $root $r.o.local
  if (-not (Test-Path $skillDir)) { $warns.Add("$($r.key) : 本地没有 $($r.o.local)，跳过 .localrefs") ; continue }

  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add("# $($r.key) / L3 索引")
  $lines.Add('> 生成物，勿手改。进 L3 前先读本文件，点名再进具体文件。')

  $refs = Get-ChildItem (Join-Path $skillDir 'references') -Filter *.md -File -ErrorAction SilentlyContinue
  if ($refs) {
    $lines.Add('')
    $lines.Add('## references')
    foreach ($f in $refs) {
      $desc = Get-Line $f.FullName
      $lines.Add("- ``references/$($f.Name)`` — $desc")
    }
  }

  $pbRoot = Join-Path $skillDir 'playbooks'
  if (Test-Path $pbRoot) {
    $stations = Get-ChildItem $pbRoot -Directory -ErrorAction SilentlyContinue
    if ($stations) {
      $lines.Add('')
      $lines.Add("## playbooks（每站一份，按需点单）")
      foreach ($s in $stations) {
        # 站点说明优先取该站 manifest.json 的 description
        $desc = ''
        $mf = Join-Path $s.FullName 'manifest.json'
        if (Test-Path $mf) {
          try { $desc = (Get-Content $mf -Raw -Encoding UTF8 | ConvertFrom-Json).description } catch { }
        }
        $main = Join-Path $s.FullName 'webmcp.md'
        if (Test-Path $main) {
          if (-not $desc) { $desc = Get-Line $main }
          $rel = "playbooks/$($s.Name)/webmcp.md"
        } else {
          if (-not $desc) { $desc = "$($s.Name) 站，见 notes" }
          $rel = "playbooks/$($s.Name)/notes/"
        }
        if ($desc.Length -gt 30) { $desc = $desc.Substring(0, 30) + '…' }
        $lines.Add("- ``$rel`` — $desc")
      }
    }
  }

  $text = $lines -join "`r`n"
  if (-not $CheckOnly) { [IO.File]::WriteAllText((Join-Path $refDir "$($r.key).md"), $text, $utf8) }
  $refStats += [pscustomobject]@{ key = $r.key; lines = $lines.Count; tokens = Get-Tokens $text }
}

if (-not $CheckOnly) { [IO.File]::WriteAllText((Join-Path $root 'INDEX.md'), $idxText, $utf8) }

# ---------- 预算 ----------
""
"预算报告"
"-------"
"L0 常驻（when 合计）      {0} token / 每条上限 30" -f $l0Total
"L0.5 INDEX.md            {0} token / 上限 400" -f $idxTokens
foreach ($r in $rows) {
  $docPath = Join-Path $root $r.o.doc
  if (Test-Path $docPath) {
    $t = Get-Tokens (Get-Content $docPath -Raw -Encoding UTF8)
    $flag = 'OK'
    if ($t -gt 180) { $errors.Add("$($r.key) : L1 条目 $t token，超 180") ; $flag = 'FAIL' }
    "{0,-26} L1 {1,4} token / 180  {2}" -f $r.key, $t, $flag | Out-Host
  }
}
foreach ($s in $refStats) { "{0,-26} L3 索引 {1,3} 行  {2} token" -f $s.key, $s.lines, $s.tokens | Out-Host }
if ($idxTokens -gt 400) { $errors.Add("INDEX.md $idxTokens token，超 400") }

foreach ($w in $warns) { "WARN $w" }
if ($errors.Count -gt 0) {
  ""
  foreach ($e in $errors) { "FAIL $e" }
  exit 1
}
""
"全部通过：{0} 条，INDEX.md {1} 行" -f $rows.Count, ($idxText -split "`n").Count