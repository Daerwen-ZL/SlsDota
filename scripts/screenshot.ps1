# scripts/screenshot.ps1 -- capture the Slay the Spire 2 window to a PNG.
#
# Why: this project is verified in-game, and a screenshot is the only way to
# confirm UI state (mod list red flag, character select, dev console output).
#
# Usage:
#   .\scripts\screenshot.ps1                     # game window -> .tools\shots\shot.png
#   .\scripts\screenshot.ps1 -OutFile x.png
#   .\scripts\screenshot.ps1 -FullScreen

[CmdletBinding()]
param(
    [string] $OutFile,
    [switch] $FullScreen,
    [string] $ProcessName = 'SlayTheSpire2'
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
$ErrorActionPreference = 'Stop'

if (-not $OutFile) {
    $dir = Join-Path (Split-Path -Parent $PSScriptRoot) '.tools\shots'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $OutFile = Join-Path $dir ('shot-{0}.png' -f (Get-Date -Format 'HHmmss'))
}

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

if (-not ('Dsh.Win32' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
namespace Dsh {
    public struct RECT { public int Left, Top, Right, Bottom; }
    public static class Win32 {
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        public const int SW_RESTORE = 9;
    }
}
'@
}

if ($FullScreen) {
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $x = $bounds.X; $y = $bounds.Y; $w = $bounds.Width; $h = $bounds.Height
}
else {
    $proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if (-not $proc) { throw "no $ProcessName window found (is the game running?)" }

    # 游戏窗口可能被最小化（此时 GetWindowRect 会返回 -32000/160x28），先还原再取框
    if ([Dsh.Win32]::IsIconic($proc.MainWindowHandle)) {
        [void][Dsh.Win32]::ShowWindow($proc.MainWindowHandle, [Dsh.Win32]::SW_RESTORE)
        Start-Sleep -Milliseconds 600
        $proc.Refresh()
    }

    $rect = New-Object Dsh.RECT
    [void][Dsh.Win32]::GetWindowRect($proc.MainWindowHandle, [ref]$rect)
    $x = $rect.Left; $y = $rect.Top
    $w = $rect.Right - $rect.Left; $h = $rect.Bottom - $rect.Top
    if ($w -le 0 -or $h -le 0) { throw "invalid window size ${w}x${h}" }
    [void][Dsh.Win32]::SetForegroundWindow($proc.MainWindowHandle)
    Start-Sleep -Milliseconds 350
}

$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($x, $y, 0, 0, $bmp.Size)
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

Write-Host ("saved {0} ({1}x{2})" -f $OutFile, $w, $h)
Write-Output $OutFile
