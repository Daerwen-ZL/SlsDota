# Download official installers via fast mirrors, verifying vendor-published SHA256
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$dir = 'C:\Workspace\SlsMod\installers'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$log = Join-Path $dir 'download2.log'
Set-Content -Path $log -Value '' -Encoding UTF8
function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}
Log "=== start download (mirrors + checksum) ==="

$items = @(
    @{ Name = 'Git-2.56.1.2-64-bit.exe'
       Url  = 'https://mirrors.tuna.tsinghua.edu.cn/github-release/git-for-windows/git/LatestRelease/Git-2.56.1.2-64-bit.exe'
       Alt  = 'https://mirrors.aliyun.com/github-release/git-for-windows/git/LatestRelease/Git-2.56.1.2-64-bit.exe'
       Sha256 = '4666c08263a3d9e2b2631cc27a4b4b4fac67ce9815470b8fe10219dc09bd8b1f'
       Size = 75244576
       Signer = 'Git for Windows|Johannes Schindelin|Open Source Developer' }
    @{ Name = 'node-v26.15.0-x64.msi'
       Url  = 'https://registry.npmmirror.com/-/binary/node/v26.15.0/node-v26.15.0-x64.msi'
       Alt  = 'https://nodejs.org/dist/v26.15.0/node-v26.15.0-x64.msi'
       Sha256 = '602cbdabc96eee5791ce5240c335d93932787ce746d35a48016ac16ddd734ca4'
       Size = 0
       Signer = 'Node.js|OpenJS|Microsoft' }
    @{ Name = 'VSCodeSetup-x64-1.150.0.exe'
       Url  = 'https://update.code.visualstudio.com/1.150.0/win32-x64/stable'
       Alt  = 'https://vscode.download.prss.microsoft.com/dbazure/download/stable/1.150.0/win32-x64/stable/VSCodeSetup-x64-1.150.0.exe'
       Sha256 = $null
       Size = 0
       Signer = 'Microsoft Corporation' }
)

$results = @()
foreach ($it in $items) {
    $out = Join-Path $dir $it.Name
    Remove-Item $out -Force -ErrorAction SilentlyContinue
    $ok = $false
    foreach ($url in @($it.Url, $it.Alt)) {
        if (-not $url -or $ok) { continue }
        for ($attempt = 1; $attempt -le 2 -and -not $ok; $attempt++) {
            Log ("GET {0} (attempt {1})" -f $url, $attempt)
            & curl.exe -L --fail --retry 2 --retry-delay 2 --connect-timeout 20 --max-time 1800 -o $out $url 2>&1 | Out-Null
            if ((Test-Path $out) -and (Get-Item $out).Length -gt 500000) {
                $ok = $true
                Log ("  saved {0} bytes" -f (Get-Item $out).Length)
            } else { Start-Sleep -Seconds 2 }
        }
        if (-not $ok) { Log "  failed, trying fallback" }
    }
    if (-not $ok) { $results += [pscustomobject]@{ Name = $it.Name; Status = 'DOWNLOAD_FAILED' }; continue }

    $size = (Get-Item $out).Length
    $hash = (Get-FileHash -Path $out -Algorithm SHA256).Hash.ToLower()
    $hashOk = if ($it.Sha256) { $hash -eq $it.Sha256 } else { 'n/a' }
    $sig = Get-AuthenticodeSignature -FilePath $out
    Log ("{0}: size={1} sha256={2} shaMatch={3} sig={4}" -f $it.Name, $size, $hash, $hashOk, $sig.Status)
    Log ("  signer: {0}" -f $sig.SignerCertificate.Subject)
    $verdict = 'OK'
    if ($it.Sha256 -and -not $hashOk) { $verdict = 'SHA256_MISMATCH' }
    if ($sig.Status -ne 'Valid') { $verdict = 'SIG_INVALID' }
    $results += [pscustomobject]@{ Name = $it.Name; Status = $verdict; Size = $size; Sha256 = $hash; ShaMatch = $hashOk; Sig = "$($sig.Status)"; Signer = "$($sig.SignerCertificate.Subject)" }
}
$results | Format-List
Log "=== finished ==="

