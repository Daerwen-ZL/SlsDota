# scripts/extract-game-file.ps1 -- read files straight out of the game's PCK.
#
# Why: the best reference for "how does the base game word/label X" is the shipped
# data itself (localization JSON, model ids). This pulls a single res:// file
# without unpacking the whole 2.16 GB pack.
#
# PCK format (Godot 4.4+, pack version 3):
#   header: magic "GDPC"(4) packver(4) major(4) minor(4) patch(4) flags(4)
#           file_base(8) dir_offset(8) reserved(64)
#   at dir_offset: count(4), then per file:
#           path_len(4) path(path_len) offset(8) size(8) md5(16) flags(4)
#   file bytes at file_base + offset  (flags bit 1 = relative file base)
#
# Usage:
#   .\scripts\extract-game-file.ps1 -Path localization/eng/characters.json -OutFile .tools\ref\characters.json
#   .\scripts\extract-game-file.ps1 -List localization/eng/*.json
#   .\scripts\extract-game-file.ps1 -Path localization/zhs/cards.json | Select-String 'SLARDAR'

[CmdletBinding(DefaultParameterSetName = 'Extract')]
param(
    [Parameter(ParameterSetName = 'Extract', Mandatory)]
    [string] $Path,

    [Parameter(ParameterSetName = 'Extract')]
    [string] $OutFile,

    [Parameter(ParameterSetName = 'List', Mandatory)]
    [string] $List,

    [string] $PckPath
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

if (-not $PSCmdlet.MyInvocation.BoundParameters.ContainsKey('PckPath')) {
    $gameDir = 'D:\Steam\steamapps\common\Slay the Spire 2'
    $PckPath = Join-Path $gameDir 'SlayTheSpire2.pck'
}
if (-not (Test-Path $PckPath)) { throw "pck not found: $PckPath" }

$fs = [System.IO.File]::OpenRead($PckPath)
try {
    $br = New-Object System.IO.BinaryReader($fs)

    $magic = [System.Text.Encoding]::ASCII.GetString($br.ReadBytes(4))
    if ($magic -ne 'GDPC') { throw "not a GDPC pack: $magic" }
    $packVer = $br.ReadUInt32()
    $null = $br.ReadUInt32(); $null = $br.ReadUInt32(); $null = $br.ReadUInt32()
    $flags = $br.ReadUInt32()
    $fileBase = $br.ReadUInt64()
    $dirOffset = $br.ReadUInt64()

    $fs.Position = [int64]$dirOffset
    $count = $br.ReadUInt32()

    $index = @{}
    for ($i = 0; $i -lt $count; $i++) {
        $len = $br.ReadUInt32()
        $name = [System.Text.Encoding]::UTF8.GetString($br.ReadBytes([int]$len)).TrimEnd([char]0)
        $off = $br.ReadUInt64()
        $size = $br.ReadUInt64()
        $null = $br.ReadBytes(16)
        $null = $br.ReadUInt32()
        $index[$name] = @{ Offset = [int64]$off; Size = [int64]$size }
    }

    if ($PSCmdlet.ParameterSetName -eq 'List') {
        $index.Keys |
            Where-Object { $_ -like $List } |
            Sort-Object |
            ForEach-Object { '{0,-90} {1,10}' -f $_, $index[$_].Size }
        return
    }

    $key = $Path.TrimStart('/') -replace '^res://', ''
    $entry = $index[$key]
    if (-not $entry) {
        # 容错：允许模糊匹配一次
        $cand = $index.Keys | Where-Object { $_ -like "*$key*" } | Select-Object -First 5
        if ($cand) { throw "not found: $key. Similar: $($cand -join ', ')" }
        throw "not found in pck: $key"
    }

    $fs.Position = $fileBase + $entry.Offset
    $bytes = $br.ReadBytes([int]$entry.Size)

    if ($OutFile) {
        $dir = Split-Path -Parent $OutFile
        if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        [System.IO.File]::WriteAllBytes($OutFile, $bytes)
        Write-Host ("wrote {0} ({1} bytes)" -f $OutFile, $bytes.Length)
    }
    else {
        [System.Text.Encoding]::UTF8.GetString($bytes)
    }
}
finally {
    $fs.Close()
}
