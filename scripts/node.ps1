# scripts/node.ps1 -- Node.js wrapper used for all downloads.
#
# Why: the sandboxed shell cannot use Windows Schannel TLS (curl / PowerShell /
# git fail with SEC_E_NO_CREDENTIALS), but Node has its own TLS stack with full
# egress. Every download in this repo goes through scripts/fetch.mjs run by Node.
#
# Two Windows PowerShell 5.1 hazards handled here:
#   1) native stderr is promoted to a terminating error under
#      ErrorActionPreference=Stop  ->  we redirect stderr to a FILE, never the
#      error stream, and only surface it when the exit code is non-zero.
#   2) BOM-less .ps1 is decoded as ANSI (corrupts non-ASCII)  ->  this file is
#      deliberately ASCII-only; Chinese docs live in docs/*.md.
#
# Dot-source for helpers:
#   . .\scripts\node.ps1
#   Get-Url https://api.nuget.org/v3/index.json .tools\f.json
#
# Or call directly:
#   .\scripts\node.ps1 scripts\fetch.mjs <url> <outfile>

$script:NodeExe = $(
    $candidates = @(
        'C:\Program Files\nodejs\node.exe'                                                            # system install (preferred)
        'C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\node\bin\node.exe'  # DSH bundled runtime
    )
    ($candidates | Where-Object { Test-Path $_ } | Select-Object -First 1)
)
$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:FetchScript = Join-Path $script:RepoRoot 'scripts\fetch.mjs'

function Assert-Node {
    if (-not $script:NodeExe -or -not (Test-Path $script:NodeExe)) {
        throw 'no usable node.exe found (looked in C:\Program Files\nodejs and the DSH runtime).'
    }
}

function Invoke-Fetch {
    <#
      Runs scripts/fetch.mjs with retries. Returns stdout lines as an array.
      Throws with the captured stderr when every attempt fails.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Url,
        [string] $OutFile,
        [string] $Mode,
        [int] $Attempts = 5
    )

    Assert-Node
    $tmpDir = [System.IO.Path]::GetTempPath()
    $stamp = [guid]::NewGuid().ToString('N')
    $errFile = Join-Path $tmpDir ("fetch-{0}.err" -f $stamp)
    $outFile = Join-Path $tmpDir ("fetch-{0}.out" -f $stamp)
    $lastErr = ''

    for ($i = 1; $i -le $Attempts; $i++) {
        $nodeArgs = @($script:FetchScript, $Url)
        if ($OutFile) { $nodeArgs += $OutFile }
        if ($Mode) { $nodeArgs += $Mode }

        # Quote any argument containing whitespace; Start-Process joins the
        # array with spaces without quoting on its own.
        $argList = @($nodeArgs | ForEach-Object {
                if ($_ -match '\s') { '"{0}"' -f $_ } else { $_ }
            })

        # Start-Process with file redirection keeps everything out of
        # PowerShell's error stream, which PS 5.1 would otherwise turn into a
        # terminating NativeCommandError under ErrorActionPreference=Stop.
        $proc = Start-Process -FilePath $script:NodeExe -ArgumentList $argList `
            -NoNewWindow -Wait -PassThru `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        $code = $proc.ExitCode

        if ($code -eq 0) {
            $out = @(if (Test-Path $outFile) { Get-Content $outFile -Encoding UTF8 })
            Remove-Item $errFile, $outFile -ErrorAction SilentlyContinue
            return $out
        }

        if (Test-Path $errFile) { $lastErr = (Get-Content $errFile -Raw -Encoding UTF8) }
        if ($i -lt $Attempts) {
            $wait = [Math]::Min(15, [Math]::Pow(2, $i - 1))
            Write-Verbose ("fetch attempt {0}/{1} failed, retrying in {2}s" -f $i, $Attempts, $wait)
            Start-Sleep -Seconds $wait
        }
    }

    Remove-Item $errFile, $outFile -ErrorAction SilentlyContinue
    throw ("fetch failed after {0} attempts: {1}`n{2}" -f $Attempts, $Url, $lastErr.Trim())
}

function Get-Url {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Url,
        [Parameter(Mandatory)] [string] $OutFile,
        [int] $Attempts = 5
    )

    $null = Invoke-Fetch -Url $Url -OutFile $OutFile -Attempts $Attempts
    return $OutFile
}

function Get-UrlText {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Url,
        [int] $Attempts = 5
    )

    $out = Invoke-Fetch -Url $Url -Attempts $Attempts
    return ($out | Where-Object { $null -ne $_ }) -join "`n"
}

function Test-UrlStatus {
    <# Returns the HTTP status code (int), or 0 on transport failure. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Url,
        [int] $Attempts = 3
    )

    try {
        $out = (Invoke-Fetch -Url $Url -Mode '--status' -Attempts $Attempts) -join ' '
        if ($out -match 'STATUS (\d+)') { return [int]$Matches[1] }
    }
    catch {
        Write-Verbose $_.Exception.Message
    }
    return 0
}

if ($MyInvocation.InvocationName -ne '.') {
    if ($args.Count -gt 0) {
        Assert-Node
        & $script:NodeExe @args
        exit $LASTEXITCODE
    }
}
