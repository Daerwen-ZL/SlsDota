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
$script:GdreRoot = Join-Path $script:ToolsRoot 'GDRE'
$script:GdreExe = Join-Path $script:GdreRoot 'gdre_tools.exe'
# GDRE (Godot based) insists on writing user://logs next to the profile; the
# sandbox denies child processes writes to %APPDATA%, so point APPDATA at the
# workspace when launching it (the wrapper scripts/gdre.ps1 does this).
$script:GdreUserData = Join-Path $script:ToolsRoot 'tmp\gdre-appdata'
$script:NodeExe = $(@(
        'C:\Program Files\nodejs\node.exe'
        'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\node\bin\node.exe'
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1)
$script:CodeExe = 'C:\Program Files\Microsoft VS Code\bin\code.cmd'
$script:GitExe = 'C:\Program Files\Git\cmd\git.exe'
$script:GameDir = 'D:\Steam\steamapps\common\Slay the Spire 2'
$script:ModsDir = Join-Path $script:GameDir 'mods'
$script:ModOutputDir = Join-Path $script:ModsDir $script:ModId

# 注意：Set-DotnetEnv 会把 APPDATA 重定向进 .tools（为了构建自包含），
# 所以真实的游戏日志路径必须在脚本加载时先固定下来，不能依赖运行时的 $env:APPDATA。
$script:RealAppData = $env:APPDATA
$script:GameLog = Join-Path $script:RealAppData 'SlayTheSpire2\logs\godot.log'

function Get-GameLogPath { return $script:GameLog }

function Get-PythonExe {
    $p = 'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
    if (Test-Path $p) { return $p }
    throw "Python runtime not found at $p"
}

function Get-GodotExe {
    <#
    找到 MegaDot 的可执行文件（不同发布包命名略有差异）。
    优先 *_console.exe：它带控制台、适合脚本，非 console 版在无窗口环境里会缺
    标准输出。MegaDot 还要求能找到 hostfxr，所以调用方应通过 scripts\megadot.ps1
    设置 DOTNET_ROOT（见该脚本）。
    #>
    if (-not (Test-Path $script:MegaDotRoot)) {
        throw "MegaDot not installed at $($script:MegaDotRoot). Run scripts\setup-toolchain.ps1"
    }
    $exe = Get-ChildItem $script:MegaDotRoot -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(MegaDot|Godot|megadot|godot).*\.exe$' } |
        Sort-Object { if ($_.Name -match 'console') { 0 } else { 1 } } |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not $exe) { throw "no MegaDot/Godot executable found under $($script:MegaDotRoot)" }
    return $exe
}

function Assert-Gdre {
    if (-not (Test-Path $script:GdreExe)) {
        throw "GDRE not installed at $($script:GdreExe). Run scripts\setup-gdre.ps1"
    }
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
    Set-DotnetEnv
}

function Set-DotnetEnv {
    <#
    .NET 默认把首次运行配置写到 %USERPROFILE%\.dotnet、包缓存写到 %USERPROFILE%\.nuget，
    两者都在工作区之外，沙箱会拒绝。把它们重定向到 .tools\ 下，工程因此自包含。
    #>
    $env:DOTNET_CLI_HOME = Join-Path $script:ToolsRoot 'dotnet-home'
    $env:NUGET_PACKAGES = Join-Path $script:ToolsRoot 'nuget-packages'
    $env:DOTNET_ROOT = Join-Path $script:ToolsRoot 'dotnet'
    $env:DOTNET_SKIP_FIRST_TIME_EXPERIENCE = '1'
    $env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
    $env:DOTNET_NOLOGO = '1'
    $env:DOTNET_GENERATE_ASPNET_CERTIFICATE = 'false'
    # MSBuild 会在 %TEMP% 下建 MSBuildTemp，默认位置在沙箱外会被拒绝。
    $tmp = Join-Path $script:ToolsRoot 'tmp'
    if (-not (Test-Path $tmp)) { New-Item -ItemType Directory -Force -Path $tmp | Out-Null }
    $env:TMP = $tmp
    $env:TEMP = $tmp
    foreach ($d in @($env:DOTNET_CLI_HOME, $env:NUGET_PACKAGES)) {
        if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    }

    # NuGet 会读 %APPDATA%\NuGet\NuGet.Config，该路径在沙箱里不可读，
    # 会导致 SDK 解析器直接报 "Failed to load NuGet settings"。
    # 把 APPDATA 指向仓库内，并放一份我们自己的 NuGet 配置。
    $appData = Join-Path $script:ToolsRoot 'appdata\Roaming'
    $nugetCfgDir = Join-Path $appData 'NuGet'
    if (-not (Test-Path $nugetCfgDir)) { New-Item -ItemType Directory -Force -Path $nugetCfgDir | Out-Null }
    $repoNuget = Join-Path $script:RepoRoot 'NuGet.Config'
    if ((Test-Path $repoNuget) -and -not (Test-Path (Join-Path $nugetCfgDir 'NuGet.Config'))) {
        Copy-Item $repoNuget (Join-Path $nugetCfgDir 'NuGet.Config')
    }
    $env:APPDATA = $appData
}

function Get-ExportPresetName {
    <# 从 export_presets.cfg 读取第一个 preset 名字，用于 Godot --export-pack。 #>
    $cfg = Join-Path $script:ProjectDir 'export_presets.cfg'
    if (-not (Test-Path $cfg)) { return $null }
    $line = Select-String -Path $cfg -Pattern '^name="(.+)"' | Select-Object -First 1
    if ($line) { return $line.Matches[0].Groups[1].Value }
    return $null
}
