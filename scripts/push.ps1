# scripts/push.ps1 -- 带退避重试的推送。
#
# 为什么需要：本机到 GitHub 的连接时通时断，push 常在第 N 次才成功。
# 这个脚本把"反复重试 + 读取结果 + 明确失败"固化下来，收尾一条命令即可。
#
# 用法：
#   .\scripts\push.ps1                 # origin/main，最多 12 次
#   .\scripts\push.ps1 -DryRun         # 只报告将要做什么，不推送
#   .\scripts\push.ps1 -Attempts 20 -WaitSeconds 45
#   .\scripts\push.ps1 -NoTags         # 不推送标签
#
# 退出码：0 成功（含"已同步，无需推送"）；1 重试耗尽；2 参数/环境错误。

[CmdletBinding()]
param(
    [string] $Remote = 'origin',
    [string] $Branch = 'main',
    [switch] $NoTags,
    [int] $Attempts = 12,
    [int] $WaitSeconds = 30,
    [int] $TimeoutSeconds = 45,
    [switch] $DryRun
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_env.ps1')

if ($Attempts -lt 1) { Write-Host '[push] -Attempts 必须 >= 1' -ForegroundColor Red; exit 2 }
if (-not (Test-Path $GitExe)) { Write-Host "[push] git 不存在: $GitExe" -ForegroundColor Red; exit 2 }

function Git { param([Parameter(ValueFromRemainingArguments)] [string[]] $Args) & $GitExe @Args }

# ── 前置检查 ───────────────────────────────────────────────────────────────
Push-Location $RepoRoot
try {
    $remotes = @(Git remote)
    if ($remotes -notcontains $Remote) { Write-Host "[push] 未配置远端: $Remote" -ForegroundColor Red; exit 2 }

    $ahead = [int]((Git rev-list --count "$Remote/$Branch..$Branch") -join '').Trim()
    $from = ((Git rev-parse --short "$Remote/$Branch") -join '').Trim()
    $to = ((Git rev-parse --short $Branch) -join '').Trim()
    $tagArgs = if ($NoTags) { @() } else { @('--tags') }

    Write-Host ("[push] {0}/{1}: 本地领先 {2} 个提交（{3} → {4}）{5}" -f $Remote, $Branch, $ahead, $from, $to,
        $(if ($NoTags) { '，不推标签' } else { '，含标签' }))

    if ($DryRun) {
        Write-Host ("[push] -DryRun：将执行 git push --porcelain {0} {1} {2}" -f $Remote, $Branch, ($tagArgs -join ' '))
        exit 0
    }

    if ($ahead -eq 0) {
        Write-Host '[push] 已同步，无需推送'
        exit 0
    }

    # ── 重试循环 ───────────────────────────────────────────────────────────
    $outFile = Join-Path $env:TEMP 'dsh-push.out'
    $errFile = Join-Path $env:TEMP 'dsh-push.err'

    for ($i = 1; $i -le $Attempts; $i++) {
        Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue

        $args = @('push', '--porcelain', $Remote, $Branch) + $tagArgs
        $p = Start-Process -FilePath $GitExe -ArgumentList $args -NoNewWindow -PassThru `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        $null = $p | Wait-Process -Timeout $TimeoutSeconds -ErrorAction SilentlyContinue

        if (-not $p.HasExited) {
            $p | Stop-Process -Force
            $msg = "第 $i 次：超时（${TimeoutSeconds}s）"
        }
        elseif ($p.ExitCode -eq 0) {
            $porcelain = Get-Content $outFile -Raw -ErrorAction SilentlyContinue
            Write-Host ("[push] 成功（第 {0} 次，{1} → {2}）" -f $i, $from, $to)
            if ($porcelain) { Write-Host $porcelain.Trim() }
            exit 0
        }
        else {
            $line = ((Get-Content $errFile -Raw -ErrorAction SilentlyContinue) -split "`r?`n" | Where-Object { $_ } | Select-Object -First 1)
            $msg = "第 $i 次：$line"
        }

        Write-Warning $msg
        if ($i -lt $Attempts) { Start-Sleep -Seconds $WaitSeconds }
    }

    Write-Host ("[push] 失败：{0} 次尝试均未成功（最后一次：{1}）。检查网络后重跑本脚本。" -f $Attempts, $msg) -ForegroundColor Red
    exit 1
}
finally {
    Pop-Location
}
