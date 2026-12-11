# scripts/publish.ps1 — 构建 + 打包 pck + 部署到游戏 mods 目录。
#
# 链路：
#   1) dotnet build            —— 产出 SlardarMod.dll；PckPacker 顺带产出 SlardarMod.pck
#   2) 用 PowerShell 复制      —— 把 json / dll / pdb / pck 放进 <游戏>\mods\SlardarMod\
#
# 为什么不用模板自带的 build 时复制、也不用 Godot 导出：
#   * MSBuild 的 Copy 任务在本机受限环境下被拒绝，而 PowerShell 复制正常；
#   * MegaDot 下载被限速到 ~12 KB/s（551 MB 需十余小时），
#     而本 mod 的 pck 只含 JSON/PNG，用 BSchneppe.StS2.PckPacker 在构建时直接生成即可。
#   详见 docs/00-facts.md。
#
# 改了文本/图片必须走本脚本（或至少重建），只 build 不会让游戏看到变化。

[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')] [string] $Configuration = 'Debug',
    [switch] $NoCopy
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

Assert-Dotnet
$csproj = Assert-Project

# ── 1) 构建（含 PckPacker 打包）────────────────────────────────────────────
Write-Host "[publish] build ($Configuration)"
& $DotnetExe build $csproj -c $Configuration -nologo -p:SkipCopyToMods=true
if ($LASTEXITCODE -ne 0) { throw "dotnet build failed ($LASTEXITCODE)" }

$outDir = Join-Path (Join-Path $ProjectDir '.godot\mono\temp\bin') $Configuration
$artifacts = @(
    @{ Name = "$ModId.dll"; Required = $true },
    @{ Name = "$ModId.json"; Required = $true; Source = $ManifestPath },
    @{ Name = "$ModId.pdb"; Required = $false },
    @{ Name = "$ModId.pck"; Required = $true }
)

# ── 2) 部署 ───────────────────────────────────────────────────────────────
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
Get-ChildItem $ModOutputDir |
    Select-Object Name, @{ n = 'KB'; e = { [math]::Round($_.Length / 1KB, 1) } }, LastWriteTime |
    Format-Table -AutoSize

Write-Host '[publish] ok — 游戏内 Settings -> Mod Settings 检查是否标红；改动需重启游戏生效'
