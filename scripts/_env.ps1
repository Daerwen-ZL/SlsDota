# scripts/_env.ps1 — 共享常量与探针。被其余脚本 dot-source。
#
# 只放"路径与发现逻辑"，不放业务。改路径先改这里。

$ErrorActionPreference = 'Stop'

$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:ModId = 'SlardarMod'
$script:ProjectDir = Join-Path $script:RepoRoot 'SlardarMod'
$script:ManifestPath = Join-Path $script:ProjectDir 'SlardarMod.json'
$script:ToolsRoot = Join-Path $script:RepoRoot '.tools'
$script:DotnetExe = Join-Path $script:ToolsRoot 'dotnet\dotnet.exe'
$script:MegaDotRoot = Join-Path $script:ToolsRoot 'MegaDot'
$script:NodeExe = $(@(
        'C:\Program Files\nodejs\node.exe'
        'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\node\bin\node.exe'
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1)
$script:CodeExe = 'C:\Program Files\Microsoft VS Code\bin\code.cmd'
$script:GitExe = 'C:\Program Files\Git\cmd\git.exe'
$script:GameDir = 'D:\Steam\steamapps\common\Slay the Spire 2'
$script:ModsDir = Join-Path $script:GameDir 'mods'
$script:ModOutputDir = Join-Path $script:ModsDir $script:ModId
$script:GameLog = Join-Path $env:APPDATA 'SlayTheSpire2\logs\godot.log'

function Get-PythonExe {
    $p = 'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
    if (Test-Path $p) { return $p }
    throw "Python runtime not found at $p"
}

function Get-GodotExe {
    <# 找到 MegaDot 的可执行文件（不同发布包命名略有差异）。 #>
    if (-not (Test-Path $script:MegaDotRoot)) {
        throw "MegaDot not installed at $($script:MegaDotRoot). Run scripts\setup-toolchain.ps1"
    }
    $exe = Get-ChildItem $script:MegaDotRoot -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(MegaDot|Godot|megadot|godot).*\.exe$' } |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not $exe) { throw "no MegaDot/Godot executable found under $($script:MegaDotRoot)" }
    return $exe
}

function Assert-Project {
    if (-not (Test-Path $script:ProjectDir)) {
        throw "project not found at $($script:ProjectDir). Scaffold it first (see docs/runbook.md §2)."
    }
    $csproj = Get-ChildItem $script:ProjectDir -Filter '*.csproj' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $csproj) { throw "no .csproj in $($script:ProjectDir)" }
    return $csproj.FullName
}

function Assert-Dotnet {
    if (-not (Test-Path $script:DotnetExe)) {
        throw "dotnet not found at $($script:DotnetExe). Run scripts\setup-toolchain.ps1"
    }
}

function Get-ExportPresetName {
    <# 从 export_presets.cfg 读取第一个 preset 名字，用于 Godot --export-pack。 #>
    $cfg = Join-Path $script:ProjectDir 'export_presets.cfg'
    if (-not (Test-Path $cfg)) { return $null }
    $line = Select-String -Path $cfg -Pattern '^name="(.+)"' | Select-Object -First 1
    if ($line) { return $line.Matches[0].Groups[1].Value }
    return $null
}
