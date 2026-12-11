# scripts/megadot.ps1 -- run the pinned MegaDot (Godot 4.5.1 mono custom build).
#
# MegaDot is a full Godot editor build, and the C# side of the editor needs a
# .NET runtime: without DOTNET_ROOT it aborts with ".NET: Failed to load hostfxr"
# and then crashes with signal 11. We point DOTNET_ROOT at the repo-local SDK so
# the toolchain stays self-contained and version-pinned.
#
# Usage:
#   .\scripts\megadot.ps1 --headless --version
#   .\scripts\megadot.ps1 --headless --path .\SlardarMod --export-pack BasicExport out.pck
#   .\scripts\megadot.ps1 --path .\SlardarMod          # opens the editor GUI

[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)] [string[]] $Arguments
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

$exe = Get-GodotExe
if (-not $env:DOTNET_ROOT) {
    $env:DOTNET_ROOT = Join-Path $ToolsRoot 'dotnet'
}

& $exe @Arguments
$code = $LASTEXITCODE
# See scripts/gdre.ps1: exit only when this script owns the process (-File run).
if ($MyInvocation.InvocationName -ne '&') { exit $code }
