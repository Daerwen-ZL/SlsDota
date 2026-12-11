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
else {
    # pck 内容门禁：正式链（MegaDot 导出）必须排除 C# 源码，否则等于把实现打包公开。
    # 用 GDRE 直接读 pck 文件清单；没装 GDRE 时只告警，不阻塞。
    $gdre = Join-Path $ToolsRoot 'GDRE\gdre_tools.exe'
    if (Test-Path $gdre) {
        $savedAppData = $env:APPDATA
        $env:APPDATA = Join-Path $ToolsRoot 'tmp\gdre-appdata'
        New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
        $list = @(cmd /c "`"$gdre`" --headless --list-files=`"$pck`" 2>&1")
        $env:APPDATA = $savedAppData
        $files = @($list | Where-Object { $_ -match 'res://' })
        $cs = @($files | Where-Object { $_ -match '\.cs$' })
        if ($cs.Count -gt 0) {
            $cs | Select-Object -First 5 | ForEach-Object { Write-Host "  pck 内含源码: $_" -ForegroundColor Red }
            throw "pck 里含 $($cs.Count) 个 .cs 文件——正式链必须排除源码（检查 export_presets.cfg 的 exclude_filter）"
        }
        Write-Host ("[verify] pck: {0} files, 0 .cs" -f $files.Count)
    }
    else {
        Write-Warning 'GDRE 未安装，跳过 pck 内容检查（run scripts\setup-gdre.ps1）'
    }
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

# 已知引擎级噪声：与本 mod 无关，且每次启动都会出现。若不过滤，门禁永远为红，
# 久而久之就会被忽略——那比没有门禁更糟。新增噪声请附上"为什么无害"的注释。
$noisePatterns = @(
    'Sentry'                                   # 崩溃上报初始化
    'Shader|shader'                            # 关闭时的 shader 泄漏统计
    'FMOD'                                     # 音频事件参数缺失
    'vulkan|D3D12|Vulkan'                      # 渲染后端提示
    'Invalid Task ID'                          # Godot 任务系统噪声，无 mod 时同样出现
    'ObjectDB instances leaked|still in use at exit'   # 退出时的资源统计
    'RID allocations|were never freed|RIDs of type'    # 退出时的 RID 统计
    'TextServerAdvanced'                       # 字体对象退出统计
)

$bad = $tail | Select-String -Pattern 'ERROR|Unhandled exception|System\.\w+Exception' |
    Where-Object {
        $line = $_.Line
        -not ($noisePatterns | Where-Object { $line -match $_ })
    }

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
