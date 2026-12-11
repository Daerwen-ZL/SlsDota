# scripts/publish.ps1 — 构建 + 打包 pck + 部署到游戏 mods 目录。
#
# 两条链：
#   默认（正式链）: dotnet publish → GodotPublish 目标 → MegaDot --export-pack
#                   → <项目>\.godot\export\SlardarMod.pck（= 游戏同一版本引擎导出）
#   -Quick        : dotnet build → BSchneppe.StS2.PckPacker 直接拼 pck（秒级，只含 JSON/PNG）
#
# 为什么产物先落在工作区、再由本脚本复制：
#   MSBuild/dotnet 子进程在本机写不了 D:\Steam\...\mods（Access denied），
#   而 PowerShell 能写。所以 Godot 只负责在仓库内产出 pck，部署统一走 PowerShell。
#
# 为什么 build 也要 SkipCopyToMods=true：
#   csproj 里的 CopyToModsFolderOnBuild 是模板行为，同样会撞上上面的限制；
#   部署由本脚本负责，构建不应有副作用。
#
# Usage:
#   .\scripts\publish.ps1                 # 正式链（MegaDot 导出）
#   .\scripts\publish.ps1 -Quick          # 快速链（PckPacker，仅 C#/JSON/PNG 改动时够用）
#   .\scripts\publish.ps1 -NoCopy         # 只构建，不部署

[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')] [string] $Configuration = 'Debug',
    [switch] $Quick,
    [switch] $NoCopy
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

Assert-Dotnet
$csproj = Assert-Project

$outDir = Join-Path (Join-Path $ProjectDir '.godot\mono\temp\bin') $Configuration
if ($Quick) {
    Write-Host "[publish] quick chain: dotnet build + PckPacker ($Configuration)"
    & $DotnetExe build $csproj -c $Configuration -nologo -p:SkipCopyToMods=true
    if ($LASTEXITCODE -ne 0) { throw "dotnet build failed ($LASTEXITCODE)" }
    $pckSource = Join-Path $outDir "$ModId.pck"
}
else {
    Write-Host "[publish] official chain: dotnet publish + MegaDot export ($Configuration)"
    & $DotnetExe publish $csproj -c $Configuration -nologo -p:SkipCopyToMods=true
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed ($LASTEXITCODE)" }
    $pckSource = Join-Path $ProjectDir ".godot\export\$ModId.pck"
}

$artifacts = @(
    @{ Name = "$ModId.dll"; Required = $true },
    @{ Name = "$ModId.json"; Required = $true; Source = $ManifestPath },
    @{ Name = "$ModId.pdb"; Required = $false },
    @{ Name = "$ModId.pck"; Required = $true; Source = $pckSource }
)

# ── 部署 ───────────────────────────────────────────────────────────────────
New-Item -ItemType Directory -Force -Path $ModOutputDir | Out-Null

foreach ($a in $artifacts) {
    $src = if ($a.Source) { $a.Source } else { Join-Path $outDir $a.Name }
    if (Test-Path $src) {
        if (-not $NoCopy) { Copy-Item $src (Join-Path $ModOutputDir $a.Name) -Force }
        Write-Host ("  ok   {0} ({1} KB)" -f $a.Name, [math]::Round((Get-Item $src).Length / 1KB, 1))
    }
    elseif ($a.Required) {
        throw "missing artifact: $src"
    }
    else {
        Write-Host ("  skip {0} (optional)" -f $a.Name)
    }
}

Write-Host "[publish] -> $ModOutputDir"
Get-ChildItem $ModOutputDir | ForEach-Object {
    Write-Host ("  {0,-18} {1,8} KB  {2}" -f $_.Name, [math]::Round($_.Length / 1KB, 1), $_.LastWriteTime)
}

Write-Host '[publish] ok — 游戏内 Settings -> Mod Settings 检查是否标红；改动需重启游戏生效'
