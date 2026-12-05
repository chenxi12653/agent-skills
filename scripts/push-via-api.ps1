# 当 github.com:443 连不上、但 api.github.com 可用时，用 REST API 直接推提交
# 需要 gh 已登录（gh auth status 通过）
# 用法: pwsh -File scripts\push-via-api.ps1 [-Message "提交信息"] [-Repo owner/name]
param(
  [string]$Message = "sync: from local working copy",
  [string]$Repo = "",
  [int]$ThrottleMs = 120
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  if (-not $Repo) { $Repo = (gh repo view --json nameWithOwner --jq '.nameWithOwner') }
  Write-Host "目标仓库: $Repo"

  $files = git ls-files
  Write-Host "文件数: $($files.Count)"
  $utf8 = New-Object System.Text.UTF8Encoding($false)   # 无 BOM，否则 gh 解析 JSON 失败
  $tmp = Join-Path $env:TEMP 'gh-blob-payload.json'

  # 统一的重试封装：gh api 偶发 403 次级限流或空响应，退避重试
  function Invoke-GhApi {
    param([string]$Endpoint, [string]$Method, [string]$PayloadPath, [int]$Retries = 4)
    for ($t = 1; $t -le $Retries; $t++) {
      $out = & gh api --method $Method $Endpoint --input $PayloadPath 2>&1
      if ($LASTEXITCODE -eq 0) { return (($out | Out-String) | ConvertFrom-Json) }
      $msg = ($out | Out-String).Trim()
      if ($t -eq $Retries) { throw "gh api 失败 ($Endpoint): $msg" }
      Write-Host "  重试 $t/$($Retries - 1): $($msg -split "`n")[0]" -ForegroundColor DarkYellow
      Start-Sleep -Milliseconds ($ThrottleMs * $t * 10)
    }
  }

  # 1) 逐个上传 blob
  $tree = @()
  $i = 0
  foreach ($f in $files) {
    $i++
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $root $f)))
    [IO.File]::WriteAllText($tmp, (@{ content = $b64; encoding = 'base64' } | ConvertTo-Json -Compress), $utf8)
    $res = Invoke-GhApi -Endpoint "repos/$Repo/git/blobs" -Method POST -PayloadPath $tmp
    if (-not $res.sha) { throw "blob 上传失败: $f" }
    $tree += @{ path = ($f -replace '\\', '/'); mode = '100644'; type = 'blob'; sha = $res.sha }
    Write-Progress -Activity 'uploading blobs' -Status "$i/$($files.Count) $f" -PercentComplete ($i / $files.Count * 100)
    Start-Sleep -Milliseconds 60
  }
  Write-Progress -Activity 'uploading blobs' -Completed

  # 2) 建 tree
  [IO.File]::WriteAllText($tmp, (@{ tree = $tree } | ConvertTo-Json -Depth 6 -Compress), $utf8)
  $treeSha = (Invoke-GhApi -Endpoint "repos/$Repo/git/trees" -Method POST -PayloadPath $tmp).sha

  # 3) 建 commit（有父提交就接上）
  $parents = @()
  $existing = $null
  try { $existing = gh api "repos/$Repo/git/ref/heads/main" 2>$null | ConvertFrom-Json } catch { }
  if ($existing) { $parents = @($existing.object.sha) }

  $commitObj = @{ message = $Message; tree = $treeSha }
  if ($parents.Count -gt 0) { $commitObj.parents = $parents }
  [IO.File]::WriteAllText($tmp, ($commitObj | ConvertTo-Json -Depth 6 -Compress), $utf8)
  $commitSha = (Invoke-GhApi -Endpoint "repos/$Repo/git/commits" -Method POST -PayloadPath $tmp).sha

  # 4) 移动分支
  if ($existing) {
    [IO.File]::WriteAllText($tmp, (@{ sha = $commitSha; force = $true } | ConvertTo-Json -Compress), $utf8)
    Invoke-GhApi -Endpoint "repos/$Repo/git/refs/heads/main" -Method PATCH -PayloadPath $tmp | Out-Null
  } else {
    [IO.File]::WriteAllText($tmp, (@{ ref = 'refs/heads/main'; sha = $commitSha } | ConvertTo-Json -Compress), $utf8)
    Invoke-GhApi -Endpoint "repos/$Repo/git/refs" -Method POST -PayloadPath $tmp | Out-Null
  }

  Write-Host "已推送 $($tree.Count) 个文件，commit $commitSha -> main" -ForegroundColor Green
} finally {
  Pop-Location
}