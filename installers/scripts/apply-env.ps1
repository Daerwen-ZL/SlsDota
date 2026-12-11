# Apply A (PowerShell ExecutionPolicy) + B (Git unix tools on PATH)
$ErrorActionPreference = 'Continue'
$log = 'C:\Workspace\SlsMod\installers\logs\env-setup.log'
Set-Content -Path $log -Value '' -Encoding UTF8
function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}

# ---------- B: machine PATH ----------
$regPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
$raw = (Get-ItemProperty -Path $regPath -Name Path).Path
Log "PATH before: $raw"

$want = @('C:\Program Files\Git\bin', 'C:\Program Files\Git\usr\bin')
$existing = $raw -split ';' | ForEach-Object { $_.Trim().TrimEnd('\') } | Where-Object { $_ }
$added = @()
foreach ($w in $want) {
    if (-not ($existing | Where-Object { $_ -ieq $w.TrimEnd('\') })) { $added += $w }
}
if ($added.Count -gt 0) {
    # append at the END so C:\WINDOWS\system32 keeps priority for find/sort/timeout
    $new = ($raw.TrimEnd(';') + ';' + ($added -join ';'))
    Set-ItemProperty -Path $regPath -Name Path -Value $new -Type ExpandString
    Log "PATH appended (end): $($added -join '; ')"
} else {
    Log "PATH already contains Git bin/usr\bin"
}
Log "PATH after : $((Get-ItemProperty -Path $regPath -Name Path).Path)"

# ---------- A: execution policy ----------
Log "ExecutionPolicy before: $((Get-ExecutionPolicy -List | Out-String).Trim())"
Set-ExecutionPolicy -Scope LocalMachine -ExecutionPolicy RemoteSigned -Force
Log "ExecutionPolicy LocalMachine now: $(Get-ExecutionPolicy -Scope LocalMachine)"

# ---------- broadcast ----------
$sig = @'
using System;
using System.Runtime.InteropServices;
public class EnvBroadcast2 {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
    public static void Broadcast() { UIntPtr r; SendMessageTimeout(new IntPtr(0xffff), 0x001A, UIntPtr.Zero, "Environment", 0x0002, 5000, out r); }
}
'@
try { Add-Type -TypeDefinition $sig -ErrorAction Stop; [EnvBroadcast2]::Broadcast(); Log "WM_SETTINGCHANGE broadcast OK" } catch { Log "broadcast failed: $($_.Exception.Message)" }
Log "=== done ==="
