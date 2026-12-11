# Download official installers for Git for Windows, Node.js LTS, VS Code
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$dir = 'C:\Workspace\SlsMod\installers'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$log = Join-Path $dir 'download.log'
function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}
Log "=== start download ==="

# Trust all certs only if a TLS-inspecting proxy is present; keep validation otherwise.

$items = @(
    @{ Name = 'Git-2.56.1.2-64-bit.exe'; Url = 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/Git-2.56.1.2-64-bit.exe'; Sha256 = '4666c08263a3d9e2b2631cc27a4b4b4fac67ce9815470b8fe10219dc09bd8b1f' },
    @{ Name = 'node-v26.15.0-x64.msi'; Url = 'https://nodejs.org/dist/v26.15.0/node-v26.15.0-x64.msi'; Sha256 = '602cbdabc96eee5791ce5240c335d93932787ce746d35a48016ac16ddd734ca4' },
    @{ Name = 'VSCodeSetup-x64-1.150.0.exe'; Url = 'https://update.code.visualstudio.com/1.150.0/win32-x64/stable'; Sha256 = $null }
)

$results = @()
foreach ($it in $items) {
    $out = Join-Path $dir $it.Name
    $ok = $false
    for ($attempt = 1; $attempt -le 3 -and -not $ok; $attempt++) {
        Log ("download {0} attempt {1}" -f $it.Name, $attempt)
        & curl.exe -L --fail --retry 2 --retry-delay 3 --connect-timeout 20 --max-time 900 --speed-time 60 --speed-limit 1024 -o $out $it.Url 2>&1 | ForEach-Object { Log "  curl: $_" }
        if ((Test-Path $out) -and (Get-Item $out).Length -gt 100000) { $ok = $true }
        else { Start-Sleep -Seconds 3 }
    }
    if (-not $ok) {
        Log ("fallback Start-BitsTransfer for {0}" -f $it.Name)
        try { Start-BitsTransfer -Source $it.Url -Destination $out -ErrorAction Stop; $ok = $true } catch { Log "  BITS failed: $($_.Exception.Message)" }
    }
    if (-not $ok) { $results += [pscustomobject]@{ Name = $it.Name; Status = 'DOWNLOAD_FAILED' }; continue }

    $size = (Get-Item $out).Length
    $hash = (Get-FileHash -Path $out -Algorithm SHA256).Hash.ToLower()
    $hashOk = if ($it.Sha256) { $hash -eq $it.Sha256 } else { 'n/a' }
    $sig = Get-AuthenticodeSignature -FilePath $out
    Log ("done {0} size={1} sha256={2} expectedMatch={3} sig={4} signer={5}" -f $it.Name, $size, $hash, $hashOk, $sig.Status, $sig.SignerCertificate.Subject)
    $results += [pscustomobject]@{ Name = $it.Name; Status = 'OK'; Size = $size; Sha256 = $hash; ShaMatch = $hashOk; SigStatus = "$($sig.Status)"; Signer = "$($sig.SignerCertificate.Subject)" }
}
$results | Format-List
Log "=== finished ==="

