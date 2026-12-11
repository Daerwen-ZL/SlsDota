# scripts/gen-placeholders.ps1 — 按 design/art-manifest.csv 生成中性占位图。
#
# 占位图是仓库的一部分（可提交）：它保证"干净克隆 → 可构建"，同时不引入任何 IP 素材。
# 真实美术放 assets_local/，由 publish.ps1 -OverrideArt 覆盖。

[CmdletBinding()]
param([switch] $Force)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

$python = Get-PythonExe
$script = Join-Path $PSScriptRoot 'gen_placeholders.py'

$args = @($script, $RepoRoot)
if ($Force) { $args += '--force' }

Write-Host "[placeholders] python $script"
& $python @args
if ($LASTEXITCODE -ne 0) { throw "placeholder generation failed ($LASTEXITCODE)" }
Write-Host '[placeholders] ok'
