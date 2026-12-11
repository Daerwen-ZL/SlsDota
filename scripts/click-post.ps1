# scripts/click-post.ps1 -- click the game by posting window messages directly.
#
# Why a second clicker: SendInput/mouse_event are silently ignored on this setup
# (the game never sees synthetic input), but Godot does process WM_LBUTTONDOWN
# messages delivered to its window. PostMessage bypasses the input-injection path
# entirely -- no foreground requirement, no cursor movement.
#
# Coordinates are WINDOW-RELATIVE (same space as screenshot.ps1), converted to
# client coordinates internally.
#
# Usage:
#   .\scripts\click-post.ps1 -FractionX 0.478 -FractionY 0.681
#   .\scripts\click-post.ps1 -X 1231 -Y 964

[CmdletBinding(DefaultParameterSetName = 'Fraction')]
param(
    [Parameter(ParameterSetName = 'Pixels', Mandatory)] [int] $X,
    [Parameter(ParameterSetName = 'Pixels', Mandatory)] [int] $Y,
    [Parameter(ParameterSetName = 'Fraction', Mandatory)] [double] $FractionX,
    [Parameter(ParameterSetName = 'Fraction', Mandatory)] [double] $FractionY,
    [int] $HoldMs = 60,
    [string] $ProcessName = 'SlayTheSpire2'
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

if (-not ('Dsh.Post' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
namespace Dsh {
    public struct RECT4 { public int Left, Top, Right, Bottom; }
    public struct PT { public int X, Y; }
    public static class Post {
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT4 r);
        [DllImport("user32.dll")] public static extern bool ScreenToClient(IntPtr hWnd, ref PT p);
        [DllImport("user32.dll", SetLastError = true)] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        public const uint WM_MOUSEMOVE = 0x0200;
        public const uint WM_LBUTTONDOWN = 0x0201;
        public const uint WM_LBUTTONUP = 0x0202;
        public const int SW_RESTORE = 9;
        public static IntPtr LP(int x, int y) { return (IntPtr)((y << 16) | (x & 0xFFFF)); }
    }
}
'@
}

$proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $proc) { throw "no $ProcessName window found (is the game running?)" }
$h = $proc.MainWindowHandle

if ([Dsh.Post]::IsIconic($h)) {
    [void][Dsh.Post]::ShowWindow($h, [Dsh.Post]::SW_RESTORE)
    Start-Sleep -Milliseconds 700
}

$rect = New-Object Dsh.RECT4
[void][Dsh.Post]::GetWindowRect($h, [ref]$rect)
$w = $rect.Right - $rect.Left
$hh = $rect.Bottom - $rect.Top
if ($w -le 0 -or $hh -le 0) { throw "invalid window size ${w}x${hh}" }

if ($PSCmdlet.ParameterSetName -eq 'Fraction') {
    $X = [int]($w * $FractionX)
    $Y = [int]($hh * $FractionY)
}

$pt = New-Object Dsh.PT
$pt.X = $rect.Left + $X
$pt.Y = $rect.Top + $Y
[void][Dsh.Post]::ScreenToClient($h, [ref]$pt)

# hover, then press/release -- Godot treats clicks on buttons via these messages
[void][Dsh.Post]::PostMessage($h, [Dsh.Post]::WM_MOUSEMOVE, [IntPtr]::Zero, [Dsh.Post]::LP($pt.X, $pt.Y))
Start-Sleep -Milliseconds 120
[void][Dsh.Post]::PostMessage($h, [Dsh.Post]::WM_LBUTTONDOWN, [IntPtr]1, [Dsh.Post]::LP($pt.X, $pt.Y))
Start-Sleep -Milliseconds $HoldMs
[void][Dsh.Post]::PostMessage($h, [Dsh.Post]::WM_LBUTTONUP, [IntPtr]::Zero, [Dsh.Post]::LP($pt.X, $pt.Y))

Write-Host ("posted click window({0},{1}) -> client({2},{3})  [window {4}x{5}]" -f $X, $Y, $pt.X, $pt.Y, $w, $hh)
