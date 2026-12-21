[CmdletBinding()]
param([string]$ExecutablePath)
# Checks every figure on the desktop, quick boards, zoom and Board with an isolated copy. It only
# sends window messages: it never moves the pointer, types or registers global keys.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $ExecutablePath) { $ExecutablePath = Join-Path $repoRoot 'build\release\Elite Pen.exe' }
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class FiguresNative {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
 [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr w, IntPtr dc, uint flags);
 public delegate bool Callback(IntPtr w, IntPtr data);
 [DllImport("user32.dll")] static extern bool EnumWindows(Callback c, IntPtr p);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint pid);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr w, StringBuilder t, int n);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr p);
 [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr w, uint m, IntPtr a, IntPtr b, uint f, uint t, out IntPtr r);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr w, uint m, IntPtr a, IntPtr b);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr w);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out RECT r);
 [DllImport("dwmapi.dll")] public static extern int DwmFlush();
 public static IntPtr Find(uint pid, string name) {
  IntPtr result = IntPtr.Zero;
  EnumWindows((w, p) => {
   uint owner; GetWindowThreadProcessId(w, out owner);
   var text = new StringBuilder(256); GetClassName(w, text, 256);
   if (owner != pid || text.ToString() != name) return true;
   result = w; return false;
  }, IntPtr.Zero);
  return result;
 }
}
'@
$null = [FiguresNative]::SetThreadDpiAwarenessContext([IntPtr](-4))
$captures = Join-Path $repoRoot 'artifacts\qa\figures-captures'
New-Item -ItemType Directory -Force -Path $captures | Out-Null
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('elite-pen-figures-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $sandbox 'data\boards') | Out-Null
$exe = Join-Path $sandbox 'Elite Pen.exe'
Copy-Item -LiteralPath $ExecutablePath -Destination $exe
Set-Content -LiteralPath (Join-Path $sandbox 'portable.flag') -Value 'Isolated figures QA' -Encoding ascii
# Lineal mode (ControlMode=1) with a pinned Figures panel, visible to captures.
Set-Content -LiteralPath (Join-Path $sandbox 'data\settings.ini') -Encoding ascii -Value `
    "[ElitePen]`r`nHotkeySchemeVersion=2`r`nControlMode=1`r`nExcludePaletteFromCapture=0`r`nStartInInteractMode=1`r`nGeometryPinned=1`r`n"

$failures = [Collections.Generic.List[string]]::new(); $script:checks = 0
function Check([bool]$Condition, [string]$Message) {
    $script:checks++
    if (-not $Condition) { $failures.Add($Message); Write-Output "FAIL: $Message" }
}
function Find([string]$Class) {
    for ($n = 0; $n -lt 120; $n++) {
        $window = [FiguresNative]::Find([uint32]$app.Id, $Class)
        if ($window -ne [IntPtr]::Zero) { return $window }
        Start-Sleep -Milliseconds 50
    }
    throw "Missing $Class"
}
function Send([IntPtr]$Window, [uint32]$Message, [long]$W = 0, [long]$L = 0) {
    $result = [IntPtr]::Zero
    if ([FiguresNative]::SendMessageTimeout($Window, $Message, [IntPtr]$W, [IntPtr]$L, 2, 7000, [ref]$result) -eq [IntPtr]::Zero) {
        throw "UI command timed out: $Message"
    }
    return $result.ToInt64()
}
function Position([int]$X, [int]$Y) { return ($Y -shl 16) -bor ($X -band 0xffff) }
function Drag-Figure([IntPtr]$Window) {
    $null = Send $Window 0x0201 1 (Position 300 300)
    $null = Send $Window 0x0200 1 (Position 420 360)
    $null = Send $Window 0x0202 0 (Position 420 360)
}
function Qa([int]$Offset, [long]$W = 0, [int]$X = 0, [int]$Y = 0) { return Send $board (0x80C8 + $Offset) $W (Position $X $Y) }
# Renders only the given window: copying the screen could save whatever covers it.
function Save-Window([IntPtr]$Window, [string]$Name) {
    $null = [FiguresNative]::DwmFlush()
    $area = [FiguresNative+RECT]::new(); $null = [FiguresNative]::GetWindowRect($Window, [ref]$area)
    $image = [Drawing.Bitmap]::new([int]($area.Right - $area.Left), [int]($area.Bottom - $area.Top))
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $dc = $graphics.GetHdc()
        try { Check ([FiguresNative]::PrintWindow($Window, $dc, 2)) "Window image $Name is available" } finally { $graphics.ReleaseHdc($dc) }
        $image.Save((Join-Path $captures $Name), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $image.Dispose() }
}
# Bounding box of the red ink in the exported board view.
function Red-Box {
    $null = Qa 20
    $bitmap = [Drawing.Bitmap]::FromFile((Join-Path $sandbox 'data\boards\qa-view.png'))
    try {
        $box = @(9999, 9999, -1, -1)
        for ($y = 100; $y -lt 420; $y += 2) {
            for ($x = 100; $x -lt 480; $x += 2) {
                $pixel = $bitmap.GetPixel($x, $y)
                if ($pixel.R -gt 180 -and $pixel.G -lt 120 -and $pixel.B -lt 120) {
                    $box = @([Math]::Min($box[0], $x), [Math]::Min($box[1], $y), [Math]::Max($box[2], $x), [Math]::Max($box[3], $y))
                }
            }
        }
        return $box
    } finally { $bitmap.Dispose() }
}

# Tool value, panel cell center and global action ID, in the panel's order.
$figures = @(
    @(4, 81, 69, 12), @(7, 149, 69, 15), @(8, 217, 69, 16), @(25, 285, 69, 75),
    @(21, 81, 129, 71), @(22, 149, 129, 72), @(5, 217, 129, 13), @(6, 285, 129, 14),
    @(12, 81, 189, 31), @(13, 149, 189, 32), @(23, 217, 189, 73), @(24, 285, 189, 74),
    @(14, 81, 249, 33), @(15, 149, 249, 34), @(16, 217, 249, 35), @(17, 285, 249, 36))
$previous = @($env:ELITE_PEN_QA_INSTANCE_ID, $env:ELITE_PEN_BOARD_QA, $env:ELITE_PEN_QA_REAL_HOTKEYS)
$env:ELITE_PEN_QA_INSTANCE_ID = [Guid]::NewGuid().ToString('N')
$env:ELITE_PEN_BOARD_QA = '1'
Remove-Item Env:ELITE_PEN_QA_REAL_HOTKEYS -ErrorAction SilentlyContinue
$app = $null
try {
    $app = Start-Process -FilePath $exe -WindowStyle Hidden -PassThru
    $palette = Find 'ElitePen.Palette'
    $overlay = Find 'ElitePen.Overlay'
    $null = Send $palette 0x0312 20
    $panel = Find 'ElitePen.Geometry'
    Start-Sleep -Milliseconds 300
    $bounds = [FiguresNative+RECT]::new()
    $null = [FiguresNative]::GetWindowRect($panel, [ref]$bounds)
    Check ([FiguresNative]::IsWindowVisible($panel) -and ($bounds.Bottom - $bounds.Top) -eq 292) 'Lineal opens the four-row Figures panel'
    Save-Window $panel 'figures-panel.png'

    foreach ($figure in $figures) {
        $cell = Position $figure[1] $figure[2]
        $null = Send $panel 0x0201 1 $cell; $null = Send $panel 0x0202 0 $cell
        Check ((Send $palette 0x805A) -eq $figure[0]) "Panel cell selects figure $($figure[0])"
        $before = Send $palette 0x805E
        Drag-Figure $overlay
        Check ((Send $palette 0x805E) -eq ($before + 1)) "Desktop draws figure $($figure[0])"
        $null = Send $palette 0x0312 4
        Check ((Send $palette 0x805E) -eq $before) "Desktop undoes figure $($figure[0])"
    }

    # Quick white and black boards, then editable zoom, share the desktop figures.
    foreach ($mode in @(@(3, 1), @(8, 2))) {
        $null = Send $palette 0x0312 $mode[0]
        Check ((Send $palette 0x8063) -eq $mode[1]) "Quick board mode $($mode[1]) opens"
        foreach ($figure in $figures) {
            $null = Send $palette 0x0312 $figure[3]
            $before = Send $palette 0x805E
            Drag-Figure $overlay
            Check ((Send $palette 0x805E) -eq ($before + 1)) "Quick board $($mode[1]) draws figure $($figure[0])"
            $null = Send $palette 0x0312 4
        }
        $null = Send $palette 0x0312 $mode[0]
        Check ((Send $palette 0x8063) -eq 0) "Quick board mode $($mode[1]) closes"
    }
    $null = Send $palette 0x0312 7
    $zoom = Find 'ElitePen.Zoom'
    Start-Sleep -Milliseconds 900
    $null = Send $zoom 0x8074 2
    $zoomInk = Find 'ElitePen.ZoomInk'
    for ($n = 0; $n -lt 60 -and -not [FiguresNative]::IsWindowVisible($zoomInk); $n++) { Start-Sleep -Milliseconds 50 }
    Check ([FiguresNative]::IsWindowVisible($zoomInk)) 'Editable zoom accepts annotations'
    foreach ($figure in $figures) {
        $null = Send $palette 0x0312 $figure[3]
        Check ((Send $palette 0x805A) -eq $figure[0]) "Zoom selects figure $($figure[0])"
        $before = Send $zoom 0x8073
        Drag-Figure $zoomInk
        Check ((Send $zoom 0x8073) -eq ($before + 1)) "Zoom draws figure $($figure[0])"
        $null = Send $palette 0x0312 4
        Check ((Send $zoom 0x8073) -eq $before) "Zoom undoes figure $($figure[0])"
    }
    $null = Send $palette 0x0312 7
    for ($n = 0; $n -lt 60 -and [FiguresNative]::IsWindowVisible($zoom); $n++) { Start-Sleep -Milliseconds 50 }
    Check (-not [FiguresNative]::IsWindowVisible($zoom)) 'Zoom closes after drawing figures'

    $null = Send $palette 0x0312 70
    $board = Find 'ElitePenBoardWindow'
    Start-Sleep -Milliseconds 300
    $null = Qa 2 104; $null = Qa 28 4
    foreach ($figure in $figures) {
        $null = Send $palette 0x0312 $figure[3]
        $null = Qa 3 512 200 200; $null = Qa 4 512 320 260; $null = Qa 5 512 320 260
        Check ((Qa 0) -eq 1) "Board draws figure $($figure[0])"
        if ($figure[0] -in 21, 22, 23, 24) {
            $box = Red-Box
            $width = $box[2] - $box[0]; $height = $box[3] - $box[1]
            if ($figure[0] -eq 22) {
                Check ([Math]::Abs($width - $height) -le 4 -and $width -ge 116) "Square stays square without Shift ($width x $height)"
            } else { Check ($width -ge 112 -and $height -ge 52) "Figure $($figure[0]) fills its drag box ($width x $height)" }
        }
        $null = Qa 17
    }
    foreach ($arrow in @(@(16, 1), @(75, -1))) {
        $null = Send $palette 0x0312 $arrow[0]
        $null = Qa 3 512 200 250; $null = Qa 4 512 400 250; $null = Qa 5 512 400 250
        $box = Red-Box
        $below = $box[3] - 250; $above = 250 - $box[1]
        Check ($(if ($arrow[1] -gt 0) { $below -gt 30 -and $above -lt 20 } else { $above -gt 30 -and $below -lt 20 })) `
            "Curved arrow $($arrow[0]) bends to its own side (above $above, below $below)"
        $null = Qa 17
    }

    # The Board toolbox has its own row of figures below Rectangle, Ellipse, Arrow and Line.
    $row = @(@(38, 21), @(39, 13), @(40, 23), @(41, 24), @(42, 8), @(43, 25))
    foreach ($scale in @(80, 100, 200, 300)) {
        $null = Qa 9 $scale; Start-Sleep -Milliseconds 120
        foreach ($button in $row) {
            $null = Qa 2 2
            for ($wheel = 0; $wheel -lt 20 -and (Qa 33 $button[0]) -lt 0; $wheel++) {
                $origin = [FiguresNative+RECT]::new(); $null = [FiguresNative]::GetWindowRect($board, [ref]$origin)
                $null = Send $board 0x020A (-120 -shl 16) (Position ($origin.Left + (Qa 39) + 60) ($origin.Top + (Qa 40) + 160))
            }
            $x = Qa 33 $button[0]; $y = Qa 34 $button[0]
            Check ($x -gt 0 -and $y -gt 0) "Toolbox shows button $($button[0]) at $scale percent"
            $null = Send $board 0x0201 1 (Position $x $y); $null = Send $board 0x0202 0 (Position $x $y)
            Check ((Qa 42) -eq $button[1]) "Toolbox button $($button[0]) selects figure $($button[1]) at $scale percent"
        }
    }
    $null = Qa 9 100; Start-Sleep -Milliseconds 120
    Check ((Qa 34 38) -eq ((Qa 34 26) + 54) -and (Qa 33 38) -eq (Qa 33 26)) 'The figures row sits right below Rectangle'
    Check ((Qa 34 10) -eq ((Qa 34 38) + 54) -and (Qa 34 23) -gt 0) 'The remaining toolbox rows move down and stay visible'
    foreach ($theme in 1, 2) {
        Start-Sleep -Milliseconds 300
        Save-Window $board "board-toolbox-$theme.png"
        $null = Qa 2 36
    }

    # One sheet with every figure, then a save and reopen round trip.
    for ($n = 0; $n -lt $figures.Count; $n++) {
        $left = 120 + 190 * ($n % 4); $top = 120 + 130 * [Math]::Floor($n / 4)
        $null = Send $palette 0x0312 $figures[$n][3]
        $null = Qa 3 512 $left $top; $null = Qa 4 512 ($left + 120) ($top + 90); $null = Qa 5 512 ($left + 120) ($top + 90)
    }
    $null = Qa 20
    Copy-Item -LiteralPath (Join-Path $sandbox 'data\boards\qa-view.png') -Destination (Join-Path $captures 'board-figures.png') -Force
    $null = Qa 14; $null = Qa 12
    Check ((Qa 0) -eq 0) 'New board starts empty'
    $null = Qa 15
    Check ((Qa 0) -eq $figures.Count) 'Saved board reopens with every figure'
    $null = [FiguresNative]::PostMessage($palette, 0x800C, [IntPtr]::Zero, [IntPtr]::Zero)
    Check ($app.WaitForExit(10000) -and $app.ExitCode -eq 0) 'Application exits cleanly'
} finally {
    if ($app -and -not $app.HasExited) { $app.Kill(); $null = $app.WaitForExit(3000) }
    $env:ELITE_PEN_QA_INSTANCE_ID = $previous[0]; $env:ELITE_PEN_BOARD_QA = $previous[1]; $env:ELITE_PEN_QA_REAL_HOTKEYS = $previous[2]
    if ([IO.Path]::GetFileName($sandbox) -like 'elite-pen-figures-*') { Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue }
}
if ($failures.Count) { throw "$($failures.Count) of $script:checks figures checks failed" }
Write-Output "$script:checks figures checks passed. Evidence: $captures"
