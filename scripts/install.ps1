# 把仓库里的 skill 装到各宿主的 skill 根目录
# 用法: pwsh -File scripts\install.ps1 -HostName doubao|dsh|claude-code|codex|cursor [-Skill all|名字] [-Copy]
param(
  [Parameter(Mandatory = $true)][ValidateSet('doubao', 'dsh', 'claude-code', 'codex', 'cursor')][string]$HostName,
  [string]$Skill = 'all',
  [switch]$Copy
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
$dest = $targets[$HostName]
if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Force -Path $dest | Out-Null }

$names = if ($Skill -eq 'all') { (Get-ChildItem (Join-Path $root 'skills') -Directory).Name } else { @($Skill) }

foreach ($n in $names) {
  $src = Join-Path $root "skills\$n"
  if (-not (Test-Path $src)) { Write-Host "跳过 $n：仓库里没有" -ForegroundColor Yellow; continue }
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