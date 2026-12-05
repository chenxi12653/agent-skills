# 零依赖自检：校验 manifest、入口路径、环境变量、可选探测命令
# 用法: pwsh -File scripts\doctor.ps1
#       pwsh -File scripts\doctor.ps1 -Probe      # 额外执行 entry.probe
param([switch]$Probe)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$osKey = if ($IsWindows) { 'windows' } elseif ($IsMacOS) { 'macos' } else { 'linux' }
$required = @('name', 'version', 'summary', 'entry', 'platforms', 'hosts')
$rows = @()
$failed = 0

function Expand([string]$p) {
  if (-not $p) { return $null }
  $p = $p -replace '\$HOME', $HOME
  return [Environment]::ExpandEnvironmentVariables($p)
}

Get-ChildItem (Join-Path $root 'skills') -Directory | ForEach-Object {
  $dir = $_.Name
  $file = Join-Path $_.FullName 'manifest.json'
  if (-not (Test-Path $file)) {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'manifest'; Result = 'FAIL'; Detail = '缺少 manifest.json' }
    $script:failed++
    return
  }
  try { $m = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json }
  catch {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'json'; Result = 'FAIL'; Detail = $_.Exception.Message }
    $script:failed++
    return
  }
  $missing = $required | Where-Object { -not $m.PSObject.Properties.Name.Contains($_) }
  if ($missing) {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'schema'; Result = 'FAIL'; Detail = "缺字段: $($missing -join ',')" }
    $script:failed++
  }
  if ($m.name -ne $dir) {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'name'; Result = 'FAIL'; Detail = "name 与目录不一致: $($m.name)" }
    $script:failed++
  } else {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'name'; Result = 'OK'; Detail = $m.name }
  }

  $plat = $m.platforms.$osKey
  if ($plat -eq 'none') {
    $rows += [pscustomobject]@{ Skill = $dir; Check = "platform:$osKey"; Result = 'SKIP'; Detail = '本平台不支持' }
  } else {
    $rows += [pscustomobject]@{ Skill = $dir; Check = "platform:$osKey"; Result = 'OK'; Detail = $plat }
  }

  $entryPath = Expand $m.entry.$osKey
  if ($entryPath) {
    if (Test-Path $entryPath) {
      $rows += [pscustomobject]@{ Skill = $dir; Check = 'entry'; Result = 'OK'; Detail = $entryPath }
    } else {
      $rows += [pscustomobject]@{ Skill = $dir; Check = 'entry'; Result = 'FAIL'; Detail = "找不到: $entryPath" }
      $script:failed++
    }
  } elseif ($m.entry.type -in @('cli', 'hybrid')) {
    $rows += [pscustomobject]@{ Skill = $dir; Check = 'entry'; Result = 'WARN'; Detail = 'cli 类型但未声明本平台路径' }
  }

  foreach ($e in @($m.env)) {
    if (-not $e.name) { continue }
    $val = [Environment]::GetEnvironmentVariable($e.name)
    if ($val) {
      $rows += [pscustomobject]@{ Skill = $dir; Check = "env:$($e.name)"; Result = 'OK'; Detail = '已设置' }
    } elseif ($e.required) {
      $rows += [pscustomobject]@{ Skill = $dir; Check = "env:$($e.name)"; Result = 'FAIL'; Detail = '必填但未设置' }
      $script:failed++
    } else {
      $rows += [pscustomobject]@{ Skill = $dir; Check = "env:$($e.name)"; Result = 'WARN'; Detail = '未设置（可选）' }
    }
  }

  if ($Probe -and $m.entry.probe -and $entryPath -and (Test-Path $entryPath)) {
    $exe, $argsList = ($m.entry.probe -split ' ', 2)
    if ($exe -eq 'rea') { $exe = $entryPath }
    try {
      $out = & $exe $argsList 2>&1 | Out-String
      $ok = $LASTEXITCODE -eq 0
      $res = 'FAIL'
      if ($ok) { $res = 'OK' }
      $rows += [pscustomobject]@{ Skill = $dir; Check = 'probe'; Result = $res; Detail = ($out.Trim() -split "`n")[0] }
      if (-not $ok) { $script:failed++ }
    } catch {
      $rows += [pscustomobject]@{ Skill = $dir; Check = 'probe'; Result = 'FAIL'; Detail = $_.Exception.Message }
      $script:failed++
    }
  }
}

$rows | Format-Table -AutoSize
if ($failed -gt 0) { Write-Host "$failed 项未通过" -ForegroundColor Red; exit 1 }
Write-Host '全部通过' -ForegroundColor Green