# scripts/node.ps1 -- Node.js wrapper used for all downloads.
#
# Why: the sandboxed shell cannot use Windows Schannel TLS (curl / PowerShell /
# git fail with SEC_E_NO_CREDENTIALS), but Node has its own TLS stack with full
# egress. Every download in this repo goes through scripts/fetch.mjs run by Node.
#
# NOTE: this file is deliberately ASCII-only. Windows PowerShell 5.1 decodes
# BOM-less .ps1 as ANSI, which corrupts non-ASCII text and can break parsing.
# Keep comments and strings here ASCII; put Chinese docs in docs/*.md instead.
#
# Dot-source for helpers:
#   . .\scripts\node.ps1
#   Get-Url https://api.nuget.org/v3/index.json .tools\f.json
#
# Or call directly:
#   .\scripts\node.ps1 scripts\fetch.mjs <url> <outfile>

$script:NodeExe = $(
    $candidates = @(
        'C:\Program Files\nodejs\node.exe'                                                            # system install (preferred)
        'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\node\bin\node.exe'  # DSH bundled runtime
    )
    ($candidates | Where-Object { Test-Path $_ } | Select-Object -First 1)
)
$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:FetchScript = Join-Path $script:RepoRoot 'scripts\fetch.mjs'

function Assert-Node {
    if (-not $script:NodeExe -or -not (Test-Path $script:NodeExe)) {
        throw 'no usable node.exe found (looked in C:\Program Files\nodejs and the DSH runtime).'
    }
}

function Invoke-Node {
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromRemainingArguments)] [string[]] $NodeArgs)

    Assert-Node
    & $script:NodeExe @NodeArgs
    return $LASTEXITCODE
}

function Get-Url {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Url,
        [Parameter(Mandatory)] [string] $OutFile
    )

    $code = Invoke-Node $script:FetchScript $Url $OutFile
    if ($code -ne 0) { throw "download failed ($code): $Url" }
    return $OutFile
}

function Get-UrlText {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Url)

    Assert-Node
    return (& $script:NodeExe $script:FetchScript $Url) -join "`n"
}

function Test-UrlStatus {
    # Returns the HTTP status code (int), or 0 on transport failure.
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Url)

    $out = (& $script:NodeExe $script:FetchScript $Url --status 2>&1) -join ' '
    if ($out -match 'STATUS (\d+)') { return [int]$Matches[1] }
    return 0
}

if ($MyInvocation.InvocationName -ne '.') {
    if ($args.Count -gt 0) { exit (Invoke-Node @args) }
}
