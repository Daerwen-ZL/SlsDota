# scripts/gdre.ps1 -- run GDRE Tools (Godot RE Tools) on a PCK / EXE / APK.
#
# GDRE is a Godot application, so before doing anything it creates user://logs
# under %APPDATA%\Godot\app_userdata. In this sandbox child processes are denied
# writes there (the same reason _env.ps1 redirects APPDATA for dotnet and NuGet),
# and GDRE then dies with an access violation. Redirecting APPDATA to a workspace
# directory before launching fixes it.
#
# Usage:
#   .\scripts\gdre.ps1 --headless --version
#   .\scripts\gdre.ps1 --headless --list-files="<game>\SlayTheSpire2.pck"
#   .\scripts\gdre.ps1 --headless --recover="<pck>" --output=.tools\tmp\recovered
#   .\scripts\gdre.ps1                                  # opens the GUI
#
# Note: GDRE returns exit code 1 for --version / --help even on success; only the
# printed version string is meaningful.

[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)] [string[]] $Arguments
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

Assert-Gdre
$env:APPDATA = $GdreUserData
New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null

& $GdreExe @Arguments
$code = $LASTEXITCODE
# `exit` here would terminate a parent session too and can drop buffered stdout
# when the script is dot-sourced or invoked with &; only a standalone -File run
# should own the process exit code.
if ($MyInvocation.InvocationName -ne '&') { exit $code }
