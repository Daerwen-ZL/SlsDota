# scripts/check-docs.ps1 -- 文档门禁：相对链接可达 + 必需文档存在。
#
# 为什么需要：文档拆分/改名后最容易出现死链，而 SDD 要求"文档与实现一致"，
# 死链会让读者（和 AI）拿到错误路径。本脚本把这件事变成可执行检查。
#
# Usage:
#   .\scripts\check-docs.ps1
#   .\scripts\check-docs.ps1 -Verbose
#
# 退出码：0 全部通过；1 有死链或缺文档。

[CmdletBinding()]
param(
    [string[]] $RequiredDocs = @(
        'README.md'
        'AGENTS.md'
        'CHANGELOG.md'
        'docs/plan/devPlan.md'
        'docs/design/README.md'
        'docs/design/mechanics.md'
        'docs/design/text-and-l10n.md'
        'docs/00-facts.md'
        'docs/runbook.md'
        'docs/git-workflow.md'
        'docs/compat-matrix.md'
        'kb/README.md'
    )
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

$problems = New-Object System.Collections.Generic.List[string]

# ── 1) 必需文档 ─────────────────────────────────────────────────────────────
foreach ($rel in $RequiredDocs) {
    $full = Join-Path $RepoRoot $rel
    if (-not (Test-Path $full)) { $problems.Add("缺少必需文档: $rel") }
}

# ── 2) 相对链接可达 ─────────────────────────────────────────────────────────
$mdFiles = Get-ChildItem $RepoRoot -Recurse -Filter *.md -File |
    Where-Object { $_.FullName -notmatch '\\\.git\\|\\\.tools\\|\\installers\\|\\node_modules\\' }

$linkRegex = '\[[^\]]*\]\(\s*<?([^)>\s]+)>?\s*\)'
$checked = 0

foreach ($f in $mdFiles) {
    $text = [System.IO.File]::ReadAllText($f.FullName, $utf8)
    foreach ($m in [regex]::Matches($text, $linkRegex)) {
        $target = $m.Groups[1].Value.Trim()
        if ($target -match '^(https?:|mailto:|#)') { continue }
        $path = ($target -split '#')[0]
        if ([string]::IsNullOrWhiteSpace($path)) { continue }
        $path = [uri]::UnescapeDataString($path)

        $resolved = if ($path.StartsWith('/')) {
            Join-Path $RepoRoot $path.TrimStart('/')
        }
        else {
            Join-Path $f.DirectoryName $path
        }
        $checked++
        if (-not (Test-Path $resolved)) {
            $rel = $f.FullName.Replace($RepoRoot + '\', '')
            $problems.Add(("死链: {0} -> {1}" -f $rel, $target))
        }
    }
}

# ── 3) 结论 ─────────────────────────────────────────────────────────────────
Write-Host ("[check-docs] 扫描 {0} 个 md，检查 {1} 条相对链接，必需文档 {2} 个" -f $mdFiles.Count, $checked, $RequiredDocs.Count)

if ($problems.Count -gt 0) {
    Write-Host ''
    foreach ($p in $problems) { Write-Host "  $p" -ForegroundColor Red }
    Write-Host ''
    Write-Host "[check-docs] 失败：$($problems.Count) 个问题" -ForegroundColor Red
    exit 1
}

Write-Host '[check-docs] ok'
exit 0
