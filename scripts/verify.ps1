# scripts/verify.ps1 — 发布 + 扫日志。AI 每次闭环都要跑这个。
#
# 判定标准：dotnet build 成功、产物写入 mods 目录、godot.log 末尾没有
# ERROR / Exception / 与本 mod 相关的红色报错。
#
# 注意：本脚本不能替你完成"游戏内实际打出一张牌"，那一步仍需人工/自动化在游戏里做。

[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')] [string] $Configuration = 'Debug',
    [int] $LogTailLines = 400,
    [switch] $SkipPublish
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

if (-not $SkipPublish) {
    & (Join-Path $PSScriptRoot 'publish.ps1') -Configuration $Configuration
    if ($LASTEXITCODE -ne 0) { throw 'publish failed' }
}

# ── 产物检查 ───────────────────────────────────────────────────────────────
$expected = @(
    (Join-Path $ModOutputDir "$ModId.json"),
    (Join-Path $ModOutputDir "$ModId.dll")
)
$missing = $expected | Where-Object { -not (Test-Path $_) }
if ($missing) {
    $missing | ForEach-Object { Write-Host "  MISSING: $_" -ForegroundColor Red }
    throw 'published artifacts incomplete'
}
$pck = Join-Path $ModOutputDir "$ModId.pck"
if (-not (Test-Path $pck)) {
    Write-Warning "no pck yet (pure-code iteration is fine; text/images need one)"
}

# ── 日志检查 ───────────────────────────────────────────────────────────────
if (-not (Test-Path $GameLog)) {
    Write-Warning "game log not found: $GameLog"
    Write-Warning '先启动一次游戏，让日志生成后可复查。'
    exit 0
}

$logTime = (Get-Item $GameLog).LastWriteTime
Write-Host "[verify] log: $GameLog (last write $logTime)"

$tail = Get-Content $GameLog -Tail $LogTailLines
$bad = $tail | Select-String -Pattern 'ERROR|Unhandled exception|System\.\w+Exception' |
    Where-Object { $_.Line -notmatch 'Sentry|Shader|FMOD|vulkan|D3D12' }

if ($bad) {
    Write-Host ''
    Write-Host '──── 日志中的异常行 ────' -ForegroundColor Yellow
    $bad | Select-Object -First 25 | ForEach-Object { Write-Host $_.Line }
    Write-Host ''
    Write-Host '提示：若这些行早于本次运行（启动前就在），需要重启游戏后再看。' -ForegroundColor Yellow
    exit 1
}

# 本 mod 是否被加载
$loaded = Select-String -Path $GameLog -Pattern "SlardarMod" -SimpleMatch |
    Select-Object -Last 3
if ($loaded) {
    Write-Host '[verify] mod 出现在日志中：'
    $loaded | ForEach-Object { Write-Host "  $($_.Line)" }
}
else {
    Write-Warning 'mod 名未出现在日志中——确认游戏已启动且 mod 已启用（Settings → Mod Settings）。'
}

Write-Host '[verify] ok（仍需在游戏内实测）'
