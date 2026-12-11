# scripts/setup-gdre.ps1 -- install GDRE Tools (Godot RE Tools) into <repo>\.tools\GDRE.
#
# GDRE unpacks/inspects Godot PCK files and can recover a whole project from one,
# which is how we read the vanilla Slay the Spire 2 content (localization tables,
# model ids, asset paths, recovered scenes) without guessing.
#
# GitHub release assets tarpit plain GETs in this environment, so the download
# goes through scripts/fetch-chunk.mjs (Range requests, parallel chunks) and the
# SHA-256 is checked against the release digest.
#
# Usage:
#   .\scripts\setup-gdre.ps1              # install what is missing
#   .\scripts\setup-gdre.ps1 -Force       # re-download and re-extract
#   .\scripts\setup-gdre.ps1 -CheckOnly   # report status, change nothing

[CmdletBinding()]
param(
    [switch] $Force,
    [switch] $CheckOnly
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'node.ps1')

$ToolsRoot = Join-Path (Split-Path -Parent $PSScriptRoot) '.tools'
$GdreRoot = Join-Path $ToolsRoot 'GDRE'
$GdreExe = Join-Path $GdreRoot 'gdre_tools.exe'

$Version = '2.7.4'
$FileName = "GDRE_tools-v$Version-windows.zip"
$Url = "https://github.com/GDRETools/gdsdecomp/releases/download/v$Version/$FileName"
$Sha256 = 'af24c563eee501effb194d83595de64696c32547b2246034dbfb891a24bfa0ad'

$Cache = Join-Path $PSScriptRoot '..\_installers\cache'
$ChunkedFetcher = Join-Path $PSScriptRoot 'fetch-chunk.mjs'

function Expand-ZipFast {
    param([string] $Zip, [string] $Dest)
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    & tar.exe -xf $Zip -C $Dest
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "tar failed ($LASTEXITCODE); falling back to Expand-Archive"
        Expand-Archive -Path $Zip -DestinationPath $Dest -Force
    }
}

function Get-Cached {
    param([string] $DownloadUrl, [string] $Name, [int] $Connections = 2)
    New-Item -ItemType Directory -Force -Path $Cache | Out-Null
    $out = Join-Path $Cache $Name
    if ((Test-Path $out) -and -not $Force) {
        Write-Host ("  cached: {0} ({1} MB)" -f $Name, [math]::Round((Get-Item $out).Length / 1MB, 1))
        return $out
    }
    Write-Host "  downloading: $DownloadUrl"
    & $NodeExe $ChunkedFetcher $DownloadUrl $out "--connections=$Connections"
    if ($LASTEXITCODE -ne 0) { throw "download failed ($LASTEXITCODE): $DownloadUrl" }
    return $out
}

Write-Host '=== GDRE Tools ==='

$installed = Test-Path $GdreExe
Write-Host ("[gdre] {0}" -f $(if ($installed) { "installed at $GdreRoot" } else { "not installed at $GdreRoot" }))

if ($CheckOnly) {
    if (-not $installed) { throw 'GDRE missing' }
    return
}

if ($installed -and -not $Force) {
    Write-Host '[gdre] already installed (use -Force to reinstall)'
    return
}

$zip = Get-Cached $Url $FileName 2
$got = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
if ($got -ne $Sha256) {
    Remove-Item $zip -Force -ErrorAction SilentlyContinue
    throw "sha256 mismatch for $FileName`n  expected $Sha256`n  got      $got"
}
Write-Host '  sha256 ok'

if ($Force -and (Test-Path $GdreRoot)) { Remove-Item $GdreRoot -Recurse -Force }
Expand-ZipFast $zip $GdreRoot

if (-not (Test-Path $GdreExe)) { throw "extraction did not produce $GdreExe" }
$mb = [math]::Round((Get-Item $GdreExe).Length / 1MB, 1)
Write-Host "[gdre] installed: $GdreExe ($mb MB)"
Write-Host '[gdre] run it through .\scripts\gdre.ps1 (sets APPDATA so it can write its logs)'
