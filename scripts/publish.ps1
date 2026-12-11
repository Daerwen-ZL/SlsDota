# scripts/publish.ps1 — 编译 + 用 MegaDot 导出 pck + 复制到游戏 mods 目录。
#
# 文本 / 图片 / 场景等非代码改动必须走这个脚本，只 build 是不会生效的。
#
# Usage:
#   .\scripts\publish.ps1
#   .\scripts\publish.ps1 -Configuration Release
#   .\scripts\publish.ps1 -SkipExport          # 仅复制现有产物（快速重装）

[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')] [string] $Configuration = 'Debug',
    [switch] $SkipExport
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

Assert-Dotnet
$csproj = Assert-Project

# ── 1) 编译 ────────────────────────────────────────────────────────────────
Write-Host "[publish] build ($Configuration)"
& $DotnetExe build $csproj -c $Configuration -nologo
if ($LASTEXITCODE -ne 0) { throw "dotnet build failed ($LASTEXITCODE)" }

$dll = Get-ChildItem $ProjectDir -Recurse -Filter "$ModId.dll" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $dll) { throw "built $ModId.dll not found" }

# ── 2) 清单 ────────────────────────────────────────────────────────────────
if (-not (Test-Path $ManifestPath)) { throw "manifest not found: $ManifestPath" }

# ── 3) 导出 pck ───────────────────────────────────────────────────────────
New-Item -ItemType Directory -Force -Path $ModOutputDir | Out-Null
$pckOut = Join-Path $ModOutputDir "$ModId.pck"

if (-not $SkipExport) {
    $godot = Get-GodotExe
    $preset = Get-ExportPresetName
    if (-not $preset) {
        Write-Warning '未找到 export_presets.cfg 或其中没有 preset，跳过 pck 导出。'
        Write-Warning '模板工程生成后请先确认 export_presets.cfg 存在；纯代码改动可加 -SkipExport。'
    }
    else {
        Write-Host "[publish] export pack (preset='$preset')"
        & $godot --headless --path $ProjectDir --export-pack $preset $pckOut
        if ($LASTEXITCODE -ne 0) { throw "godot --export-pack failed ($LASTEXITCODE)" }
        if (-not (Test-Path $pckOut)) { throw "expected pck not produced: $pckOut" }
        Write-Host "[publish] pck: $pckOut ($([math]::Round((Get-Item $pckOut).Length/1KB,1)) KB)"
    }
}

# ── 4) 复制产物 ───────────────────────────────────────────────────────────
Copy-Item $dll.FullName $ModOutputDir -Force
Copy-Item $ManifestPath $ModOutputDir -Force

# pdb 供调试器使用（可选，缺失不报错）
$pdb = Get-ChildItem $ProjectDir -Recurse -Filter "$ModId.pdb" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($pdb) { Copy-Item $pdb.FullName $ModOutputDir -Force }

Write-Host "[publish] -> $ModOutputDir"
Get-ChildItem $ModOutputDir | Select-Object Name, @{n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } } | Format-Table -AutoSize
Write-Host '[publish] ok — 游戏内 Settings → Mod Settings 检查是否标红'
