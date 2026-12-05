# 把 skill 装到某宿主的 skill 根目录
# 用法: pwsh -File scripts\install.ps1 -HostName doubao [-Domain acquire,review] [-Skill 名字] [-Copy] [-DryRun]
#       -Domain 按域挂载，能把 L0 常驻注入压到该域那几条；不给则挂全量
param(
  [Parameter(Mandatory = $true)][ValidateSet('doubao', 'dsh', 'claude-code', 'codex', 'cursor')][string]$HostName,
  [string[]]$Domain,
  [string]$Skill = '',
  [switch]$Copy,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$targets = @{
  'doubao'      = "$env:USERPROFILE\.agents\skills"
  'dsh'         = "$env:USERPROFILE\.dsh\skills"
  'claude-code' = "$env:USERPROFILE\.claude\skills"
  'codex'       = "$env:USERPROFILE\.codex\skills"
  'cursor'      = "$env:USERPROFILE\.cursor\skills"
}

# 选哪些 skill
$reg = Get-Content (Join-Path $root 'registry.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$names = @()
if ($Skill) {
  $names = @($Skill)
} elseif ($Domain) {
  foreach ($p in $reg.PSObject.Properties) {
    $v = $p.Value
    if ($Domain -notcontains $v.domain) { continue }
    if ($v.state -ne 'installed') { continue }
    if (-not $v.local) { continue }
    $names += (Split-Path $v.local -Leaf)
  }
} else {
  $names = (Get-ChildItem (Join-Path $root 'skills') -Directory -ErrorAction SilentlyContinue).Name
}

if (-not $names -or $names.Count -eq 0) { Write-Host '没有可装的 skill（skills/ 为空？）' -ForegroundColor Yellow; exit 0 }

# L0 常驻估算：挂上的 skill 各自 when 的长度
$whens = @()
foreach ($n in $names) {
  $hit = $reg.PSObject.Properties | Where-Object { (Split-Path $_.Value.local -Leaf) -eq $n -or $_.Name -eq $n } | Select-Object -First 1
  if ($hit) { $whens += $hit.Value.when }
}
$l0 = 0
foreach ($w in $whens) { if ($w) { $l0 += [int][math]::Ceiling($w.Length / 1.6) } }

Write-Host "宿主 $HostName | 域: $(if ($Domain) { $Domain -join ',' } else { '全量' })"
Write-Host "将挂载 $($names.Count) 个：$($names -join ', ')"
Write-Host "L0 常驻注入约 $l0 token（$($names.Count) 条 when）"

if ($DryRun) { Write-Host 'DryRun，未做任何改动' -ForegroundColor DarkYellow; exit 0 }

$dest = $targets[$HostName]
if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Force -Path $dest | Out-Null }

foreach ($n in $names) {
  $src = Join-Path $root "skills\$n"
  if (-not (Test-Path $src)) { Write-Host "跳过 $n：本地没有 skills\$n" -ForegroundColor Yellow; continue }
  $dst = Join-Path $dest $n
  if (Test-Path $dst) {
    Write-Host "跳过 $n：目标已存在，先手动处理 $dst" -ForegroundColor Yellow
    continue
  }
  if ($Copy) {
    Copy-Item $src -Destination $dst -Recurse
    Write-Host "复制 $n -> $dst" -ForegroundColor Green
  } else {
    New-Item -ItemType Junction -Path $dst -Target $src | Out-Null
    Write-Host "链接 $n : $dst -> $src" -ForegroundColor Green
  }
}

Write-Host "宿主 $HostName 完成。重开宿主后 skill 才会被重新扫描。"