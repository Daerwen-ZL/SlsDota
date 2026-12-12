# scripts/precommit-check.ps1 — pre-commit 门禁的 PowerShell 版本。
#
# 为什么有两份实现：
#   .githooks/pre-commit 是给「正常 shell」用的（git 通过 sh 执行，最快最省事）。
#   但沙箱环境禁止程序创建命名管道，sh.exe 会直接 fatal 退出（Win32 error 5），
#   导致 hook 无法运行。因此提供本脚本，在受限环境里手动执行同样的五项检查，
#   然后用 `git commit --no-verify` 提交。
#
# 两项检查内容完全一致，改规则时两边都要改。
#
# Usage:
#   .\scripts\precommit-check.ps1          # 检查已暂存内容
#   .\scripts\precommit-check.ps1 -Fix     # 顺便把 CRLF 提示等无害项列出来

[CmdletBinding()]
param([switch] $Quiet)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

$GitExe = 'C:\Program Files\Git\cmd\git.exe'
$errors = [System.Collections.Generic.List[string]]::new()

function Git { & $GitExe @args }

$staged = @(Git diff --cached --name-only --diff-filter=ACM)
if ($staged.Count -eq 0) {
    Write-Host '[precommit] 没有暂存文件'
    exit 0
}

# ── 1) 版权隔离 ────────────────────────────────────────────────────────────
$ip = $staged | Where-Object { $_ -like 'assets_local/*' }
if ($ip) {
    $errors.Add("assets_local/ 禁止入库（Dota2/Valve 素材或 AI 草稿）:`n  " + ($ip -join "`n  "))
}

# ── 2) 构建产物 ────────────────────────────────────────────────────────────
$bin = $staged | Where-Object { $_ -match '\.(dll|pck|exe|so|dylib|pdb|ctex)$' }
if ($bin) {
    $errors.Add("二进制产物禁止入库（由 scripts/publish.ps1 生成）:`n  " + ($bin -join "`n  "))
}

# ── 3) 单文件体积 ─────────────────────────────────────────────────────────
$limit = 20MB
foreach ($f in $staged) {
    $size = 0
    $raw = (Git cat-file -s (":{0}" -f $f)) 2>$null
    if ($raw -match '^\d+$') { $size = [int64]$raw }
    if ($size -gt $limit) {
        $errors.Add(("{0} 体积 {1} MB 超过 20 MB 上限" -f $f, [math]::Round($size / 1MB, 1)))
    }
}

# ── 4) 规格源列数 ─────────────────────────────────────────────────────────
# 注意：必须显式按 UTF-8 读。Windows PowerShell 5.1 的 Get-Content 默认按 ANSI 解码，
# 中文 UTF-8 字节会被错误配对，连行内的英文逗号都可能被吞掉，导致列数误报。
$utf8 = New-Object System.Text.UTF8Encoding($false)
foreach ($f in ($staged | Where-Object { $_ -like 'design/*.csv' })) {
    $full = Join-Path $RepoRoot $f
    if (-not (Test-Path $full)) { continue }
    $text = [System.IO.File]::ReadAllText($full, $utf8)
    $lines = $text -split "`r?`n"
    if ($lines.Count -eq 0) { continue }
    $want = ($lines[0] -split ',').Count
    for ($i = 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $got = ($line -split ',').Count
        if ($got -ne $want) {
            $errors.Add(("{0}:{1} 列数 {2} != 表头 {3}（字段内请用中文分号）" -f $f, ($i + 1), $got, $want))
        }
    }
}

# ── 5) 合规红线 ───────────────────────────────────────────────────────────
$forbidden = 'Assembly\.LoadFrom|Assembly\.Load\s*\(|LoadResourcePack|DynamicMethod|DllImport|NativeLibrary|Process\.Start|ProcessStartInfo'
foreach ($f in ($staged | Where-Object { $_ -like '*.cs' })) {
    $content = (Git show (":{0}" -f $f)) -join "`n"
    $hits = $content -split "`n" | Select-String -Pattern $forbidden
    if ($hits) {
        $errors.Add(("{0} 触碰审核红线:`n  {1}" -f $f, (($hits | Select-Object -First 5) -join "`n  ")))
    }
}

# ── 6) PowerShell 脚本必须是 UTF-8 with BOM ───────────────────────────────
# 本机只有 PS 5.1：BOM-less 的 .ps1 会按 ANSI 解码，中文注释/字符串里的字节可能
# 把后面的语句"吃掉"，表现为脚本什么都没跑却报一个空错误码。这个坑踩过，拦住它。
foreach ($f in ($staged | Where-Object { $_ -match '\.(ps1|psm1)$' })) {
    $full = Join-Path $RepoRoot $f
    if (-not (Test-Path $full)) { continue }
    $bytes = [System.IO.File]::ReadAllBytes($full)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    if (-not $hasBom) {
        $errors.Add(("{0} 缺少 UTF-8 BOM（PS 5.1 会按 ANSI 解码）→ 跑 scripts\to-utf8bom.ps1" -f $f))
    }
}

# ── 6) 文档一致性（仅当有 .md 变更时）─────────────────────────────────────
# SDD 要求文档与实现一致；拆分/改名后最容易出现死链，这里用 check-docs.ps1 兜住。
$mdChanged = $staged | Where-Object { $_ -like '*.md' }
if ($mdChanged) {
    $docOut = & (Join-Path $PSScriptRoot 'check-docs.ps1') 2>&1
    if ($LASTEXITCODE -ne 0) {
        $errors.Add("文档门禁未通过:`n  " + (($docOut | Select-Object -Last 12) -join "`n  "))
    }
}

# ── 结果 ───────────────────────────────────────────────────────────────────
if ($errors.Count -gt 0) {
    Write-Host ''
    Write-Host '──── pre-commit 失败 ────' -ForegroundColor Red
    $errors | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    exit 1
}

if (-not $Quiet) { Write-Host "[precommit] ok ($($staged.Count) files)" }
exit 0
