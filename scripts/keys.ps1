# scripts/keys.ps1 -- send keystrokes to the Slay the Spire 2 window.
#
# Companion to click.ps1. Used to drive the dev console (~ for the console hotkey),
# dismiss dialogs, and exercise keyboard navigation when synthetic mouse input is
# ignored by the engine.
#
# Usage:
#   .\scripts\keys.ps1 -Keys 'OEM_3'                 # `~` / backtick
#   .\scripts\keys.ps1 -Keys 'F1'
#   .\scripts\keys.ps1 -Keys 'A,B,C' -DelayMs 120
#   .\scripts\keys.ps1 -Text 'card TridentThrust'    # types text then Enter
#
# Key names: A-Z, 0-9, OEM_3 (` ~), ENTER, ESC, SPACE, TAB, UP, DOWN, LEFT, RIGHT,
# F1-F12, and SHIFT/CTRL/ALT as modifiers via -Modifiers.

[CmdletBinding(DefaultParameterSetName = 'Keys')]
param(
    [Parameter(ParameterSetName = 'Keys', Mandatory)] [string[]] $Keys,
    [Parameter(ParameterSetName = 'Text', Mandatory)] [string] $Text,
    [string[]] $Modifiers = @(),
    [int] $DelayMs = 90,
    [switch] $NoFocus,
    [string] $ProcessName = 'SlayTheSpire2'
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

if (-not ('Dsh.Kbd' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
namespace Dsh {
    [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT {
        public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo;
    }
    [StructLayout(LayoutKind.Sequential)] public struct INPUTK {
        public uint type; public KEYBDINPUT ki;
    }
    public static class Kbd {
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll", SetLastError = true)]
        public static extern uint SendInput(uint nInputs, INPUTK[] pInputs, int cbSize);

        public const uint INPUT_KEYBOARD = 1;
        public const uint KEYEVENTF_KEYUP = 0x0002;
        public const uint KEYEVENTF_UNICODE = 0x0004;
        public const int SW_RESTORE = 9;

        public static void Key(ushort vk, bool up) {
            var inp = new INPUTK[1];
            inp[0].type = INPUT_KEYBOARD;
            inp[0].ki.wVk = vk;
            inp[0].ki.dwFlags = up ? KEYEVENTF_KEYUP : 0;
            SendInput(1, inp, Marshal.SizeOf(typeof(INPUTK)));
        }

        public static void Unicode(char c) {
            var down = new INPUTK[1];
            down[0].type = INPUT_KEYBOARD;
            down[0].ki.wVk = 0;
            down[0].ki.wScan = c;
            down[0].ki.dwFlags = KEYEVENTF_UNICODE;
            var up = new INPUTK[1];
            up[0].type = INPUT_KEYBOARD;
            up[0].ki.wVk = 0;
            up[0].ki.wScan = c;
            up[0].ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
            SendInput(1, down, Marshal.SizeOf(typeof(INPUTK)));
            SendInput(1, up, Marshal.SizeOf(typeof(INPUTK)));
        }
    }
}
'@
}

# --- key name -> virtual key code ---
$VK = @{
    'BACKSPACE' = 0x08; 'TAB' = 0x09; 'ENTER' = 0x0D; 'SHIFT' = 0x10; 'CTRL' = 0x11; 'ALT' = 0x12
    'ESC' = 0x1B; 'ESCAPE' = 0x1B; 'SPACE' = 0x20; 'PAGEUP' = 0x21; 'PAGEDOWN' = 0x22
    'LEFT' = 0x25; 'UP' = 0x26; 'RIGHT' = 0x27; 'DOWN' = 0x28
    'OEM_3' = 0xC0; 'OEM_1' = 0xBA; 'OEM_2' = 0xBF; 'OEM_MINUS' = 0xBD; 'OEM_PLUS' = 0xBB
}
foreach ($c in [char[]]('ABCDEFGHIJKLMNOPQRSTUVWXYZ')) { $VK[$c] = [int][char]$c }
foreach ($d in 0..9) { $VK["$d"] = 0x30 + $d }
foreach ($i in 1..12) { $VK["F$i"] = 0x6F + $i }

function Resolve-Vk([string] $name) {
    $k = $name.Trim().ToUpperInvariant()
    if ($VK.ContainsKey($k)) { return [int]$VK[$k] }
    throw "unknown key name: $name"
}

$proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $proc) { throw "no $ProcessName window found (is the game running?)" }
$h = $proc.MainWindowHandle

if ([Dsh.Kbd]::IsIconic($h)) {
    [void][Dsh.Kbd]::ShowWindow($h, [Dsh.Kbd]::SW_RESTORE)
    Start-Sleep -Milliseconds 700
}

if (-not $NoFocus) {
    [void][Dsh.Kbd]::SetForegroundWindow($h)
    Start-Sleep -Milliseconds 350
    if ([Dsh.Kbd]::GetForegroundWindow() -ne $h) {
        Write-Warning 'game is not the foreground window; keystrokes may go elsewhere'
    }
}

$modVks = @($Modifiers | ForEach-Object { Resolve-Vk $_ })

if ($PSCmdlet.ParameterSetName -eq 'Text') {
    foreach ($ch in $Text.ToCharArray()) {
        [Dsh.Kbd]::Unicode($ch)
        Start-Sleep -Milliseconds $DelayMs
    }
    [Dsh.Kbd]::Key(0x0D, $false); Start-Sleep -Milliseconds 30; [Dsh.Kbd]::Key(0x0D, $true)
    Write-Host "typed: $Text"
    return
}

foreach ($k in $Keys) {
    $vk = Resolve-Vk $k
    foreach ($m in $modVks) { [Dsh.Kbd]::Key([uint16]$m, $false) }
    Start-Sleep -Milliseconds 30
    [Dsh.Kbd]::Key([uint16]$vk, $false)
    Start-Sleep -Milliseconds 40
    [Dsh.Kbd]::Key([uint16]$vk, $true)
    foreach ($m in ($modVks | Sort-Object -Descending)) { [Dsh.Kbd]::Key([uint16]$m, $true) }
    Start-Sleep -Milliseconds $DelayMs
}

Write-Host ("sent: {0}{1}" -f (($Modifiers -join '+') + $(if ($Modifiers) { '+' } else { '' })), ($Keys -join ','))
