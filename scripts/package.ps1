# scripts/package.ps1 — 生成可分发的发布包（dist/ 不入库）。
#
# 产物：dist/SlardarMod-<version>.zip，内含 mods\SlardarMod\ 下的全部文件。
# 发布前必须确认 design/art-manifest.csv 全部为 final（无 IP 素材）。

[CmdletBinding()]
param([switch] $AllowPlaceholders)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

# ── 版权自查 ───────────────────────────────────────────────────────────────
$manifest = Join-Path $RepoRoot 'design\art-manifest.csv'
if (Test-Path $manifest) {
    $pending = Import-Csv $manifest | Where-Object { $_.status -ne 'final' }
    if ($pending -and -not $AllowPlaceholders) {
        Write-Host "[package] 仍有 $($pending.Count) 项美术不是 final：" -ForegroundColor Yellow
        $pending | Select-Object -First 10 path, status | Format-Table -AutoSize
        throw '发布包拒绝生成：先把 art-manifest.csv 全部标为 final（或用 -AllowPlaceholders 强制）'
    }
}

if (-not (Test-Path $ModOutputDir)) {
    throw "no published mod at $ModOutputDir. Run scripts\publish.ps1 first"
}

# ── 版本号取自 manifest ───────────────────────────────────────────────────
$mf = Get-Content (Join-Path $ModOutputDir "$ModId.json") -Raw | ConvertFrom-Json
$version = $mf.version
Write-Host "[package] version $version"

$distDir = Join-Path $RepoRoot 'dist'
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$zip = Join-Path $distDir "$ModId-$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }

# 保持 mods/<ModId>/ 的目录结构，玩家解压即用
$stage = Join-Path $distDir "_stage\mods\$ModId"
if (Test-Path (Split-Path $stage -Parent)) { Remove-Item (Split-Path $stage -Parent) -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item (Join-Path $ModOutputDir '*') $stage -Recurse -Force

Compress-Archive -Path (Join-Path $distDir '_stage\mods') -DestinationPath $zip -Force
Remove-Item (Join-Path $distDir '_stage') -Recurse -Force

Write-Host "[package] $zip ($([math]::Round((Get-Item $zip).Length/1KB,1)) KB)"
