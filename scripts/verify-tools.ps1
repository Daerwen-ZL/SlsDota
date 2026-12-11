# scripts/verify-tools.ps1 -- smoke test the external toolchain.
#
# This is the acceptance check after scripts\setup-toolchain.ps1 and
# scripts\setup-gdre.ps1, and the test to run before handing off any change to
# the environment. It does not touch the game or the mod: everything it writes
# goes under .tools\tmp.
#
# Checks:
#   1. dotnet SDK 9.x is present in .tools\dotnet
#   2. MegaDot reports 4.5.1.m.14 (the engine build the game embeds)
#   3. GDRE reports v2.7.4
#   4. with -Full: MegaDot can export a pck and GDRE can list that pck
#
# Usage:
#   .\scripts\verify-tools.ps1
#   .\scripts\verify-tools.ps1 -Full     # includes a real pck export (~1 min)

[CmdletBinding()]
param([switch] $Full)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

$script:Failures = 0
$script:Checks = 0

function Report {
    param([string] $Name, [bool] $Passed, [string] $Detail = '')
    $script:Checks++
    if ($Passed) {
        Write-Host ("[ok]   {0} {1}" -f $Name, $Detail)
    }
    else {
        $script:Failures++
        Write-Host ("[FAIL] {0} {1}" -f $Name, $Detail)
    }
}

function Invoke-Captured {
    <#
    Runs a PowerShell script in a child process, capturing stdout+stderr to a
    file. Child process keeps the exit-code quirks of the tools (GDRE returns 1
    for --version) out of this script's control flow.
    #>
    param([string] $ScriptPath, [string[]] $ScriptArgs)
    $tmp = Join-Path $ToolsRoot 'tmp'
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $log = Join-Path $tmp ("verify-{0}.log" -f [guid]::NewGuid().ToString('N'))
    $powershell = Join-Path $PSHOME 'powershell.exe'
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$ScriptPath`"") + $ScriptArgs
    $proc = Start-Process -FilePath $powershell -ArgumentList $argList -NoNewWindow -Wait -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $text = ''
    if (Test-Path $log) { $text += (Get-Content $log -Raw -ErrorAction SilentlyContinue) }
    if (Test-Path "$log.err") { $text += (Get-Content "$log.err" -Raw -ErrorAction SilentlyContinue) }
    Remove-Item $log, "$log.err" -Force -ErrorAction SilentlyContinue
    return @{ ExitCode = $proc.ExitCode; Text = [string]$text }
}

Write-Host '=== toolchain smoke test ==='

# 1) .NET SDK
$dotnetOk = $false
if (Test-Path $DotnetExe) {
    $sdks = (& $DotnetExe --list-sdks 2>&1) -join '; '
    $dotnetOk = $sdks -match '9\.0\.'
    Report 'dotnet SDK 9.x' $dotnetOk $sdks.Trim()
}
else {
    Report 'dotnet SDK 9.x' $false "missing at $DotnetExe"
}

# 2) MegaDot
try {
    $megaExe = Get-GodotExe
    Report 'MegaDot binary' $true $megaExe
    $r = Invoke-Captured (Join-Path $PSScriptRoot 'megadot.ps1') @('--headless', '--version')
    Report 'MegaDot version' ($r.Text -match '4\.5\.1\.m\.14') (($r.Text -split "`n")[0].Trim())
}
catch {
    Report 'MegaDot binary' $false $_.Exception.Message
}

# 3) GDRE
try {
    Assert-Gdre
    Report 'GDRE binary' $true $GdreExe
    $r = Invoke-Captured (Join-Path $PSScriptRoot 'gdre.ps1') @('--headless', '--version')
    Report 'GDRE version' ($r.Text -match 'v2\.7\.4') (($r.Text -split "`n")[0].Trim())
}
catch {
    Report 'GDRE binary' $false $_.Exception.Message
}

# 4) optional round trip: export a pck with MegaDot, read it back with GDRE
if ($Full) {
    $tmp = Join-Path $ToolsRoot 'tmp'
    $pck = Join-Path $tmp 'verify-export.pck'
    Remove-Item $pck -Force -ErrorAction SilentlyContinue
    $r = Invoke-Captured (Join-Path $PSScriptRoot 'megadot.ps1') @(
        '--headless', '--path', $ProjectDir, '--export-pack', 'BasicExport', $pck
    )
    $exported = (Test-Path $pck) -and ((Get-Item $pck).Length -gt 0)
    Report 'MegaDot --export-pack' $exported ("pck {0} KB" -f [math]::Round((Get-Item $pck -ErrorAction SilentlyContinue).Length / 1KB, 0))

    if ($exported) {
        $r = Invoke-Captured (Join-Path $PSScriptRoot 'gdre.ps1') @('--headless', "--list-files=$pck")
        Report 'GDRE --list-files' ($r.Text -match 'Contents:') ''
        Report 'exported pck excludes C# sources' (-not ($r.Text -match 'res://[^\r\n]*\.cs')) ''
        Report 'exported pck ships localization' ($r.Text -match 'res://[^\r\n]*localization[^\r\n]*\.json') ''
    }
}

Write-Host ''
if ($script:Failures -gt 0) {
    throw ("toolchain smoke test failed: {0}/{1}" -f $script:Failures, $script:Checks)
}
Write-Host ("[verify-tools] ok ({0} checks)" -f $script:Checks)
