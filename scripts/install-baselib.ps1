# scripts/install-baselib.ps1 -- install BaseLib into the game's mods folder.
#
# Preferred source: the NuGet package `Alchyr.Sts2.BaseLib` that the build
# already restores. It ships the runtime files (BaseLib.dll/.pck/.json) under
# `Content/`, so installing is a local copy -- no network, and the version is
# pinned by the project file.
#
# Fallback: `-FromGitHub` downloads the latest release assets instead (needs a
# stable connection; GitHub asset transfers are flaky on some networks).
#
# Usage:
#   .\scripts\install-baselib.ps1              # copy from NuGet cache (offline)
#   .\scripts\install-baselib.ps1 -Check       # report status only
#   .\scripts\install-baselib.ps1 -FromGitHub [-Version v3.4.9]

[CmdletBinding()]
param(
    [switch] $Check,
    [switch] $FromGitHub,
    [string] $Version
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

$destDir = Join-Path $ModsDir 'BaseLib'
$workshop = [System.IO.Path]::GetFullPath((Join-Path $GameDir '..\..\workshop\content\2868840\3737335127\BaseLib'))

function Get-CachedBaseLibVersions {
    $root = Join-Path $ToolsRoot 'nuget-packages\alchyr.sts2.baselib'
    if (-not (Test-Path $root)) { return @() }
    Get-ChildItem $root -Directory |
        Where-Object { $_.Name -match '^\d+\.\d+\.\d+' } |
        Sort-Object { [version]($_.Name -replace '[^0-9.].*$', '') } -Descending
}

if ($Check) {
    "local install : $destDir (exists: $(Test-Path $destDir))"
    if (Test-Path $destDir) {
        Get-ChildItem $destDir | Select-Object Name, @{ n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
    }
    "workshop      : $workshop (exists: $(Test-Path $workshop))"
    $cached = Get-CachedBaseLibVersions
    "nuget cache   : $(if ($cached) { ($cached | ForEach-Object Name) -join ', ' } else { 'none' })"
    exit 0
}

# ── 首选：从 NuGet 缓存安装（离线、版本锁定）────────────────────────────────
if (-not $FromGitHub) {
    $cached = Get-CachedBaseLibVersions
    if (-not $cached) {
        throw "no cached Alchyr.Sts2.BaseLib in $ToolsRoot\nuget-packages. Run scripts\publish.ps1 once (it restores), or use -FromGitHub."
    }
    $pkg = $cached[0]
    $ver = $pkg.Name
    $content = Join-Path $pkg.FullName 'Content'
    $lib = Get-ChildItem (Join-Path $pkg.FullName 'lib') -Recurse -Filter 'BaseLib.dll' | Select-Object -First 1
    if (-not (Test-Path $content) -or -not $lib) {
        throw "cached package $ver has no Content/ or lib/BaseLib.dll"
    }

    Write-Host "[baselib] installing $ver from NuGet cache"
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    Copy-Item (Join-Path $content '*') $destDir -Force
    Copy-Item $lib.FullName (Join-Path $destDir 'BaseLib.dll') -Force

    Write-Host "[baselib] installed to $destDir"
    Get-ChildItem $destDir | Select-Object Name, @{ n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
    Write-Host "[baselib] version $ver -- record it in docs/compat-matrix.md"
    exit 0
}

# ── 备选：GitHub release ───────────────────────────────────────────────────
. (Join-Path $PSScriptRoot 'node.ps1')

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
foreach ($name in @('BaseLib.dll', 'BaseLib.pck', 'BaseLib.json')) {
    $asset = $rel.assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
    if (-not $asset) { throw "release $($rel.tag_name) has no asset named $name" }
    Write-Host "  $name ($([math]::Round($asset.size / 1KB, 1)) KB)"
    Get-Url $asset.browser_download_url (Join-Path $destDir $name) | Out-Null
}

Write-Host "[baselib] installed to $destDir"
Get-ChildItem $destDir | Select-Object Name, @{ n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
