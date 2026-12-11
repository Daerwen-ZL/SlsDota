# scripts/build.ps1 — 只编译 C#（最快，用于纯代码迭代）。
#
# 改了文本/图片/场景请用 publish.ps1，否则游戏里看不到变化。

[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')] [string] $Configuration = 'Debug',
    [switch] $CopyToMods
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

Assert-Dotnet
$csproj = Assert-Project

Write-Host "[build] $csproj ($Configuration)"
# 部署一律由本脚本/PowerShell 负责：MSBuild 的 Copy 任务写不了游戏目录（见 publish.ps1 注释）。
& $DotnetExe build $csproj -c $Configuration -nologo -p:SkipCopyToMods=true
if ($LASTEXITCODE -ne 0) { throw "dotnet build failed ($LASTEXITCODE)" }

if ($CopyToMods) {
    $dll = Get-ChildItem $ProjectDir -Recurse -Filter "$ModId.dll" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $dll) { throw "built $ModId.dll not found" }
    New-Item -ItemType Directory -Force -Path $ModOutputDir | Out-Null
    Copy-Item $dll.FullName $ModOutputDir -Force
    Write-Host "[build] copied $($dll.Name) -> $ModOutputDir"
}

Write-Host '[build] ok'
