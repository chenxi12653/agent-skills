# 当 github.com:443 连不上、但 api.github.com 可用时，用 REST API 直接推提交
# 需要 gh 已登录（gh auth status 通过）
# 用法: pwsh -File scripts\push-via-api.ps1 [-Message "提交信息"]
param(
  [string]$Message = "sync: from local working copy",
  [string]$Repo = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  if (-not $Repo) {
    $Repo = (gh repo view --json nameWithOwner --jq '.nameWithOwner')
  }
  Write-Host "目标仓库: $Repo"

  $files = git ls-files
  Write-Host "文件数: $($files.Count)"
  $utf8 = New-Object System.Text.UTF8Encoding($false)   # 无 BOM，否则 gh 解析 JSON 失败

  # 1) 逐个上传 blob
  $tree = @()
  $i = 0
  $tmp = Join-Path $env:TEMP 'gh-blob-payload.json'
  foreach ($f in $files) {
    $i++
    $full = Join-Path $root $f
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($full))
    $payload = @{ content = $b64; encoding = 'base64' } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText($tmp, $payload, $utf8)
    $sha = (gh api --method POST "repos/$Repo/git/blobs" --input $tmp | ConvertFrom-Json).sha
    if (-not $sha) { throw "blob 上传失败: $f" }
    $tree += @{ path = ($f -replace '\\', '/'); mode = '100644'; type = 'blob'; sha = $sha }
    Write-Progress -Activity 'uploading blobs' -Status $f -PercentComplete ($i / $files.Count * 100)
  }
  Write-Progress -Activity 'uploading blobs' -Completed

  # 2) 建 tree
  $treePayload = @{ tree = $tree } | ConvertTo-Json -Depth 6 -Compress
  [IO.File]::WriteAllText($tmp, $treePayload, $utf8)
  $treeSha = (gh api --method POST "repos/$Repo/git/trees" --input $tmp | ConvertFrom-Json).sha

  # 3) 建 commit（有父提交就接上）
  $parents = @()
  $existing = $null
  try { $existing = gh api "repos/$Repo/git/ref/heads/main" 2>$null | ConvertFrom-Json } catch { }
  if ($existing) { $parents = @($existing.object.sha) }

  $commitObj = @{ message = $Message; tree = $treeSha }
  if ($parents.Count -gt 0) { $commitObj.parents = $parents }
  $commitPayload = $commitObj | ConvertTo-Json -Depth 6 -Compress
  [IO.File]::WriteAllText($tmp, $commitPayload, $utf8)
  $commitSha = (gh api --method POST "repos/$Repo/git/commits" --input $tmp | ConvertFrom-Json).sha

  # 4) 移动分支
  if ($existing) {
    $refPayload = @{ sha = $commitSha; force = $true } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText($tmp, $refPayload, $utf8)
    gh api --method PATCH "repos/$Repo/git/refs/heads/main" --input $tmp | Out-Null
  } else {
    $refPayload = @{ ref = 'refs/heads/main'; sha = $commitSha } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText($tmp, $refPayload, $utf8)
    gh api --method POST "repos/$Repo/git/refs" --input $tmp | Out-Null
  }

  # 5) 让本地远端指针跟上，避免下次误判
  Write-Host "已推送 commit $commitSha -> main" -ForegroundColor Green
} finally {
  Pop-Location
}