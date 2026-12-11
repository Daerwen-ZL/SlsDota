# Silent install Git for Windows / Node.js LTS / VS Code and configure system PATH
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$dir = 'C:\Workspace\SlsMod\installers'
$log = Join-Path $dir 'install.log'
Set-Content -Path $log -Value '' -Encoding UTF8
function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}
function Run-Installer($exe, $argsList, $label) {
    Log "install $label : $exe $argsList"
    $p = Start-Process -FilePath $exe -ArgumentList $argsList -Wait -PassThru -WindowStyle Hidden
    Log "  exit code = $($p.ExitCode)"
    return $p.ExitCode
}

# --- Git ---
$gitExe = Join-Path $dir 'Git-2.56.1.2-64-bit.exe'
$gitArgs = '/VERYSILENT /NORESTART /NOCANCEL /SP- /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS /o:PathOption=Cmd /o:BashTerminalOption=MinTTY /o:GitFind=Ignore /o:EnableSymlinks=0 /o:DefaultBranch=main /o:CRLF=win'
$rc = Run-Installer $gitExe $gitArgs 'Git for Windows'
Log "  git.exe present: $(Test-Path 'C:\Program Files\Git\cmd\git.exe')"

# --- Node.js LTS ---
$nodeMsi = Join-Path $dir 'node-v26.15.0-x64.msi'
$nodeArgs = @('/i', "`"$nodeMsi`"", '/qn', '/norestart', '/l*v', "`"$(Join-Path $dir 'node-msi.log')`"")
$rc = Run-Installer 'msiexec.exe' $nodeArgs 'Node.js LTS'
Log "  node.exe present: $(Test-Path 'C:\Program Files\nodejs\node.exe')"
Log "  npm.cmd present: $(Test-Path 'C:\Program Files\nodejs\npm.cmd')"

# --- VS Code (system installer, all users) ---
$vsExe = Join-Path $dir 'VSCodeSetup-x64-1.150.0.exe'
$vsArgs = '/VERYSILENT /NORESTART /SP- /MERGETASKS="!runcode,addcontextmenufiles,addcontextmenufolders,associatewithfiles,addtopath"'
$rc = Run-Installer $vsExe $vsArgs 'VS Code'
Log "  Code.exe present: $(Test-Path 'C:\Program Files\Microsoft VS Code\Code.exe')"
Log "  code.cmd present: $(Test-Path 'C:\Program Files\Microsoft VS Code\bin\code.cmd')"

# --- Machine PATH ---
$regPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
$raw = (Get-ItemProperty -Path $regPath -Name Path).Path
Log "PATH(before) = $raw"
$want = @('C:\Program Files\Git\cmd', 'C:\Program Files\nodejs', 'C:\Program Files\Microsoft VS Code\bin')
$existing = $raw -split ';' | ForEach-Object { $_.Trim().TrimEnd('\') }
$added = @()
foreach ($w in $want) {
    $match = $existing | Where-Object { $_ -ieq $w.TrimEnd('\') }
    if (-not $match) { $added += $w }
}
if ($added.Count -gt 0) {
    $new = ($raw.TrimEnd(';') + ';' + ($added -join ';'))
    Set-ItemProperty -Path $regPath -Name Path -Value $new -Type ExpandString
    Log "PATH added: $($added -join '; ')"
} else {
    Log "PATH already contains all required entries"
}
$raw2 = (Get-ItemProperty -Path $regPath -Name Path).Path
Log "PATH(after) = $raw2"

# Broadcast WM_SETTINGCHANGE so Explorer / new shells pick up the change
$signature = @'
using System;
using System.Runtime.InteropServices;
public class EnvBroadcast {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
    public static void Broadcast() {
        UIntPtr r;
        SendMessageTimeout(new IntPtr(0xffff), 0x001A, UIntPtr.Zero, "Environment", 0x0002, 5000, out r);
    }
}
'@
try { Add-Type -TypeDefinition $signature -ErrorAction Stop; [EnvBroadcast]::Broadcast(); Log "WM_SETTINGCHANGE broadcast OK" } catch { Log "broadcast failed: $($_.Exception.Message)" }

# Refresh this session's PATH for immediate verification
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
Log "=== install phase done ==="

