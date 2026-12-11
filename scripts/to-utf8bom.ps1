# scripts/to-utf8bom.ps1 -- ensure PowerShell scripts are UTF-8 WITH BOM.
#
# Why: Windows PowerShell 5.1 (the only PowerShell on this machine) decodes
# BOM-less .ps1 files as ANSI, which corrupts non-ASCII text (Chinese comments,
# labels, error messages) and can even break parsing. UTF-8 with BOM is the
# only encoding both PS 5.1 and PS 7 read correctly.
#
# NOTE: this file is intentionally ASCII-only so that it runs correctly even
# before the conversion has happened.
#
# Usage:
#   .\scripts\to-utf8bom.ps1            # convert all tracked/in-repo .ps1 + .psm1
#   .\scripts\to-utf8bom.ps1 -Check     # report only, change nothing

[CmdletBinding()]
param(
    [switch] $Check,
    [string] $Root
)

$ErrorActionPreference = 'Stop'

if (-not $PSBoundParameters.ContainsKey('Root')) {
    $Root = Split-Path -Parent $PSScriptRoot
}

$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$files = Get-ChildItem -Path $Root -Recurse -Include *.ps1, *.psm1 -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.FullName -notmatch '\\installers\\' }

$changed = 0
$already = 0

foreach ($f in $files) {
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF

    if ($hasBom) {
        $already++
        continue
    }

    if ($Check) {
        Write-Host ("NEEDS BOM: {0}" -f $f.FullName)
        $changed++
        continue
    }

    # Decode as UTF-8 (our files are written as UTF-8 without BOM) and rewrite with BOM.
    $text = $utf8NoBom.GetString($bytes)
    [System.IO.File]::WriteAllText($f.FullName, $text, $utf8Bom)
    Write-Host ("converted: {0}" -f $f.FullName)
    $changed++
}

Write-Host ("done. converted/needs: {0}  already-bom: {1}" -f $changed, $already)
if ($Check -and $changed -gt 0) { exit 1 }
exit 0
