# scripts/godot-export.ps1 -- export the mod .pck with MegaDot and judge success by artifact.
#
# Why this wrapper exists:
#   * MegaDot is a Godot editor build; it needs DOTNET_ROOT or it aborts with
#     "Failed to load hostfxr" (signal 11).
#   * On this machine the editor can finish savepack and then crash while closing
#     its rotated log (exit -1 / 0xC0000005). The .pck is complete, but MSBuild's
#     Exec would fail the whole publish, so success is judged by the artifact:
#     exists, non-empty, and newer than this run started.
#   * Godot also keeps the editor's per-user data next to the binary (._sc_ self
#     contained mode), so there is nothing to write under %APPDATA%.
#
# Usage:
#   .\scripts\godot-export.ps1 -Out .godot\export\SlardarMod.pck -ProjectDir .\SlardarMod
#   .\scripts\godot-export.ps1 -Out D:\tmp\x.pck -Preset BasicExport
#
# Exit codes: 0 exported, 1 not exported (log tails are printed).

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Out,
    [string] $ProjectDir,
    [string] $Preset = 'BasicExport'
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

if ($PSBoundParameters.ContainsKey('ProjectDir')) {
    $ProjectDir = [System.IO.Path]::GetFullPath($ProjectDir)
}
else {
    $ProjectDir = Join-Path $RepoRoot 'SlardarMod'
}
$Out = [System.IO.Path]::GetFullPath($Out)

$exe = Get-GodotExe
if (-not $env:DOTNET_ROOT) { $env:DOTNET_ROOT = Join-Path $ToolsRoot 'dotnet' }

$outDir = Split-Path -Parent $Out
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Remove-Item $Out -Force -ErrorAction SilentlyContinue

$tmp = Join-Path $ToolsRoot 'tmp'
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $tmp "export-$stamp.log"

Write-Host "[godot-export] $Preset -> $Out"

$proc = Start-Process -FilePath $exe -WorkingDirectory $ProjectDir `
    -ArgumentList @('--headless', '--export-pack', $Preset, $Out) `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err" `
    -NoNewWindow -PassThru
$proc.WaitForExit()
$code = $proc.ExitCode

$fresh = (Test-Path $Out) -and ((Get-Item $Out).Length -gt 0) -and
    ((Get-Item $Out).LastWriteTime -ge (Get-Date).AddMinutes(-10))
if (-not $fresh) {
    Write-Host "[godot-export] FAILED (exit $code)"
    if (Test-Path $log) { Write-Host '--- stdout tail ---'; Get-Content $log -Tail 20 }
    if (Test-Path "$log.err") { Write-Host '--- stderr tail ---'; Get-Content "$log.err" -Tail 20 }
    exit 1
}

$kb = [math]::Round((Get-Item $Out).Length / 1KB, 1)
if ($code -ne 0) {
    Write-Host "[godot-export] pck ok ($kb KB); editor exited $code after saving (known shutdown crash, ignored)"
}
else {
    Write-Host "[godot-export] pck ok ($kb KB)"
}
exit 0
