# 开一个任务目录，产物统一落在这里，审核才知道去哪儿读
# 用法: pwsh -File scripts\new-task.ps1 -Skill tabbit [-Id 自定义id]
param(
  [Parameter(Mandatory = $true)][string]$Skill,
  [string]$Id = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

if (-not $Id) { $Id = (Get-Date).ToString('HHmmss') + '-' + (-join ((48..57) + (97..122) | Get-Random -Count 4 | ForEach-Object { [char]$_ })) }

$day = (Get-Date).ToString('yyyy-MM-dd')
$dir = Join-Path $root "outbox\$Skill\$day\$Id"
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$data = [pscustomobject]@{
  skill     = $Skill
  taskId    = $Id
  createdAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
  items     = @()
}
[IO.File]::WriteAllText((Join-Path $dir 'data.json'), ($data | ConvertTo-Json -Depth 6), $utf8)
[IO.File]::WriteAllText((Join-Path $dir 'report.md'), "# $Skill / $Id`n`n执行摘要：`n`n", $utf8)

Write-Host $dir