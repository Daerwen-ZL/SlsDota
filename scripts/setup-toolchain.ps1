# scripts/setup-toolchain.ps1 — install the .NET SDK and MegaDot used to build the mod.
#
# Everything is downloaded with the harness Node runtime (see scripts/node.ps1),
# because the sandboxed shell has no working Windows Schannel TLS.
#
# Pinned versions (must match the game build; see docs/00-facts.md):
#   .NET SDK   9.0.321        (game ships Microsoft.NETCore.App 9.0.7, runtimeconfig tfm net9.0)
#   MegaDot    4.5.1-m.14     (godot.log reports "MegaDot v4.5.1.m.14.mono.custom_build")
#
# Usage:
#   .\scripts\setup-toolchain.ps1              # install what is missing
#   .\scripts\setup-toolchain.ps1 -Force       # re-download and re-extract
#   .\scripts\setup-toolchain.ps1 -CheckOnly   # report status, change nothing

[CmdletBinding()]
param(
    [switch] $Force,
    [switch] $CheckOnly,
    [string] $ToolsRoot
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'node.ps1')

# 工具链装在仓库内（.tools\），不写 C:\Tools：
#   1) 沙箱只允许写工作区，C:\Tools 会被拒绝；
#   2) 工程自包含，删掉仓库即彻底清理；
#   3) .tools/ 已在 .gitignore 中排除。
if (-not $PSBoundParameters.ContainsKey('ToolsRoot')) {
    $ToolsRoot = Join-Path (Split-Path -Parent $PSScriptRoot) '.tools'
}

$DotnetVersion = '9.0.321'
$DotnetUrl = "https://builds.dotnet.microsoft.com/dotnet/Sdk/$DotnetVersion/dotnet-sdk-$DotnetVersion-win-x64.zip"

$MegaDotVersion = '4.5.1-m.14'
$MegaDotFile = "megadot-$MegaDotVersion-windows-x86_64-llvm-editor-csharp.zip"
$MegaDotUrl = "https://megadot.megacrit.com/api/$MegaDotVersion/$MegaDotFile"

$Cache = Join-Path $PSScriptRoot '..\_installers\cache'
$DotnetDir = Join-Path $ToolsRoot 'dotnet'
$MegaDotDir = Join-Path $ToolsRoot 'MegaDot'
$DotnetExe = Join-Path $DotnetDir 'dotnet.exe'

function Expand-ZipFast {
    param([string] $Zip, [string] $Dest)
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    # bsdtar ships with Windows 10+ and is far faster than Expand-Archive on big zips.
    & tar.exe -xf $Zip -C $Dest
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "tar failed ($LASTEXITCODE); falling back to Expand-Archive"
        Expand-Archive -Path $Zip -DestinationPath $Dest -Force
    }
}

function Get-Cached {
    param([string] $Url, [string] $Name)

    New-Item -ItemType Directory -Force -Path $Cache | Out-Null
    $out = Join-Path $Cache $Name
    if ((Test-Path $out) -and -not $Force) {
        $mb = [math]::Round((Get-Item $out).Length / 1MB, 1)
        Write-Host "  cached: $Name ($mb MB)"
        return $out
    }
    Write-Host "  downloading: $Url"
    Get-Url $Url $out | Out-Null
    $mb = [math]::Round((Get-Item $out).Length / 1MB, 1)
    Write-Host "  downloaded: $Name ($mb MB)"
    return $out
}

Write-Host '=== StS2 mod toolchain ==='

# ---------- .NET SDK ----------
$dotnetReady = (Test-Path $DotnetExe)
if ($dotnetReady) {
    $sdks = & $DotnetExe --list-sdks 2>&1
    $has9 = $sdks | Where-Object { $_ -match '^9\.0\.' }
    Write-Host "[dotnet] installed at $DotnetDir (9.x present: $([bool]$has9))"
    $dotnetReady = [bool]$has9
}
else {
    Write-Host "[dotnet] not installed at $DotnetDir"
}

if (-not $CheckOnly -and -not $dotnetReady) {
    $zip = Get-Cached $DotnetUrl "dotnet-sdk-$DotnetVersion-win-x64.zip"
    Write-Host "  extracting to $DotnetDir ..."
    if ($Force -and (Test-Path $DotnetDir)) { Remove-Item $DotnetDir -Recurse -Force }
    Expand-ZipFast $zip $DotnetDir
    $dotnetReady = Test-Path $DotnetExe
}

# ---------- MegaDot ----------
$megaExe = $null
if (Test-Path $MegaDotDir) {
    $megaExe = Get-ChildItem $MegaDotDir -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'megadot|godot' } | Select-Object -First 1 -ExpandProperty FullName
}
Write-Host "[MegaDot] $(if ($megaExe) { "exe: $megaExe" } else { "not installed at $MegaDotDir" })"

if (-not $CheckOnly -and -not $megaExe) {
    $zip = Get-Cached $MegaDotUrl $MegaDotFile
    Write-Host "  extracting to $MegaDotDir ... (551 MB zip, this takes a few minutes)"
    if ($Force -and (Test-Path $MegaDotDir)) { Remove-Item $MegaDotDir -Recurse -Force }
    Expand-ZipFast $zip $MegaDotDir
    $megaExe = Get-ChildItem $MegaDotDir -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'megadot|godot' } | Select-Object -First 1 -ExpandProperty FullName
}

Write-Host ''
Write-Host '=== summary ==='
Write-Host ("dotnet  : " + $(if ($dotnetReady) { "$DotnetExe" } else { 'MISSING' }))
if ($dotnetReady) { Write-Host ("          " + ((& $DotnetExe --list-sdks 2>&1) -join '; ')) }
Write-Host ("MegaDot : " + $(if ($megaExe) { $megaExe } else { 'MISSING' }))
Write-Host ("cache   : " + (Resolve-Path $Cache -ErrorAction SilentlyContinue))

if (-not $CheckOnly -and (-not $dotnetReady -or -not $megaExe)) {
    throw 'toolchain incomplete'
}
