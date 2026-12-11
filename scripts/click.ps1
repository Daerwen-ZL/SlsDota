# scripts/click.ps1 -- click inside the Slay the Spire 2 window.
#
# Why: verifying this mod means navigating real UI (character select, dev console,
# card rewards). Screenshots tell us where things are; this clicks them.
#
# Uses SendInput with absolute normalized coordinates (more reliable than the
# legacy mouse_event, which some engines ignore), verifies the game is actually
# the foreground window, and restores the window first if minimized.
#
# Coordinates are WINDOW-RELATIVE pixels (same space as screenshot.ps1 output),
# or pass -FractionX/-FractionY to stay resolution independent.
#
# Usage:
#   .\scripts\click.ps1 -FractionX 0.478 -FractionY 0.681
#   .\scripts\click.ps1 -X 1231 -Y 964
#   .\scripts\click.ps1 -FractionX 0.5 -FractionY 0.5 -DoubleClick

[CmdletBinding(DefaultParameterSetName = 'Fraction')]
param(
    [Parameter(ParameterSetName = 'Pixels', Mandatory)] [int] $X,
    [Parameter(ParameterSetName = 'Pixels', Mandatory)] [int] $Y,

    [Parameter(ParameterSetName = 'Fraction', Mandatory)] [double] $FractionX,
    [Parameter(ParameterSetName = 'Fraction', Mandatory)] [double] $FractionY,

    [switch] $DoubleClick,
    [switch] $NoFocus,
    [string] $ProcessName = 'SlayTheSpire2'
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

if (-not ('Dsh.Input' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
namespace Dsh {
    public struct RECT3 { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT {
        public int dx; public int dy; public uint mouseData; public uint dwFlags;
        public uint time; public IntPtr dwExtraInfo;
    }
    [StructLayout(LayoutKind.Sequential)] public struct INPUT {
        public uint type; public MOUSEINPUT mi;
    }
    public static class Mouse {
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT3 lpRect);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
        [DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);
        [DllImport("user32.dll", SetLastError = true)]
        public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

        public const uint INPUT_MOUSE = 0;
        public const uint MOUSEEVENTF_MOVE = 0x0001;
        public const uint MOUSEEVENTF_LEFTDOWN = 0x0002;
        public const uint MOUSEEVENTF_LEFTUP = 0x0004;
        public const uint MOUSEEVENTF_ABSOLUTE = 0x8000;
        public const uint MOUSEEVENTF_VIRTUALDESK = 0x4000;
        public const int SW_RESTORE = 9;
        public const int SM_XVIRTUALSCREEN = 76;
        public const int SM_YVIRTUALSCREEN = 77;
        public const int SM_CXVIRTUALSCREEN = 78;
        public const int SM_CYVIRTUALSCREEN = 79;

        public static bool SendMove(int screenX, int screenY) {
            int vx = GetSystemMetrics(SM_XVIRTUALSCREEN);
            int vy = GetSystemMetrics(SM_YVIRTUALSCREEN);
            int vw = GetSystemMetrics(SM_CXVIRTUALSCREEN);
            int vh = GetSystemMetrics(SM_CYVIRTUALSCREEN);
            // absolute coords are normalized 0..65535 over the virtual desktop
            int nx = (int)(((double)(screenX - vx) / Math.Max(1, vw - 1)) * 65535);
            int ny = (int)(((double)(screenY - vy) / Math.Max(1, vh - 1)) * 65535);

            var inputs = new INPUT[3];
            inputs[0].type = INPUT_MOUSE;
            inputs[0].mi.dwFlags = MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK;
            inputs[0].mi.dx = nx; inputs[0].mi.dy = ny;

            inputs[1].type = INPUT_MOUSE;
            inputs[1].mi.dwFlags = MOUSEEVENTF_LEFTDOWN;
            inputs[1].mi.dx = nx; inputs[1].mi.dy = ny;

            inputs[2].type = INPUT_MOUSE;
            inputs[2].mi.dwFlags = MOUSEEVENTF_LEFTUP;
            inputs[2].mi.dx = nx; inputs[2].mi.dy = ny;

            return SendInput(3, inputs, Marshal.SizeOf(typeof(INPUT))) == 3;
        }
    }
}
'@
}

$proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $proc) { throw "no $ProcessName window found (is the game running?)" }

$h = $proc.MainWindowHandle

if ([Dsh.Mouse]::IsIconic($h)) {
    [void][Dsh.Mouse]::ShowWindow($h, [Dsh.Mouse]::SW_RESTORE)
    Start-Sleep -Milliseconds 700
}

if (-not $NoFocus) {
    [void][Dsh.Mouse]::SetForegroundWindow($h)
    Start-Sleep -Milliseconds 400
    $fg = [Dsh.Mouse]::GetForegroundWindow()
    if ($fg -ne $h) {
        Write-Warning ("game is not foreground (fg={0}, game={1}); click may be delivered to the wrong window" -f $fg, $h)
    }
}

$rect = New-Object Dsh.RECT3
[void][Dsh.Mouse]::GetWindowRect($h, [ref]$rect)
$w = $rect.Right - $rect.Left
$hh = $rect.Bottom - $rect.Top
if ($w -le 0 -or $hh -le 0) { throw "invalid window size ${w}x${hh}" }

if ($PSCmdlet.ParameterSetName -eq 'Fraction') {
    $X = [int]($w * $FractionX)
    $Y = [int]($hh * $FractionY)
}

$screenX = $rect.Left + $X
$screenY = $rect.Top + $Y

[void][Dsh.Mouse]::SetCursorPos($screenX, $screenY)
Start-Sleep -Milliseconds 120

$clicks = if ($DoubleClick) { 2 } else { 1 }
for ($i = 0; $i -lt $clicks; $i++) {
    if (-not [Dsh.Mouse]::SendMove($screenX, $screenY)) {
        throw "SendInput failed (last error $([System.Runtime.InteropServices.Marshal]::GetLastWin32Error()))"
    }
    Start-Sleep -Milliseconds 150
}

Write-Host ("clicked window({0},{1}) -> screen({2},{3})  [window {4}x{5}]" -f $X, $Y, $screenX, $screenY, $w, $hh)
