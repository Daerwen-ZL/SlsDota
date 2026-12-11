# scripts/install-baselib.ps1 — 把 BaseLib 装进游戏的 mods 目录（无需 Steam Workshop）。
#
# 从 GitHub 最新 release 下载 BaseLib.dll / .pck / .json 三个文件。
# 已订阅 Workshop 的话，本脚本不是必需的（两者二选一，不要同时存在两份）。
#
# Usage:
#   .\scripts\install-baselib.ps1
#   .\scripts\install-baselib.ps1 -Version v3.4.9
#   .\scripts\install-baselib.ps1 -Check        # 只看当前状态

[CmdletBinding()]
param(
    [string] $Version,
    [switch] $Check
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')
. (Join-Path $PSScriptRoot 'node.ps1')

$destDir = Join-Path $ModsDir 'BaseLib'

if ($Check) {
    if (Test-Path $destDir) {
        Write-Host "[baselib] local install present: $destDir"
        Get-ChildItem $destDir | Select-Object Name, @{n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
    }
    else { Write-Host "[baselib] no local install at $destDir" }

    $workshop = [System.IO.Path]::GetFullPath((Join-Path $GameDir '..\..\workshop\content\2868840\3737335127\BaseLib'))
    Write-Host "[baselib] workshop path: $workshop (exists: $(Test-Path $workshop))"
    exit 0
}

# ── 解析 release ───────────────────────────────────────────────────────────
$api = if ($Version) {
    "https://api.github.com/repos/Alchyr/BaseLib-StS2/releases/tags/$Version"
}
else {
    'https://api.github.com/repos/Alchyr/BaseLib-StS2/releases/latest'
}

Write-Host "[baselib] query $api"
$rel = Get-UrlText $api | ConvertFrom-Json
Write-Host "[baselib] release $($rel.tag_name)"

New-Item -ItemType Directory -Force -Path $destDir | Out-Null

$wanted = @('BaseLib.dll', 'BaseLib.pck', 'BaseLib.json')
foreach ($name in $wanted) {
    $asset = $rel.assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
    if (-not $asset) { throw "release $($rel.tag_name) has no asset named $name" }
    $out = Join-Path $destDir $name
    Write-Host "  $name ($([math]::Round($asset.size / 1KB, 1)) KB)"
    Get-Url $asset.browser_download_url $out | Out-Null
}

Write-Host "[baselib] installed to $destDir"
Get-ChildItem $destDir | Select-Object Name, @{n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
Write-Host '[baselib] remember to record the version in docs/compat-matrix.md'
