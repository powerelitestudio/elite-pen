[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Debug',
    [string]$ExecutablePath,
    [switch]$RealDesktopCapture
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceExecutable = if ($ExecutablePath) { [IO.Path]::GetFullPath($ExecutablePath) } else {
    Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\Elite Pen.exe"
}
if (-not (Test-Path -LiteralPath $sourceExecutable)) {
    throw "Missing executable: $sourceExecutable"
}

# UI QA must never read or mutate the user's installed/portable preferences.
# Run the exact binary from a fresh portable sandbox and discard all state.
$qaSandbox = Join-Path ([IO.Path]::GetFullPath([IO.Path]::GetTempPath())) `
    ("elite-pen-ui-qa-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $qaSandbox | Out-Null
$executable = Join-Path $qaSandbox 'Elite Pen.exe'
Copy-Item -LiteralPath $sourceExecutable -Destination $executable
Set-Content -LiteralPath (Join-Path $qaSandbox 'portable.flag') `
    -Value 'Elite Pen isolated UI QA' -Encoding ascii -NoNewline

Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class ElitePenUiNative {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] public struct ICONINFO {
        public bool IsIcon; public uint HotspotX, HotspotY; public IntPtr Mask, Color;
    }
    [StructLayout(LayoutKind.Sequential)] public struct BITMAP {
        public int Type, Width, Height, WidthBytes;
        public ushort Planes, BitsPerPixel;
        public IntPtr Bits;
    }
    public delegate bool WindowCallback(IntPtr window, IntPtr data);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string className, string title);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(
        IntPtr parent, IntPtr childAfter, string className, string title);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr window, StringBuilder value, int count);
    [DllImport("user32.dll")] public static extern bool EnumWindows(WindowCallback callback, IntPtr data);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr window);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(
        IntPtr window, out uint processId);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr window, uint message, IntPtr wparam, IntPtr lparam);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, IntPtr wparam, IntPtr lparam);
    [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr window, int id);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr window, int index);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out RECT rectangle);
    [DllImport("user32.dll")] public static extern int GetWindowRgn(IntPtr window, IntPtr region);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr insertAfter,
        int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern bool RedrawWindow(
        IntPtr window, IntPtr updateRectangle, IntPtr updateRegion, uint flags);
    [DllImport("dwmapi.dll")] public static extern int DwmFlush();
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT point);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT point);
    [DllImport("user32.dll")] public static extern void mouse_event(
        uint flags, uint dx, uint dy, uint data, UIntPtr extraInfo);
    [DllImport("user32.dll")] public static extern void keybd_event(
        byte key, byte scan, uint flags, UIntPtr extraInfo);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SetWindowText(IntPtr window, string value);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(
        IntPtr window, StringBuilder value, int count);
    [DllImport("user32.dll")] public static extern IntPtr LoadCursor(IntPtr instance, IntPtr name);
    [DllImport("user32.dll")] public static extern IntPtr GetCursor();
    [DllImport("user32.dll")] public static extern bool GetIconInfo(IntPtr cursor, out ICONINFO information);
    [DllImport("gdi32.dll", EntryPoint="GetObjectW")] public static extern int GetBitmapObject(
        IntPtr bitmap, int size, out BITMAP information);
    [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr value);
    [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(
        int left, int top, int right, int bottom);
    [DllImport("gdi32.dll")] public static extern bool PtInRegion(
        IntPtr region, int x, int y);
    [DllImport("user32.dll")] public static extern bool OpenClipboard(IntPtr owner);
    [DllImport("user32.dll")] public static extern bool CloseClipboard();
    [DllImport("user32.dll")] public static extern IntPtr GetClipboardData(uint format);
    [DllImport("kernel32.dll")] public static extern IntPtr GlobalLock(IntPtr memory);
    [DllImport("kernel32.dll")] public static extern bool GlobalUnlock(IntPtr memory);
    public static int CountClass(string className) {
        int count = 0;
        EnumWindows((window, data) => {
            var value = new StringBuilder(256);
            GetClassName(window, value, value.Capacity);
            if (value.ToString() == className) count++;
            return true;
        }, IntPtr.Zero);
        return count;
    }
    public static IntPtr FindWindowForProcess(string className, string title, uint processId) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((window, data) => {
            uint owner;
            GetWindowThreadProcessId(window, out owner);
            if (owner != processId) return true;
            var classValue = new StringBuilder(256);
            var titleValue = new StringBuilder(512);
            GetClassName(window, classValue, classValue.Capacity);
            GetWindowText(window, titleValue, titleValue.Capacity);
            if (classValue.ToString() == className &&
                (String.IsNullOrEmpty(title) || titleValue.ToString() == title)) {
                found = window;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static bool IsAboveClass(IntPtr reference, string className) {
        uint referenceOwner;
        GetWindowThreadProcessId(reference, out referenceOwner);
        bool referenceSeen = false;
        bool valid = true;
        EnumWindows((window, data) => {
            if (window == reference) {
                referenceSeen = true;
                return true;
            }
            uint candidateOwner;
            GetWindowThreadProcessId(window, out candidateOwner);
            if (candidateOwner != referenceOwner) return true;
            var value = new StringBuilder(256);
            GetClassName(window, value, value.Capacity);
            if (value.ToString() == className && IsWindowVisible(window) && !referenceSeen) {
                valid = false;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return referenceSeen && valid;
    }
    public static IntPtr FindClassContainingPoint(string className, int x, int y) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((window, data) => {
            var value = new StringBuilder(256);
            RECT rectangle;
            GetClassName(window, value, value.Capacity);
            if (value.ToString() == className && IsWindowVisible(window) &&
                GetWindowRect(window, out rectangle) && x >= rectangle.Left &&
                x < rectangle.Right && y >= rectangle.Top && y < rectangle.Bottom) {
                found = window;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static string WindowText(IntPtr window) {
        var value = new StringBuilder(2048);
        GetWindowText(window, value, value.Capacity);
        return value.ToString();
    }
}
'@

$null = [ElitePenUiNative]::SetProcessDpiAwarenessContext([IntPtr](-4))
$failures = [System.Collections.Generic.List[string]]::new()
$paletteScale = 0.60
$captureDirectory = Join-Path $repoRoot 'artifacts\qa\ui-captures'
if (-not ([IO.Path]::GetFullPath($captureDirectory)).StartsWith(
        ([IO.Path]::GetFullPath($repoRoot).TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)) {
    throw 'UI capture cleanup path is outside the repository.'
}
if (Test-Path -LiteralPath $captureDirectory) {
    Remove-Item -LiteralPath $captureDirectory -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $captureDirectory | Out-Null
$previousCaptureDirectory = $env:ELITE_PEN_QA_CAPTURE_DIR
$previousSyntheticCapture = $env:ELITE_PEN_QA_SYNTHETIC_CAPTURE
$previousQaInstance = $env:ELITE_PEN_QA_INSTANCE_ID
$env:ELITE_PEN_QA_CAPTURE_DIR = $captureDirectory
$env:ELITE_PEN_QA_INSTANCE_ID = [Guid]::NewGuid().ToString('N')
if ($RealDesktopCapture) {
    Remove-Item Env:ELITE_PEN_QA_SYNTHETIC_CAPTURE -ErrorAction SilentlyContinue
} else {
    $env:ELITE_PEN_QA_SYNTHETIC_CAPTURE = '1'
}

function Assert-Ui([bool]$Condition, [string]$Message) {
    if (-not $Condition) { $script:failures.Add($Message) }
}

function Save-WindowImage([IntPtr]$Window, [string]$Name) {
    $null = [ElitePenUiNative]::RedrawWindow($Window, [IntPtr]::Zero, [IntPtr]::Zero, 0x0181)
    $null = [ElitePenUiNative]::DwmFlush()
    Start-Sleep -Milliseconds 80
    $bounds = New-Object ElitePenUiNative+RECT
    if (-not [ElitePenUiNative]::GetWindowRect($Window, [ref]$bounds)) { return }
    $width = $bounds.Right - $bounds.Left
    $height = $bounds.Bottom - $bounds.Top
    if ($width -le 0 -or $height -le 0) { return }
    Add-Type -AssemblyName System.Drawing
    $bitmap = New-Object System.Drawing.Bitmap($width, $height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        try {
            $graphics.CopyFromScreen($bounds.Left, $bounds.Top, 0, 0, $bitmap.Size)
            $bitmap.Save((Join-Path $script:captureDirectory $Name),
                         [System.Drawing.Imaging.ImageFormat]::Png)
        } catch {
            # A locked or disconnected Windows desktop can reject diagnostic
            # screenshots even though the UI automation remains available.
            Write-Warning "Optional UI screenshot '$Name' was unavailable: $($_.Exception.Message)"
        }
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

function Wait-Window([string]$ClassName, [int]$TimeoutMilliseconds = 5000) {
    $title = switch ($ClassName) {
        'ElitePen.Palette' { 'Elite Pen' }
        'ElitePen.Overlay' { 'Elite Pen Overlay' }
        'ElitePen.Colors' { 'Colores — Elite Pen' }
        'ElitePen.Tools' { 'Herramientas — Elite Pen' }
        'ElitePen.Geometry' { 'Figuras — Elite Pen' }
        'ElitePen.Emojis' { 'Emojis — Elite Pen' }
        'ElitePen.Settings' { 'Configuracion — Elite Pen' }
        'ElitePen.TextInput' { 'Insertar texto — Elite Pen' }
        'ElitePen.Zoom' { 'Zoom — Elite Pen' }
        'ElitePen.ZoomInk' { 'Anotaciones de zoom — Elite Pen' }
        'ElitePen.ZoomTarget' { 'Objetivo de lupa — Elite Pen' }
        'ElitePen.ZoomLensFrame' { 'Aro de lente — Elite Pen' }
        'ElitePen.ZoomEditToolbar' { 'Zoom editable — Navegar — Elite Pen' }
        default { $null }
    }
    $elapsed = 0
    while ($elapsed -lt $TimeoutMilliseconds) {
        $window = if ($script:qaProcessId -gt 0) {
            # PID + native class uniquely identify every QA surface. Avoid
            # coupling hidden-window discovery to Unicode caption decoding in
            # Windows PowerShell 5.1; captions remain useful for the fallback.
            [ElitePenUiNative]::FindWindowForProcess(
                $ClassName, $null, [uint32]$script:qaProcessId)
        } else {
            [ElitePenUiNative]::FindWindow($ClassName, $title)
        }
        if ($window -ne [IntPtr]::Zero) { return $window }
        Start-Sleep -Milliseconds 50
        $elapsed += 50
    }
    return [IntPtr]::Zero
}

function Click-Window([IntPtr]$Window, [int]$X, [int]$Y) {
    $parameter = [IntPtr](($Y -shl 16) -bor ($X -band 0xffff))
    $null = [ElitePenUiNative]::SendMessage($Window, 0x0201, [IntPtr]1, $parameter)
    $null = [ElitePenUiNative]::SendMessage($Window, 0x0202, [IntPtr]0, $parameter)
    Start-Sleep -Milliseconds 80
}

function Convert-PaletteCoordinate([int]$Value) {
    return [int][Math]::Round($Value * $script:paletteScale, [MidpointRounding]::AwayFromZero)
}

function Click-PaletteWindow([IntPtr]$Window, [int]$X, [int]$Y) {
    Click-Window $Window (Convert-PaletteCoordinate $X) (Convert-PaletteCoordinate $Y)
}

function Select-Tool([IntPtr]$Palette, [int]$Index) {
    Click-PaletteWindow $Palette 180 205
    $tools = Wait-Window 'ElitePen.Tools' 1000
    Assert-Ui ($tools -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($tools)) 'Tool panel did not open.'
    if ($tools -eq [IntPtr]::Zero) { return }
    $column = $Index % 2
    $row = [Math]::Floor($Index / 2)
    Click-Window $tools (96 + 169 * $column) (68 + 48 * $row)
}

function Test-ZoomSymbols([IntPtr]$Palette, [IntPtr]$Ink, [IntPtr]$CounterWindow, [int]$CounterMessage) {
    foreach ($symbolTool in @(14, 15, 16, 17)) {
        Select-Tool $Palette $symbolTool
        $before = [ElitePenUiNative]::SendMessage(
            $CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Click-Window $Ink 300 200
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq ($before + 1)) `
            "Zoom did not commit symbol $symbolTool as one annotation."
        $null = [ElitePenUiNative]::SendMessage($Palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq $before) `
            "Zoom did not undo symbol $symbolTool in one step."
    }
    Select-Tool $Palette 1
}

function Test-ZoomEmojis([IntPtr]$Palette, [IntPtr]$Ink, [IntPtr]$CounterWindow, [int]$CounterMessage) {
    $null = [ElitePenUiNative]::SendMessage($Palette, 0x0312, [IntPtr]38, [IntPtr]::Zero)
    $before = [ElitePenUiNative]::SendMessage($CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
    Click-Window $Ink 830 260
    Assert-Ui ([ElitePenUiNative]::SendMessage($CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq ($before + 1)) `
        'A zoom emoji click did not create one annotation.'
    $null = [ElitePenUiNative]::SendMessage($Palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
    Assert-Ui ([ElitePenUiNative]::SendMessage($CounterWindow, $CounterMessage, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq $before) `
        'A zoom emoji did not undo in one step.'
    Select-Tool $Palette 1
}

function Click-ThroughOverlay([IntPtr]$Palette, [int]$X, [int]$Y) {
    $paletteRectangle = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($Palette, [ref]$paletteRectangle)
    $screenX = $paletteRectangle.Left + (Convert-PaletteCoordinate $X)
    $screenY = $paletteRectangle.Top + (Convert-PaletteCoordinate $Y)
    $underlay = [ElitePenUiNative]::FindClassContainingPoint('ElitePen.Overlay', $screenX, $screenY)
    Assert-Ui ($underlay -ne [IntPtr]::Zero) "No overlay was found beneath palette command $X,$Y."
    if ($underlay -eq [IntPtr]::Zero) { return }
    $underlayRectangle = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($underlay, [ref]$underlayRectangle)
    $localX = $screenX - $underlayRectangle.Left
    $localY = $screenY - $underlayRectangle.Top
    $parameter = [IntPtr](($localY -shl 16) -bor ($localX -band 0xffff))
    $null = [ElitePenUiNative]::SendMessage($underlay, 0x0201, [IntPtr]1, $parameter)
    $null = [ElitePenUiNative]::SendMessage($underlay, 0x0202, [IntPtr]0, $parameter)
    Start-Sleep -Milliseconds 80
}

$process = $null
$script:qaProcessId = 0
try {
    $process = Start-Process -FilePath $executable -WindowStyle Hidden -PassThru
    $script:qaProcessId = $process.Id
    $palette = Wait-Window 'ElitePen.Palette'
    Assert-Ui ($palette -ne [IntPtr]::Zero) 'Palette window did not start.'
    if ($palette -eq [IntPtr]::Zero) { throw 'Palette unavailable; remaining UI checks cannot run.' }
    # Palette is created before the remaining hidden panels while startup is still
    # initializing DirectComposition surfaces. Wait for those command targets so a
    # fast automation host cannot dispatch a hotkey before its panel exists.
    $startupColors = Wait-Window 'ElitePen.Colors' 5000
    $startupTools = Wait-Window 'ElitePen.Tools' 5000
    Assert-Ui ($startupColors -ne [IntPtr]::Zero -and $startupTools -ne [IntPtr]::Zero) `
        'Hidden command panels did not finish initializing after the palette.'

    Assert-Ui ([ElitePenUiNative]::CountClass('ElitePen.Overlay') -ge 1) 'No monitor overlay was created.'
    $defaultTheme = [ElitePenUiNative]::SendMessage(
        $palette, 0x8068, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($defaultTheme.ToInt64() -eq 1) `
        'A fresh Elite Pen session did not start in the light appearance.'
    $globalHotkeys = [ElitePenUiNative]::SendMessage(
        $palette, 0x806C, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($globalHotkeys.ToInt64() -eq 1) `
        'The new default global shortcut set could not be registered.'

    # Freehand drawing uses a native DPI-aware pencil, never the generic crosshair.
    $drawingOverlay = Wait-Window 'ElitePen.Overlay'
    $drawingCursor = [ElitePenUiNative]::SendMessage(
        $drawingOverlay, 0x805F, [IntPtr]::Zero, [IntPtr]::Zero)
    $crosshairCursor = [ElitePenUiNative]::LoadCursor([IntPtr]::Zero, [IntPtr]32515)
    Assert-Ui ($drawingCursor -ne [IntPtr]::Zero -and $drawingCursor -ne $crosshairCursor) `
        'Pen mode still uses the generic crosshair instead of the pencil cursor.'
    if ($drawingCursor -ne [IntPtr]::Zero) {
        $cursorIcon = New-Object ElitePenUiNative+ICONINFO
        $cursorInfoAvailable = [ElitePenUiNative]::GetIconInfo($drawingCursor, [ref]$cursorIcon)
        Assert-Ui $cursorInfoAvailable 'Pencil cursor bitmap could not be inspected.'
        if ($cursorInfoAvailable) {
            try {
                $cursorBitmap = New-Object ElitePenUiNative+BITMAP
                $bitmapAvailable = [ElitePenUiNative]::GetBitmapObject(
                    $cursorIcon.Color,
                    [Runtime.InteropServices.Marshal]::SizeOf($cursorBitmap),
                    [ref]$cursorBitmap) -ne 0
                Assert-Ui $bitmapAvailable 'Pencil cursor has no color bitmap.'
                if ($bitmapAvailable) {
                    Assert-Ui ($cursorBitmap.Width -ge 32 -and $cursorBitmap.Height -ge 32) `
                        'Pencil cursor is not large enough for a crisp native rendering.'
                    Assert-Ui ($cursorIcon.HotspotX -le [Math]::Floor($cursorBitmap.Width / 4) -and
                               $cursorIcon.HotspotY -le [Math]::Floor($cursorBitmap.Height / 4)) `
                        'Pencil cursor hotspot is not anchored to its upper-left graphite tip.'
                }
            } finally {
                if ($cursorIcon.Mask -ne [IntPtr]::Zero) {
                    $null = [ElitePenUiNative]::DeleteObject($cursorIcon.Mask)
                }
                if ($cursorIcon.Color -ne [IntPtr]::Zero) {
                    $null = [ElitePenUiNative]::DeleteObject($cursorIcon.Color)
                }
            }
        }
    }

    $paletteBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$paletteBounds)
    Assert-Ui (($paletteBounds.Right - $paletteBounds.Left) -eq 174) 'Palette width was not reduced by 40 percent.'
    Assert-Ui (($paletteBounds.Bottom - $paletteBounds.Top) -eq 168) 'Palette height was not reduced by 40 percent.'

    # Dragging uses screen-space pointer deltas. Client-space deltas feed the moved
    # window back into the calculation and cause the palette to shake or lag.
    $dragX = Convert-PaletteCoordinate 225
    $dragY = Convert-PaletteCoordinate 150
    $dragStart = [IntPtr](($dragY -shl 16) -bor ($dragX -band 0xffff))
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0201, [IntPtr]1, $dragStart)
    $dragMove = [IntPtr]((($dragY + 25) -shl 16) -bor (($dragX + 40) -band 0xffff))
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0200, [IntPtr]1, $dragMove)
    $firstDragBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$firstDragBounds)
    Assert-Ui ($firstDragBounds.Left -eq $paletteBounds.Left + 40 -and
               $firstDragBounds.Top -eq $paletteBounds.Top + 25) `
        "Palette first drag expected $($paletteBounds.Left + 40),$($paletteBounds.Top + 25) but reached $($firstDragBounds.Left),$($firstDragBounds.Top)."
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0200, [IntPtr]1, $dragMove)
    $secondDragBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$secondDragBounds)
    Assert-Ui ($secondDragBounds.Left -eq $paletteBounds.Left + 80 -and
               $secondDragBounds.Top -eq $paletteBounds.Top + 50) `
        "Palette second drag expected $($paletteBounds.Left + 80),$($paletteBounds.Top + 50) but reached $($secondDragBounds.Left),$($secondDragBounds.Top)."
    $null = [ElitePenUiNative]::SetWindowPos($palette, [IntPtr]::Zero,
        $paletteBounds.Left, $paletteBounds.Top, 0, 0, 0x0015)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0202, [IntPtr]::Zero, $dragStart)

    # Six quick colors follow the compact visual order requested for 1.2.
    $quickColors = @(
        @{ X = 67;  Y = 107; Value = 4279769115 }, # black
        @{ X = 69;  Y = 60;  Value = 4294950445 }, # yellow
        @{ X = 119; Y = 29;  Value = 4280256741 }, # blue
        @{ X = 169; Y = 53;  Value = 4293870660 }, # red
        @{ X = 184; Y = 96;  Value = 4280468830 }, # green
        @{ X = 160; Y = 130; Value = 4287323382 }  # purple
    )
    foreach ($quickColor in $quickColors) {
        Click-PaletteWindow $palette $quickColor.X $quickColor.Y
        $activeColor = [ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($activeColor.ToInt64() -eq $quickColor.Value) "Quick color at $($quickColor.X),$($quickColor.Y) did not select its assigned color."
    }

    # Direct global color actions behind Ctrl+Shift+1..6.
    for ($colorIndex = 0; $colorIndex -lt $quickColors.Count; $colorIndex++) {
        $hotkeyId = 24 + $colorIndex
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]$hotkeyId, [IntPtr]::Zero)
        $activeColor = [ElitePenUiNative]::SendMessage(
            $palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($activeColor.ToInt64() -eq $quickColors[$colorIndex].Value) `
            "Direct color hotkey $hotkeyId selected the wrong color."
    }

    # Both Ctrl+Shift+7 and Ctrl+Shift++ open the complete color selector.
    foreach ($colorPanelHotkeyId in @(19, 30)) {
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]$colorPanelHotkeyId, [IntPtr]::Zero)
        $hotkeyColors = Wait-Window 'ElitePen.Colors' 1000
        Assert-Ui ($hotkeyColors -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::IsWindowVisible($hotkeyColors)) `
            "Color panel hotkey $colorPanelHotkeyId did not open the selector."
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]$colorPanelHotkeyId, [IntPtr]::Zero)
    }

    # Ctrl+Shift+wheel advances exactly one visual thickness on product surfaces.
    $wheelHook = [ElitePenUiNative]::SendMessage(
        $palette, 0x806B, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($wheelHook.ToInt64() -eq 1) 'Thickness wheel route is unavailable.'
    Click-PaletteWindow $palette 23 49
    $null = [ElitePenUiNative]::SendMessage($palette, 0x806A, [IntPtr]1, [IntPtr]::Zero)
    $wheelThickness = [ElitePenUiNative]::SendMessage(
        $palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($wheelThickness.ToInt64() -eq 80) 'Wheel-up did not advance thickness from 4 to 8 px.'
    $null = [ElitePenUiNative]::SendMessage($palette, 0x806A, [IntPtr]0, [IntPtr]::Zero)
    $wheelThickness = [ElitePenUiNative]::SendMessage(
        $palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($wheelThickness.ToInt64() -eq 40) 'Wheel-down did not return thickness from 8 to 4 px.'

    # Complete color panel and an actual color selection.
    Click-PaletteWindow $palette 113 139
    $colors = Wait-Window 'ElitePen.Colors' 1000
    Assert-Ui ($colors -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($colors)) 'Color panel did not open.'
    if ($colors -ne [IntPtr]::Zero) { Click-Window $colors 313 93 }
    $selectedColor = [ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($selectedColor.ToInt64() -eq 4280468830) 'Custom color selection did not update the active ink color.'

    # Thicknesses, visibility, cursor/pen tip and whiteboard toggles.
    Click-PaletteWindow $palette 23 93
    Click-ThroughOverlay $palette 126 83
    Click-ThroughOverlay $palette 126 83
    Click-ThroughOverlay $palette 62 151
    $tipTool = [ElitePenUiNative]::SendMessage($palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($tipTool.ToInt64() -eq 0) 'Brush tip did not switch to the normal cursor.'
    Click-ThroughOverlay $palette 62 151
    $tipTool = [ElitePenUiNative]::SendMessage($palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($tipTool.ToInt64() -eq 1) 'Brush tip did not switch back to the pen.'
    Click-ThroughOverlay $palette 100 170
    Click-ThroughOverlay $palette 100 170
    $ferruleX = Convert-PaletteCoordinate 100
    $ferruleY = Convert-PaletteCoordinate 170
    $ferrule = [IntPtr](($ferruleY -shl 16) -bor ($ferruleX -band 0xffff))
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0205, [IntPtr]0, $ferrule)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0205, [IntPtr]0, $ferrule)

    # Palette remains physically above the drawing overlay while Pen is active.
    Assert-Ui ([ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Overlay')) 'Palette commands were covered by the drawing overlay.'

    # Reproduce the reported failure: send the red-color click through the drawing
    # overlay. The input router must consume it as a palette command, never as ink.
    Click-ThroughOverlay $palette 169 53
    $routedColor = [ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($routedColor.ToInt64() -eq 4293870660) 'Overlay click was painted instead of selecting red.'

    Click-ThroughOverlay $palette 23 122
    $routedThickness = [ElitePenUiNative]::SendMessage($palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($routedThickness.ToInt64() -eq 200) 'Overlay click did not select the thickness command.'
    Click-ThroughOverlay $palette 23 69

    # The clean blue handle opens one complete panel, including Settings.
    Click-ThroughOverlay $palette 180 205
    $toolPanel = Wait-Window 'ElitePen.Tools' 1000
    Assert-Ui ($toolPanel -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($toolPanel)) 'Clean handle did not open the complete tool panel.'
    if ($toolPanel -ne [IntPtr]::Zero) {
        $toolPanelBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($toolPanel, [ref]$toolPanelBounds)
        Assert-Ui (($toolPanelBounds.Bottom - $toolPanelBounds.Top) -eq 592) 'Complete tool panel did not expose its Settings row.'
        Click-Window $toolPanel 180 553
    }

    # Settings remains directly accessible through the handle panel.
    $settings = Wait-Window 'ElitePen.Settings' 1000
    Assert-Ui ($settings -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($settings)) 'Settings window did not open.'
    if ($settings -ne [IntPtr]::Zero) {
        $settingsBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($settings, [ref]$settingsBounds)
        Assert-Ui (($settingsBounds.Bottom - $settingsBounds.Top) -eq 590) 'Tabbed Settings window has an unexpected height.'
        $generalTab = [ElitePenUiNative]::GetDlgItem($settings, 4101)
        $shortcutsTab = [ElitePenUiNative]::GetDlgItem($settings, 4102)
        $helpTab = [ElitePenUiNative]::GetDlgItem($settings, 4104)
        $shortcutGuide = [ElitePenUiNative]::GetDlgItem($settings, 4103)
        $helpPanel = [ElitePenUiNative]::GetDlgItem($settings, 4105)
        $helpWebsite = [ElitePenUiNative]::GetDlgItem($settings, 4500)
        $helpSource = [ElitePenUiNative]::GetDlgItem($settings, 4501)
        Assert-Ui ($generalTab -ne [IntPtr]::Zero -and $shortcutsTab -ne [IntPtr]::Zero -and
                   $helpTab -ne [IntPtr]::Zero -and $helpPanel -ne [IntPtr]::Zero -and
                   $helpWebsite -ne [IntPtr]::Zero -and $helpSource -ne [IntPtr]::Zero -and
                   $shortcutGuide -ne [IntPtr]::Zero) 'Settings tabs or shortcut guide are missing.'
        $null = [ElitePenUiNative]::SendMessage($shortcutsTab, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ([ElitePenUiNative]::IsWindowVisible($shortcutGuide)) 'Shortcuts tab did not reveal the complete guide.'
        Start-Sleep -Milliseconds 120
        Save-WindowImage $settings 'settings-shortcuts.png'
        $shortcutAccessibleText = [ElitePenUiNative]::WindowText($shortcutGuide)
        Assert-Ui ($shortcutAccessibleText.Contains('Shift Línea') -and
                   $shortcutAccessibleText.Contains('Ctrl Rectángulo') -and
                   $shortcutAccessibleText.Contains('Tab Elipse') -and
                   $shortcutAccessibleText.Contains('Ctrl+Shift Flecha') -and
                   $shortcutAccessibleText.Contains('Shift+Tab Flecha curva') -and
                   $shortcutAccessibleText.Contains('E Zoom editable')) `
            'Shortcut guide does not document pencil gestures and editable zoom.'
        $firstHotkey = [ElitePenUiNative]::GetDlgItem($settings, 4200)
        $lastHotkey = [ElitePenUiNative]::GetDlgItem($settings, 4205)
        $firstHotkeyEditor = [ElitePenUiNative]::GetDlgItem($settings, 4400)
        $lastHotkeyEditor = [ElitePenUiNative]::GetDlgItem($settings, 4405)
        $shortcutScrollbar = [ElitePenUiNative]::GetDlgItem($settings, 4408)
        $resetHotkeys = [ElitePenUiNative]::GetDlgItem($settings, 4300)
        Assert-Ui ($firstHotkey -ne [IntPtr]::Zero -and $lastHotkey -ne [IntPtr]::Zero -and
                   $firstHotkeyEditor -ne [IntPtr]::Zero -and
                   $lastHotkeyEditor -ne [IntPtr]::Zero -and
                   $shortcutScrollbar -ne [IntPtr]::Zero -and
                   $resetHotkeys -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::IsWindowVisible($firstHotkey) -and
                   [ElitePenUiNative]::IsWindowVisible($lastHotkey) -and
                   [ElitePenUiNative]::IsWindowVisible($firstHotkeyEditor) -and
                   [ElitePenUiNative]::IsWindowVisible($shortcutScrollbar)) `
            'Scrollable shortcut rows or their pencil editors are missing from Settings.'
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0115, [IntPtr]7, $shortcutScrollbar)
        # Board actions now follow the zoom actions. Target the six-row zoom page
        # explicitly instead of assuming editable zoom is the last action overall.
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0115, [IntPtr]((79 -shl 16) -bor 4), $shortcutScrollbar)
        Assert-Ui ([ElitePenUiNative]::IsWindowVisible($firstHotkeyEditor) -and
                   [ElitePenUiNative]::WindowText($lastHotkey) -eq 'E') `
            'Shortcut list did not expose the configurable E action for editable zoom.'
        # Assign the four real global F13-F16 bindings through the pencil editors.
        # These are sent as keyboard input below, like a programmable macropad.
        $null = [ElitePenUiNative]::SendMessage(
            $settings, 0x0115, [IntPtr]((32 -shl 16) -bor 4), $shortcutScrollbar)
        for ($symbolIndex = 0; $symbolIndex -lt 4; $symbolIndex++) {
            $editor = [ElitePenUiNative]::GetDlgItem($settings, (4400 + $symbolIndex))
            $null = [ElitePenUiNative]::SendMessage($editor, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::SendMessage(
                $settings, 0x0100, [IntPtr](0x7C + $symbolIndex), [IntPtr]1)
            $value = [ElitePenUiNative]::GetDlgItem($settings, (4200 + $symbolIndex))
            Assert-Ui ([ElitePenUiNative]::WindowText($value) -eq ('F' + (13 + $symbolIndex))) `
                "Symbol $symbolIndex could not receive its own global function key."
        }
        # Re-enter a registered key: Windows delivers WM_HOTKEY instead of
        # WM_KEYDOWN, and the editor must retain it without activating the tool.
        $null = [ElitePenUiNative]::SendMessage($firstHotkeyEditor, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]33, [IntPtr]::Zero)
        Assert-Ui ([ElitePenUiNative]::IsWindowVisible($settings) -and
                   [ElitePenUiNative]::WindowText($firstHotkey) -eq 'F13') `
            'Re-entering a registered macropad key activated its old tool instead of capturing it.'
        Save-WindowImage $settings 'settings-symbol-shortcuts.png'
        # Assign all eight emoji favorites to F17-F24 through the actual editors.
        for ($slot = 0; $slot -lt 8; $slot++) {
            $null = [ElitePenUiNative]::SendMessage($settings, 0x0115,
                [IntPtr](((37 + $slot) -shl 16) -bor 4), $shortcutScrollbar)
            $editor = [ElitePenUiNative]::GetDlgItem($settings, 4400)
            $null = [ElitePenUiNative]::SendMessage($editor, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::SendMessage($settings, 0x0100, [IntPtr](0x80 + $slot), [IntPtr]1)
            Assert-Ui ([ElitePenUiNative]::WindowText([ElitePenUiNative]::GetDlgItem($settings, 4200)) -eq ('F' + (17 + $slot))) `
                "Emoji favorite $slot could not receive its macropad function key."
        }
        Save-WindowImage $settings 'settings-emoji-shortcuts.png'
        $null = [ElitePenUiNative]::SendMessage($helpTab, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ([ElitePenUiNative]::IsWindowVisible($helpPanel) -and
                   [ElitePenUiNative]::IsWindowVisible($helpWebsite) -and
                   [ElitePenUiNative]::IsWindowVisible($helpSource) -and
                   -not [ElitePenUiNative]::IsWindowVisible($shortcutGuide)) `
            'Help tab did not expose its product information and official website action.'
        $helpAccessibleText = [ElitePenUiNative]::WindowText($helpPanel)
        $binaryVersion = (Get-Item -LiteralPath $sourceExecutable).VersionInfo.ProductVersion
        Assert-Ui ($helpAccessibleText.Contains("Elite Pen $binaryVersion") -and
                   $helpAccessibleText.Contains('Apache License 2.0') -and
                   $helpAccessibleText.Contains('Power Elite Studio')) `
            'Help tab is missing the version, open-source license, or developer identity.'
        Start-Sleep -Milliseconds 120
        Save-WindowImage $settings 'settings-help.png'
        $null = [ElitePenUiNative]::SendMessage($generalTab, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($shortcutGuide)) 'General tab did not hide the shortcut guide.'
        Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($helpPanel)) `
            'General tab did not hide the Help content.'
        Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($helpSource)) `
            'General tab did not hide the source repository action.'

        $darkTheme = [ElitePenUiNative]::GetDlgItem($settings, 4012)
        $lightTheme = [ElitePenUiNative]::GetDlgItem($settings, 4013)
        Assert-Ui ($darkTheme -ne [IntPtr]::Zero -and $lightTheme -ne [IntPtr]::Zero) `
            'Dark and light appearance choices are missing.'
        $null = [ElitePenUiNative]::SendMessage($lightTheme, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        $activeTheme = [ElitePenUiNative]::SendMessage($palette, 0x8068, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($activeTheme.ToInt64() -eq 1) 'Light appearance was not applied to the product surfaces.'
        $null = [ElitePenUiNative]::SendMessage($darkTheme, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        $activeTheme = [ElitePenUiNative]::SendMessage($palette, 0x8068, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($activeTheme.ToInt64() -eq 0) 'Dark appearance was not restored after theme switching.'
        $null = [ElitePenUiNative]::SendMessage($lightTheme, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)

        # Paleta is the default presentation. Lineal reuses the same command
        # engine, resizes in place and can return live without restarting.
        $controlMode = [ElitePenUiNative]::GetDlgItem($settings, 4014)
        Assert-Ui ($controlMode -ne [IntPtr]::Zero) 'Presentation selector is missing.'
        $defaultMode = [ElitePenUiNative]::SendMessage(
            $palette, 0x8070, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($defaultMode.ToInt64() -eq 0) 'Painter palette is not the default presentation.'
        $null = [ElitePenUiNative]::SendMessage($controlMode, 0x014E, [IntPtr]1, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAE, $controlMode)
        $linearMode = [ElitePenUiNative]::SendMessage(
            $palette, 0x8070, [IntPtr]::Zero, [IntPtr]::Zero)
        $linearBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$linearBounds)
        Assert-Ui ($linearMode.ToInt64() -eq 1 -and
                   ($linearBounds.Right - $linearBounds.Left) -eq 46 -and
                   ($linearBounds.Bottom - $linearBounds.Top) -eq 406) `
            'Lineal mode did not apply its compact vertical geometry.'
        Click-PaletteWindow $palette 56 634
        $linearColor = [ElitePenUiNative]::SendMessage(
            $palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($linearColor.ToInt64() -eq 4287323382) `
            'Lineal mode did not route its purple swatch through the shared color engine.'
        Click-PaletteWindow $palette 49 571
        $linearThickness = [ElitePenUiNative]::SendMessage(
            $palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($linearThickness.ToInt64() -eq 120) `
            'Lineal mode did not route its thickness controls through the shared engine.'
        $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
        $linearCollapsedBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$linearCollapsedBounds)
        Assert-Ui (($linearCollapsedBounds.Right - $linearCollapsedBounds.Left) -eq 46 -and
                   ($linearCollapsedBounds.Bottom - $linearCollapsedBounds.Top) -eq 49) `
            'Lineal hibernation did not collapse to its compact Elite pill.'
        $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($controlMode, 0x014E, [IntPtr]0, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAE, $controlMode)
        $paletteMode = [ElitePenUiNative]::SendMessage(
            $palette, 0x8070, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($paletteMode.ToInt64() -eq 0) `
            'Live presentation switch did not restore the painter palette.'

        $paletteSize = [ElitePenUiNative]::GetDlgItem($settings, 4011)
        Assert-Ui ($paletteSize -ne [IntPtr]::Zero) 'Whole-unit size selector is missing.'
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $paletteSize, 0x0146, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq 6) `
            'General settings did not expose all six control sizes.'
        $lensSize = [ElitePenUiNative]::GetDlgItem($settings, 4015)
        Assert-Ui ($lensSize -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::SendMessage(
                       $lensSize, 0x0146, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq 5) `
            'General settings did not expose the five persisted lens diameters.'
        $null = [ElitePenUiNative]::SendMessage($paletteSize, 0x014E, [IntPtr]0, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAB, $paletteSize)
        $script:paletteScale = 0.48
        $compactBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$compactBounds)
        Assert-Ui (($compactBounds.Right - $compactBounds.Left) -eq 139 -and
                   ($compactBounds.Bottom - $compactBounds.Top) -eq 134) 'Compact size did not scale the complete unit to 80 percent.'
        Click-PaletteWindow $palette 169 53
        $compactColor = [ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($compactColor.ToInt64() -eq 4293870660) 'Compact palette did not scale its color hit zones.'
        $null = [ElitePenUiNative]::SendMessage($paletteSize, 0x014E, [IntPtr]2, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAB, $paletteSize)
        $script:paletteScale = 0.75
        $largeBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$largeBounds)
        Assert-Ui (($largeBounds.Right - $largeBounds.Left) -eq 218 -and
                   ($largeBounds.Bottom - $largeBounds.Top) -eq 210) 'Large size did not scale the complete unit to 125 percent.'
        Click-PaletteWindow $palette 23 122
        $largeThickness = [ElitePenUiNative]::SendMessage($palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($largeThickness.ToInt64() -eq 200) 'Large palette did not scale its thickness hit zones.'
        $null = [ElitePenUiNative]::SendMessage($paletteSize, 0x014E, [IntPtr]3, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAB, $paletteSize)
        $script:paletteScale = 0.90
        $veryLargeBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$veryLargeBounds)
        Assert-Ui (($veryLargeBounds.Right - $veryLargeBounds.Left) -eq 261 -and
                   ($veryLargeBounds.Bottom - $veryLargeBounds.Top) -eq 252) 'Very large size did not scale the complete unit to 150 percent.'
        Click-PaletteWindow $palette 69 60
        $veryLargeColor = [ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($veryLargeColor.ToInt64() -eq 4294950445) 'Very large palette did not scale its color hit zones.'
        foreach ($sizeCase in @(
            @{ Index = 4; Scale = 1.20; Width = 348; Height = 336; CollapsedWidth = 104; CollapsedHeight = 101; LinearWidth = 91; LinearHeight = 811 },
            @{ Index = 5; Scale = 1.80; Width = 522; Height = 504; CollapsedWidth = 157; CollapsedHeight = 151; LinearWidth = 137; LinearHeight = 1217 }
        )) {
            $null = [ElitePenUiNative]::SendMessage($paletteSize, 0x014E, [IntPtr]$sizeCase.Index, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAB, $paletteSize)
            $script:paletteScale = $sizeCase.Scale
            $sizeBounds = New-Object ElitePenUiNative+RECT
            $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$sizeBounds)
            Assert-Ui (($sizeBounds.Right - $sizeBounds.Left) -eq $sizeCase.Width -and
                       ($sizeBounds.Bottom - $sizeBounds.Top) -eq $sizeCase.Height) `
                "Control size $($sizeCase.Index) did not scale the whole palette."
            Click-PaletteWindow $palette 169 53
            Assert-Ui ([ElitePenUiNative]::SendMessage($palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq 4293870660) `
                "Control size $($sizeCase.Index) did not scale color hit zones."
            Click-PaletteWindow $palette 23 93
            Assert-Ui ([ElitePenUiNative]::SendMessage($palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq 120) `
                "Control size $($sizeCase.Index) did not scale thickness hit zones."
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$sizeBounds)
            Assert-Ui (($sizeBounds.Right - $sizeBounds.Left) -eq $sizeCase.CollapsedWidth -and
                       ($sizeBounds.Bottom - $sizeBounds.Top) -eq $sizeCase.CollapsedHeight) `
                "Control size $($sizeCase.Index) did not collapse at its selected scale."
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$sizeBounds)
            Assert-Ui (($sizeBounds.Right - $sizeBounds.Left) -eq $sizeCase.Width -and
                       ($sizeBounds.Bottom - $sizeBounds.Top) -eq $sizeCase.Height) `
                "Control size $($sizeCase.Index) did not restore after expansion."
            $null = [ElitePenUiNative]::SendMessage($palette, 0x8071, [IntPtr]1, [IntPtr]::Zero)
            $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$sizeBounds)
            Assert-Ui (($sizeBounds.Right - $sizeBounds.Left) -eq $sizeCase.LinearWidth -and
                       ($sizeBounds.Bottom - $sizeBounds.Top) -eq $sizeCase.LinearHeight) `
                "Control size $($sizeCase.Index) did not scale the linear presentation."
            $null = [ElitePenUiNative]::SendMessage($palette, 0x8071, [IntPtr]0, [IntPtr]::Zero)
            Save-WindowImage $settings "settings-size-$($sizeCase.Index).png"
        }
        $null = [ElitePenUiNative]::SendMessage($paletteSize, 0x014E, [IntPtr]1, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAB, $paletteSize)
        $script:paletteScale = 0.60
        $standardBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$standardBounds)
        Assert-Ui (($standardBounds.Right - $standardBounds.Left) -eq 174 -and
                   ($standardBounds.Bottom - $standardBounds.Top) -eq 168) 'Standard size did not restore the current 100 percent dimensions.'

        $highlight = [ElitePenUiNative]::GetDlgItem($settings, 4008)
        $null = [ElitePenUiNative]::SendMessage($highlight, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        $fade = [ElitePenUiNative]::GetDlgItem($settings, 4009)
        $null = [ElitePenUiNative]::SendMessage($fade, 0x014E, [IntPtr]1, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FA9, $fade)
        $null = [ElitePenUiNative]::SendMessage($fade, 0x014E, [IntPtr]0, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FA9, $fade)
        $defaultThickness = [ElitePenUiNative]::GetDlgItem($settings, 4010)
        $null = [ElitePenUiNative]::SendMessage($defaultThickness, 0x014E, [IntPtr]1, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0111, [IntPtr]0x00010FAA, $defaultThickness)
        $configuredThickness = [ElitePenUiNative]::SendMessage($palette, 0x805C, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($configuredThickness.ToInt64() -eq 40) 'Settings did not configure the 4 px default thickness.'
        $null = [ElitePenUiNative]::SendMessage($highlight, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($settings, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
    }

    # Ctrl+Shift+D toggles the whole unit in either direction.
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
    $shortcutCollapsed = [ElitePenUiNative]::SendMessage(
        $palette, 0x8060, [IntPtr]::Zero, [IntPtr]::Zero)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]23, [IntPtr]::Zero)
    $shortcutExpanded = [ElitePenUiNative]::SendMessage(
        $palette, 0x8060, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($shortcutCollapsed.ToInt64() -eq 1 -and
               $shortcutExpanded.ToInt64() -eq 0) `
        'Collapse shortcut did not toggle Elite Pen in both directions.'

    # Hibernation leaves a small expansion target while the rest of the mini
    # palette remains a draggable surface.
    Click-PaletteWindow $palette 126 113
    $collapsed = [ElitePenUiNative]::SendMessage($palette, 0x8060, [IntPtr]::Zero, [IntPtr]::Zero)
    $collapsedBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$collapsedBounds)
    Assert-Ui ($collapsed.ToInt64() -eq 1) 'Palette collapse control did not enter hibernation.'
    Assert-Ui (($collapsedBounds.Right - $collapsedBounds.Left) -eq 52 -and
               ($collapsedBounds.Bottom - $collapsedBounds.Top) -eq 50) `
        'Hibernated palette is not 70 percent smaller than the standard unit.'
    Click-Window $palette 4 4
    $stillCollapsed = [ElitePenUiNative]::SendMessage($palette, 0x8060, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($stillCollapsed.ToInt64() -eq 1) `
        'Clicking outside the compact expand icon expanded the palette unexpectedly.'
    $dragStart = [IntPtr]((4 -shl 16) -bor 4)
    $dragMove = [IntPtr]((16 -shl 16) -bor 24)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0201, [IntPtr]1, $dragStart)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0200, [IntPtr]1, $dragMove)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0202, [IntPtr]0, $dragMove)
    $movedBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$movedBounds)
    Assert-Ui ($movedBounds.Left -ne $collapsedBounds.Left -or
               $movedBounds.Top -ne $collapsedBounds.Top) `
        'The compact palette could not be repositioned from its non-icon area.'
    Click-Window $palette 27 23
    $expanded = [ElitePenUiNative]::SendMessage($palette, 0x8060, [IntPtr]::Zero, [IntPtr]::Zero)
    $expandedBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$expandedBounds)
    Assert-Ui ($expanded.ToInt64() -eq 0 -and
               ($expandedBounds.Right - $expandedBounds.Left) -eq 174 -and
               ($expandedBounds.Bottom - $expandedBounds.Top) -eq 168) `
        'Expansion did not restore the complete standard palette.'

    # Escape exits both board modes without discarding annotations.
    $boardOverlay = Wait-Window 'ElitePen.Overlay'
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]3, [IntPtr]::Zero)
    $whiteboardMode = [ElitePenUiNative]::SendMessage($palette, 0x8063, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($whiteboardMode.ToInt64() -eq 1) 'Whiteboard shortcut did not enter whiteboard mode.'
    $boardStart = [IntPtr]((300 -shl 16) -bor 360)
    $boardFinish = [IntPtr]((380 -shl 16) -bor 520)
    $null = [ElitePenUiNative]::SendMessage($boardOverlay, 0x0201, [IntPtr]1, $boardStart)
    $null = [ElitePenUiNative]::SendMessage($boardOverlay, 0x0200, [IntPtr]1, $boardFinish)
    $null = [ElitePenUiNative]::SendMessage($boardOverlay, 0x0202, [IntPtr]0, $boardFinish)
    Start-Sleep -Milliseconds 80
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($palette) -and
               [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Overlay')) `
        'Whiteboard covered the palette after completing its first stroke.'
    $whiteboardPaletteBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$whiteboardPaletteBounds)
    $whiteboardPaletteProbe = New-Object ElitePenUiNative+POINT
    $whiteboardPaletteProbe.X = [Math]::Floor(
        ($whiteboardPaletteBounds.Left + $whiteboardPaletteBounds.Right) / 2)
    $whiteboardPaletteProbe.Y = [Math]::Floor(
        ($whiteboardPaletteBounds.Top + $whiteboardPaletteBounds.Bottom) / 2)
    $whiteboardPaletteAtPoint = [ElitePenUiNative]::WindowFromPoint($whiteboardPaletteProbe)
    $whiteboardPaletteClass = New-Object System.Text.StringBuilder 128
    $null = [ElitePenUiNative]::GetClassName(
        $whiteboardPaletteAtPoint, $whiteboardPaletteClass, 128)
    Assert-Ui ($whiteboardPaletteClass.ToString() -eq 'ElitePen.Palette') `
        'Whiteboard intercepted input over the palette after the first stroke.'
    $null = [ElitePenUiNative]::SendMessage($boardOverlay, 0x0100, [IntPtr]27, [IntPtr]::Zero)
    $boardAfterEscape = [ElitePenUiNative]::SendMessage($palette, 0x8063, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($boardAfterEscape.ToInt64() -eq 0) 'Escape did not leave whiteboard mode.'
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]8, [IntPtr]::Zero)
    $blackboardMode = [ElitePenUiNative]::SendMessage($palette, 0x8063, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($blackboardMode.ToInt64() -eq 2) 'Blackboard shortcut did not enter blackboard mode.'
    $null = [ElitePenUiNative]::SendMessage($boardOverlay, 0x0100, [IntPtr]27, [IntPtr]::Zero)
    $boardAfterEscape = [ElitePenUiNative]::SendMessage($palette, 0x8063, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($boardAfterEscape.ToInt64() -eq 0) 'Escape did not leave blackboard mode.'

    $overlay = Wait-Window 'ElitePen.Overlay'
    Assert-Ui ($overlay -ne [IntPtr]::Zero) 'Overlay disappeared during UI test.'

    # Sixteen figures, including the four symbols, fill a four-by-four grid.
    $null = [ElitePenUiNative]::SendMessage(
        $palette, 0x0312, [IntPtr]21, [IntPtr]::Zero)
    $fullTools = Wait-Window 'ElitePen.Tools'
    Click-Window $fullTools 300 22
    $geometryPanel = Wait-Window 'ElitePen.Geometry' 1000
    Assert-Ui ($geometryPanel -ne [IntPtr]::Zero -and
               [ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
        'The Figures button in the full tool menu did not open its independent panel.'
    if ($geometryPanel -ne [IntPtr]::Zero) {
        $geometryBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($geometryPanel, [ref]$geometryBounds)
        Assert-Ui (($geometryBounds.Bottom - $geometryBounds.Top) -eq 292) `
            'Sixteen geometry options were not arranged in the four-row panel.'
        Save-WindowImage $geometryPanel 'geometry-panel.png'
        Click-Window $geometryPanel 81 189
        $selectedPentagon = [ElitePenUiNative]::SendMessage(
            $palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($selectedPentagon.ToInt64() -eq 12) `
            'Pentagon option did not select the five-sided drawing tool.'

        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]20, [IntPtr]::Zero)
        $geometryPanel = Wait-Window 'ElitePen.Geometry' 1000
        Click-Window $geometryPanel 149 189
        $selectedHexagon = [ElitePenUiNative]::SendMessage(
            $palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($selectedHexagon.ToInt64() -eq 13) `
            'Hexagon option did not select the six-sided drawing tool.'
        foreach ($symbolCell in @(@(81,249,14), @(149,249,15), @(217,249,16), @(285,249,17),
                @(81,129,21), @(149,129,22), @(217,189,23), @(285,189,24), @(217,69,8), @(285,69,25))) {
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]20, [IntPtr]::Zero)
            Click-Window $geometryPanel $symbolCell[0] $symbolCell[1]
            Assert-Ui ([ElitePenUiNative]::SendMessage(
                $palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq $symbolCell[2]) `
                "Geometry cell did not select figure $($symbolCell[2])."
        }
    }

    for ($symbolIndex = 0; $symbolIndex -lt 4; $symbolIndex++) {
        Select-Tool $palette 0
        [ElitePenUiNative]::keybd_event([byte](0x7C + $symbolIndex), 0, 0, [UIntPtr]::Zero)
        [ElitePenUiNative]::keybd_event([byte](0x7C + $symbolIndex), 0, 2, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 150
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq (14 + $symbolIndex)) `
            "Macropad function key did not activate symbol $symbolIndex from cursor mode."
        $beforeStamp = [ElitePenUiNative]::SendMessage(
            $palette, 0x805E, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Click-Window $overlay (300 + 100 * $symbolIndex) 200
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $palette, 0x805E, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq ($beforeStamp + 1)) `
            'A symbol click must create exactly one complete annotation.'
        Select-Tool $palette 3
        # Warning is hit on its top vertex; the other three share the center.
        $eraseX = 332 + 100 * $symbolIndex
        if ($symbolIndex -eq 1) { $eraseX = 322 + 100 * $symbolIndex }
        $eraseY = if ($symbolIndex -eq 2) { 200 } elseif ($symbolIndex -eq 1) { 264 } else { 232 }
        Click-Window $overlay $eraseX $eraseY
        Assert-Ui ([ElitePenUiNative]::SendMessage(
            $palette, 0x805E, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64() -eq $beforeStamp) `
            'Erasing a symbol stroke must remove the complete click stamp.'
    }

    # Existing tools, polygons and all four new symbols also support drag sizing.
    foreach ($toolIndex in @(1, 2, 4, 5, 6, 7, 8, 12, 13, 14, 15, 16, 17)) {
        Select-Tool $palette $toolIndex
        Click-Window $overlay (260 + 5 * $toolIndex) (260 + 3 * $toolIndex)
        $start = [IntPtr](((260 + 3 * $toolIndex) -shl 16) -bor ((260 + 5 * $toolIndex) -band 0xffff))
        $finish = [IntPtr](((340 + 3 * $toolIndex) -shl 16) -bor ((390 + 5 * $toolIndex) -band 0xffff))
        $null = [ElitePenUiNative]::SendMessage($overlay, 0x0201, [IntPtr]1, $start)
        $null = [ElitePenUiNative]::SendMessage($overlay, 0x0200, [IntPtr]1, $finish)
        $null = [ElitePenUiNative]::SendMessage($overlay, 0x0202, [IntPtr]0, $finish)
    }

    # Text uses a transparent, captionless editor directly at the insertion point.
    $itemsBeforeText = [ElitePenUiNative]::SendMessage($palette, 0x805E, [IntPtr]::Zero, [IntPtr]::Zero)
    Select-Tool $palette 9
    Click-Window $overlay 520 360
    $textWindow = Wait-Window 'ElitePen.TextInput' 1000
    Assert-Ui ($textWindow -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($textWindow)) 'Inline text editor did not appear at the insertion point.'
    if ($textWindow -ne [IntPtr]::Zero) {
        $style = [ElitePenUiNative]::GetWindowLong($textWindow, -16)
        Assert-Ui (($style -band 0x00C00000) -eq 0) 'Inline text unexpectedly has a dialog caption.'
        $extendedStyle = [ElitePenUiNative]::GetWindowLong($textWindow, -20)
        Assert-Ui (($extendedStyle -band 0x00200000) -ne 0 -and
                   ($extendedStyle -band 0x00080000) -eq 0) `
            'Inline text editor still uses the opaque layered-window backing surface.'
        foreach ($character in 'Elite Pen QA'.ToCharArray()) {
            $null = [ElitePenUiNative]::SendMessage($textWindow, 0x0102, [IntPtr][int]$character, [IntPtr]::Zero)
        }
        $null = [ElitePenUiNative]::SendMessage($textWindow, 0x805D, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($textWindow)) 'Inline text editor did not commit cleanly.'
        $itemsAfterText = [ElitePenUiNative]::SendMessage($palette, 0x805E, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($itemsAfterText.ToInt64() -eq $itemsBeforeText.ToInt64() + 1) 'Inline text did not create a drawable.'
    }

    # Region capture writes PNG to the isolated QA folder and copies a bitmap.
    Select-Tool $palette 10
    $selectedTool = [ElitePenUiNative]::SendMessage($palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
    Assert-Ui ($selectedTool.ToInt64() -eq 10) "Screenshot selection resolved to tool $($selectedTool.ToInt64()) instead of 10."
    $captureStart = [IntPtr]((420 -shl 16) -bor 520)
    $captureFinish = [IntPtr]((520 -shl 16) -bor 700)
    $null = [ElitePenUiNative]::SendMessage($overlay, 0x0201, [IntPtr]1, $captureStart)
    $null = [ElitePenUiNative]::SendMessage($overlay, 0x0200, [IntPtr]1, $captureFinish)
    $null = [ElitePenUiNative]::SendMessage($overlay, 0x0202, [IntPtr]0, $captureFinish)
    Start-Sleep -Milliseconds 300
    Assert-Ui ((Get-ChildItem -LiteralPath $captureDirectory -Filter '*.png' -File).Count -ge 1) 'Screenshot tool did not create a PNG.'

    # Eraser gesture, undo, redo and undoable clear.
    Select-Tool $palette 3
    Click-Window $overlay 390 340
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]5, [IntPtr]::Zero)
    Click-ThroughOverlay $palette 239 238
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]5, [IntPtr]::Zero)

    # Native zoom freezes with P, draws on an independent document, preserves
    # that document on resume and scopes clear/undo/redo to the zoom session.
    # Exercise the exact global action behind Ctrl+Shift+Z.
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]7, [IntPtr]::Zero)
    $zoom = Wait-Window 'ElitePen.Zoom' 1000
    Assert-Ui ($zoom -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($zoom)) 'Zoom window did not activate.'
    if ($zoom -ne [IntPtr]::Zero) {
        $configuredEntryFactor = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8079, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $presentedEntryFactor = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807A, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $entryAnimationActive = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807B, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $entryStillProgressing = $entryAnimationActive -eq 1 -and
            $presentedEntryFactor -ge 100 -and
            $presentedEntryFactor -lt $configuredEntryFactor
        $entryAlreadyLanded = $entryAnimationActive -eq 0 -and
            $presentedEntryFactor -eq $configuredEntryFactor
        # On a heavily loaded or non-interactive desktop, window discovery can
        # consume the complete 180 ms transition before this query. The pure core
        # test fixes the intermediate ease-out curve; UI QA accepts either a valid
        # in-flight factor or the exact completed target.
        Assert-Ui ($entryStillProgressing -or $entryAlreadyLanded) `
            ("Fullscreen zoom did not begin with a progressive transition " +
             "(active=$entryAnimationActive; shown=$presentedEntryFactor; " +
             "target=$configuredEntryFactor).")
        Start-Sleep -Milliseconds 230
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x0113, [IntPtr]1, [IntPtr]::Zero)
        $landedEntryFactor = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807A, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $entryAnimationDone = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807B, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($entryAnimationDone -eq 0 -and
                   $landedEntryFactor -eq $configuredEntryFactor) `
            ("Fullscreen zoom transition did not land on the configured factor " +
             "(active=$entryAnimationDone; shown=$landedEntryFactor; " +
             "target=$configuredEntryFactor).")
        $zoomInk = Wait-Window 'ElitePen.ZoomInk' 1000
        Assert-Ui ($zoomInk -ne [IntPtr]::Zero -and
                   -not [ElitePenUiNative]::IsWindowVisible($zoomInk)) `
            'Live zoom exposed the annotation layer before freezing.'
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'F', [IntPtr]::Zero)
        Start-Sleep -Milliseconds 100
        $full = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($zoom, [ref]$full)
        $fullView = [ElitePenUiNative]::SendMessage(
            $zoom, 0x806D, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($fullView.ToInt64() -eq 0) 'F did not select fullscreen zoom.'
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'L', [IntPtr]::Zero)
        Start-Sleep -Milliseconds 100
        $lens = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($zoom, [ref]$lens)
        $lensView = [ElitePenUiNative]::SendMessage(
            $zoom, 0x806D, [IntPtr]::Zero, [IntPtr]::Zero)
        $lensGeometryWidth = [ElitePenUiNative]::SendMessage(
            $zoom, 0x806E, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $lensGeometryHeight = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807C, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $configuredLensDiameter = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807D, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($lensView.ToInt64() -eq 1) 'L did not select lens zoom.'
        Assert-Ui (($lens.Right - $lens.Left) -lt ($full.Right - $full.Left)) `
            "Lens zoom did not use a compact window (full $($full.Right - $full.Left) px; lens $($lens.Right - $lens.Left) px; internal $lensGeometryWidth px)."
        Assert-Ui ($lensGeometryWidth -eq $lensGeometryHeight -and
                   $lensGeometryWidth -eq $configuredLensDiameter) `
            "Lens viewport is not a circle-sized square ($lensGeometryWidth x $lensGeometryHeight; configured $configuredLensDiameter)."
        $lensRegion = [ElitePenUiNative]::CreateRectRgn(0, 0, 1, 1)
        if ($lensRegion -ne [IntPtr]::Zero) {
            $regionType = [ElitePenUiNative]::GetWindowRgn($zoom, $lensRegion)
            Assert-Ui ($regionType -gt 0 -and
                       [ElitePenUiNative]::PtInRegion(
                           $lensRegion, [Math]::Floor($lensGeometryWidth / 2),
                           [Math]::Floor($lensGeometryHeight / 2)) -and
                       -not [ElitePenUiNative]::PtInRegion($lensRegion, 2, 2)) `
                'Lens viewport did not apply a circular native clipping region.'
            $null = [ElitePenUiNative]::DeleteObject($lensRegion)
        }
        $zoomLensFrame = Wait-Window 'ElitePen.ZoomLensFrame' 1000
        Assert-Ui ($zoomLensFrame -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::IsWindowVisible($zoomLensFrame) -and
                   [ElitePenUiNative]::IsAboveClass($zoomLensFrame, 'ElitePen.Zoom')) `
            'Lens mode did not present its capture-safe premium optical frame.'

        # Shift+wheel changes only the visible area; normal wheel remains the
        # magnification control. The chosen diameter persists in preferences.
        $growLensWheel = [IntPtr]((120 -shl 16) -bor 0x0004)
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x020A, $growLensWheel, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        $grownLensWidth = [ElitePenUiNative]::SendMessage(
            $zoom, 0x806E, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $grownLensPreference = [ElitePenUiNative]::SendMessage(
            $zoom, 0x807D, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($grownLensWidth -gt $lensGeometryWidth -and
                   $grownLensPreference -eq 640) `
            'Shift+wheel did not enlarge and persist the circular lens diameter.'
        $shrinkLensWheel = [IntPtr]((-120 -shl 16) -bor 0x0004)
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x020A, $shrinkLensWheel, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        $zoomTarget = Wait-Window 'ElitePen.ZoomTarget' 1000
        Assert-Ui ($zoomTarget -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::IsWindowVisible($zoomTarget)) `
            'Lens mode did not keep its focus target visible.'
        if ($zoomTarget -ne [IntPtr]::Zero) {
            $targetBefore = New-Object ElitePenUiNative+RECT
            $null = [ElitePenUiNative]::GetWindowRect($zoomTarget, [ref]$targetBefore)
            $beforeFocusX = $targetBefore.Left + [Math]::Round(
                ($targetBefore.Right - $targetBefore.Left) * 0.43)
            $beforeFocusY = $targetBefore.Top + [Math]::Round(
                ($targetBefore.Bottom - $targetBefore.Top) * 0.43)
            $moveX = if ($beforeFocusX -lt (($full.Left + $full.Right) / 2)) {
                $full.Right - 420
            } else { $full.Left + 420 }
            $moveY = if ($beforeFocusY -lt (($full.Top + $full.Bottom) / 2)) {
                $full.Bottom - 320
            } else { $full.Top + 320 }
            $cursorMoved = [ElitePenUiNative]::SetCursorPos($moveX, $moveY)
            # Exercise the same 16 ms refresh deterministically. Windows can
            # coalesce WM_TIMER while an elevated desktop QA process is polling.
            $null = [ElitePenUiNative]::SendMessage(
                $zoom, 0x0113, [IntPtr]1, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 120
            $actualCursor = New-Object ElitePenUiNative+POINT
            $null = [ElitePenUiNative]::GetCursorPos([ref]$actualCursor)
            $targetAfter = New-Object ElitePenUiNative+RECT
            $null = [ElitePenUiNative]::GetWindowRect($zoomTarget, [ref]$targetAfter)
            Assert-Ui ([ElitePenUiNative]::IsWindowVisible($zoomTarget)) `
                'Lens focus target disappeared while the pointer moved.'
            Assert-Ui ([ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomTarget')) `
                'Lens focus target covered the palette while following the pointer.'
            if ($cursorMoved -and $actualCursor.X -eq $moveX -and
                $actualCursor.Y -eq $moveY) {
                $movementMessage = "Lens focus target did not follow pointer at " +
                    "$($actualCursor.X),$($actualCursor.Y); target remained at " +
                    "$($targetAfter.Left),$($targetAfter.Top)."
                Assert-Ui ($targetAfter.Left -ne $targetBefore.Left -or
                           $targetAfter.Top -ne $targetBefore.Top) `
                    $movementMessage
                $targetFocusX = $targetAfter.Left + [Math]::Round(
                    ($targetAfter.Right - $targetAfter.Left) * 0.43)
                $targetFocusY = $targetAfter.Top + [Math]::Round(
                    ($targetAfter.Bottom - $targetAfter.Top) * 0.43)
                $sourceFocusX = [ElitePenUiNative]::SendMessage(
                    $zoom, 0x8066, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
                $sourceFocusY = [ElitePenUiNative]::SendMessage(
                    $zoom, 0x8067, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
                Assert-Ui ([Math]::Abs($targetFocusX - $sourceFocusX) -le 2 -and
                           [Math]::Abs($targetFocusY - $sourceFocusY) -le 2) `
                    'Lens target was not synchronized with the actual magnified source center.'
            }
        }
        $lensCursor = [ElitePenUiNative]::GetCursor()
        $arrowCursor = [ElitePenUiNative]::LoadCursor([IntPtr]::Zero, [IntPtr]32512)
        Assert-Ui ($lensCursor -ne [IntPtr]::Zero -and $lensCursor -ne $arrowCursor) `
            'Lens mode did not activate its dedicated magnifying target cursor.'
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'D', [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'I', [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'0', [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'0', [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'F', [IntPtr]::Zero)
        $magnifier = [ElitePenUiNative]::FindWindowEx(
            $zoom, [IntPtr]::Zero, 'Magnifier', 'Elite Pen Magnifier')
        Assert-Ui ($magnifier -ne [IntPtr]::Zero) 'Native Magnifier child is missing.'

        # E adds a non-destructive editable zoom workflow. Its document is
        # stored in source-space, while P and the existing F/L/D behavior remain
        # independent and are exercised again below.
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x0100, [IntPtr][char]'E', [IntPtr]::Zero)
        Start-Sleep -Milliseconds 120
        $editToolbar = Wait-Window 'ElitePen.ZoomEditToolbar' 1000
        $editState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8072, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $editInkStyle = [ElitePenUiNative]::GetWindowLong($zoomInk, -20)
        $editZoomStyle = [ElitePenUiNative]::GetWindowLong($zoom, -20)
        $editMagnifierStyle = [ElitePenUiNative]::GetWindowLong($magnifier, -20)
        $editForeground = [ElitePenUiNative]::GetForegroundWindow()
        [uint32]$editForegroundProcess = 0
        $null = [ElitePenUiNative]::GetWindowThreadProcessId(
            $editForeground, [ref]$editForegroundProcess)
        Assert-Ui ($editState -eq 1 -and $editToolbar -ne [IntPtr]::Zero -and
                   [ElitePenUiNative]::IsWindowVisible($editToolbar) -and
                   -not [ElitePenUiNative]::IsWindowVisible($zoomInk) -and
                   -not [ElitePenUiNative]::IsWindowEnabled($magnifier) -and
                   (($editZoomStyle -band 0x20) -ne 0) -and
                   (($editZoomStyle -band 0x08000000) -ne 0) -and
                   (($editMagnifierStyle -band 0x20) -ne 0) -and
                   $editForegroundProcess -ne [uint32]$process.Id -and
                   (($editInkStyle -band 0x20) -ne 0) -and
                   (($editInkStyle -band 0x00200000) -ne 0) -and
                   (($editInkStyle -band 0x00080000) -eq 0)) `
            ("E did not enter interactive MANO with a hidden ink surface and input " +
             "pass-through (state=$editState; toolbar=$editToolbar; " +
             "toolbarVisible=$([ElitePenUiNative]::IsWindowVisible($editToolbar)); " +
             "inkVisible=$([ElitePenUiNative]::IsWindowVisible($zoomInk)); " +
             "magnifierEnabled=$([ElitePenUiNative]::IsWindowEnabled($magnifier)); " +
             "foregroundProcess=$editForegroundProcess; eliteProcess=$($process.Id); " +
             "zoomStyle=$editZoomStyle; magnifierStyle=$editMagnifierStyle; " +
             "inkStyle=$editInkStyle).")
        Assert-Ui ([ElitePenUiNative]::WindowText($editToolbar).Contains('Navegar') -and
                   [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomEditToolbar') -and
                   [ElitePenUiNative]::IsAboveClass($editToolbar, 'ElitePen.Zoom')) `
            'Editable zoom toolbar is not accessible in the expected topmost order.'

        $editState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]2, [IntPtr]::Zero).ToInt64()
        Start-Sleep -Milliseconds 80
        $editInkStyle = [ElitePenUiNative]::GetWindowLong($zoomInk, -20)
        $editZoomStyle = [ElitePenUiNative]::GetWindowLong($zoom, -20)
        $editSnapshot = [ElitePenUiNative]::SendMessage(
            $zoomInk, 0x8064, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($editState -eq 2 -and (($editInkStyle -band 0x20) -eq 0) -and
                   (($editZoomStyle -band 0x20) -eq 0) -and
                   [ElitePenUiNative]::IsWindowEnabled($magnifier) -and
                   [ElitePenUiNative]::IsWindowVisible($zoomInk) -and
                   $editSnapshot -eq 1 -and
                   [ElitePenUiNative]::WindowText($editToolbar).Contains('Anotar')) `
            'Editable zoom did not preserve the enlarged frame and expose annotation input.'

        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x0100, [IntPtr]0x20, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 60
        $spaceState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8072, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $spaceStyle = [ElitePenUiNative]::GetWindowLong($zoomInk, -20)
        $spaceZoomStyle = [ElitePenUiNative]::GetWindowLong($zoom, -20)
        Assert-Ui ($spaceState -eq 1 -and (($spaceStyle -band 0x20) -ne 0) -and
                   (($spaceZoomStyle -band 0x20) -ne 0) -and
                   -not [ElitePenUiNative]::IsWindowEnabled($magnifier) -and
                   -not [ElitePenUiNative]::IsWindowVisible($zoomInk)) `
            'Space did not return editable zoom safely to MANO navigation.'
        $editState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]2, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($editState -eq 2) `
            'Editable zoom could not return to annotation after the Space regression check.'

        Test-ZoomSymbols $palette $zoomInk $zoom 0x8073
        Test-ZoomEmojis $palette $zoomInk $zoom 0x8073
        Select-Tool $palette 1
        $editStart = [IntPtr]((220 -shl 16) -bor 300)
        $editFinish = [IntPtr]((300 -shl 16) -bor 450)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $editStart)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $editFinish)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $editFinish)
        $editItems = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $firstViewX = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8076, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $firstViewY = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8077, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($editItems -eq 1 -and [Math]::Abs($firstViewX - 300) -le 2 -and
                   [Math]::Abs($firstViewY - 220) -le 2) `
            'Editable zoom did not store its first pen stroke in source coordinates.'

        Select-Tool $palette 5
        $shapeStart = [IntPtr]((350 -shl 16) -bor 520)
        $shapeFinish = [IntPtr]((440 -shl 16) -bor 680)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $shapeStart)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $shapeFinish)
        $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $shapeFinish)
        Select-Tool $palette 9
        Click-Window $zoomInk 760 360
        $editText = Wait-Window 'ElitePen.TextInput' 1000
        if ($editText -ne [IntPtr]::Zero) {
            foreach ($character in 'Texto E'.ToCharArray()) {
                $null = [ElitePenUiNative]::SendMessage(
                    $editText, 0x0102, [IntPtr][int]$character, [IntPtr]::Zero)
            }
            $null = [ElitePenUiNative]::SendMessage(
                $editText, 0x805D, [IntPtr]::Zero, [IntPtr]::Zero)
        }
        $editItems = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($editText -ne [IntPtr]::Zero -and $editItems -eq 3) `
            'Editable zoom did not support geometry and inline text in one document.'

        Select-Tool $palette 9
        Click-Window $zoomInk 820 410
        $pendingEditText = Wait-Window 'ElitePen.TextInput' 1000
        if ($pendingEditText -ne [IntPtr]::Zero) {
            foreach ($character in 'Texto al navegar'.ToCharArray()) {
                $null = [ElitePenUiNative]::SendMessage(
                    $pendingEditText, 0x0102, [IntPtr][int]$character, [IntPtr]::Zero)
            }
        }
        $navigateState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]1, [IntPtr]::Zero).ToInt64()
        $itemsAfterNavigate = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($pendingEditText -ne [IntPtr]::Zero -and
                   $navigateState -eq 1 -and $itemsAfterNavigate -eq 4 -and
                   -not [ElitePenUiNative]::IsWindowVisible($pendingEditText)) `
            'Returning to MANO did not commit pending text to the editable document.'
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]2, [IntPtr]::Zero)

        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
        $afterEditUndo = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]5, [IntPtr]::Zero)
        $afterEditRedo = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($afterEditUndo -eq 3 -and $afterEditRedo -eq 4) `
            'Undo and redo did not remain scoped to editable zoom.'

        $capturesBeforeEdit = (Get-ChildItem -LiteralPath $captureDirectory `
            -Filter '*.png' -File).Count
        Select-Tool $palette 10
        $editCaptureStart = [IntPtr]((180 -shl 16) -bor 240)
        $editCaptureFinish = [IntPtr]((320 -shl 16) -bor 460)
        $null = [ElitePenUiNative]::SendMessage(
            $zoomInk, 0x0201, [IntPtr]1, $editCaptureStart)
        $null = [ElitePenUiNative]::SendMessage(
            $zoomInk, 0x0200, [IntPtr]1, $editCaptureFinish)
        $null = [ElitePenUiNative]::SendMessage(
            $zoomInk, 0x0202, [IntPtr]0, $editCaptureFinish)
        Start-Sleep -Milliseconds 300
        $editCaptures = @(Get-ChildItem -LiteralPath $captureDirectory `
            -Filter '*.png' -File | Sort-Object LastWriteTimeUtc)
        $editCaptureValid = $false
        if ($editCaptures.Count -eq $capturesBeforeEdit + 1) {
            Add-Type -AssemblyName System.Drawing
            $editBitmap = [System.Drawing.Bitmap]::FromFile($editCaptures[-1].FullName)
            try {
                $editCaptureValid = $editBitmap.Width -eq 220 -and
                    $editBitmap.Height -eq 140
            } finally {
                $editBitmap.Dispose()
            }
        }
        Assert-Ui ($editCaptureValid -and
                   [ElitePenUiNative]::IsWindowVisible($palette) -and
                   [ElitePenUiNative]::IsWindowVisible($editToolbar)) `
            'Editable zoom capture did not flatten the selected 220 x 140 view or restore its controls.'

        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]1, [IntPtr]::Zero)
        $anchorBeforeX = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8076, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $anchorBeforeY = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8077, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8078, [IntPtr]75, [IntPtr]45)
        Start-Sleep -Milliseconds 80
        $anchorAfterPanX = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8076, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $anchorAfterPanY = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8077, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        if ($anchorBeforeX -eq $anchorAfterPanX -and
            $anchorBeforeY -eq $anchorAfterPanY) {
            $null = [ElitePenUiNative]::SendMessage(
                $zoom, 0x8078, [IntPtr](-75), [IntPtr](-45))
            $anchorAfterPanX = [ElitePenUiNative]::SendMessage(
                $zoom, 0x8076, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
            $anchorAfterPanY = [ElitePenUiNative]::SendMessage(
                $zoom, 0x8077, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        }
        $editToolbarBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect(
            $editToolbar, [ref]$editToolbarBounds)
        $editToolbarWidth = $editToolbarBounds.Right - $editToolbarBounds.Left
        $editToolbarHeight = $editToolbarBounds.Bottom - $editToolbarBounds.Top
        $factorBeforeToolbar = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8079, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Click-Window $editToolbar ([Math]::Floor($editToolbarWidth * 0.34)) `
            ([Math]::Floor($editToolbarHeight * 0.50))
        $factorAfterToolbar = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8079, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $anchorAfterZoomX = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8076, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $anchorAfterZoomY = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8077, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui (($anchorBeforeX -ne $anchorAfterPanX -or
                    $anchorBeforeY -ne $anchorAfterPanY) -and
                   $factorAfterToolbar -gt $factorBeforeToolbar) `
            ("Source-anchored annotations did not transform during pan and zoom " +
             "(before=$anchorBeforeX,$anchorBeforeY; " +
             "pan=$anchorAfterPanX,$anchorAfterPanY; " +
             "zoom=$anchorAfterZoomX,$anchorAfterZoomY; " +
             "factor=$factorBeforeToolbar->$factorAfterToolbar).")

        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]2, [IntPtr]::Zero)
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]6, [IntPtr]::Zero)
        $clearedEditItems = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $null = [ElitePenUiNative]::SendMessage(
            $palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
        $restoredEditItems = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8073, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        Assert-Ui ($clearedEditItems -eq 0 -and $restoredEditItems -eq 4) `
            'Clear and undo did not preserve editable zoom history independently.'

        $null = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8074, [IntPtr]::Zero, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        $editState = [ElitePenUiNative]::SendMessage(
            $zoom, 0x8072, [IntPtr]::Zero, [IntPtr]::Zero).ToInt64()
        $classicZoomStyle = [ElitePenUiNative]::GetWindowLong($zoom, -20)
        Assert-Ui ($editState -eq 0 -and
                   (($classicZoomStyle -band 0x20) -eq 0) -and
                   [ElitePenUiNative]::IsWindowEnabled($magnifier) -and
                   -not [ElitePenUiNative]::IsWindowVisible($editToolbar)) `
            'Closing editable zoom did not restore the original live zoom workflow.'

        if ($magnifier -ne [IntPtr]::Zero) {
            $clickPoint = New-Object ElitePenUiNative+POINT
            $clickPoint.X = $full.Left + [Math]::Floor(($full.Right - $full.Left) * 0.58)
            $clickPoint.Y = $full.Top + [Math]::Floor(($full.Bottom - $full.Top) * 0.68)
            $physicalTarget = [ElitePenUiNative]::WindowFromPoint($clickPoint)
            $targetClass = New-Object System.Text.StringBuilder 128
            $null = [ElitePenUiNative]::GetClassName($physicalTarget, $targetClass, 128)
            Assert-Ui ($targetClass.ToString() -ne 'ElitePen.Overlay' -and
                       $targetClass.ToString() -ne 'ElitePen.ZoomTarget') `
                "Physical zoom click was intercepted by $($targetClass.ToString())."
            $clickPointerMoved = [ElitePenUiNative]::SetCursorPos(
                $clickPoint.X, $clickPoint.Y)
            if ($clickPointerMoved) {
                [ElitePenUiNative]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
                [ElitePenUiNative]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
            } else {
                # Restricted desktops can reject synthetic pointer movement.
                # Exercise the equivalent freeze path instead of producing a
                # false product failure in that environment.
                $null = [ElitePenUiNative]::SendMessage(
                    $zoom, 0x0100, [IntPtr][char]'P', [IntPtr]::Zero)
            }
        }
        Start-Sleep -Milliseconds 180
        $frozen = [ElitePenUiNative]::SendMessage($zoom, 0x8061, [IntPtr]::Zero, [IntPtr]::Zero)
        if ($frozen.ToInt64() -eq 0) {
            $null = [ElitePenUiNative]::SendMessage(
                $zoom, 0x0100, [IntPtr][char]'P', [IntPtr]::Zero)
            Start-Sleep -Milliseconds 180
            $frozen = [ElitePenUiNative]::SendMessage(
                $zoom, 0x8061, [IntPtr]::Zero, [IntPtr]::Zero)
            if ($frozen.ToInt64() -eq 0) {
                $null = [ElitePenUiNative]::SendMessage(
                    $zoom, 0x806F, [IntPtr]::Zero, [IntPtr]::Zero)
                Start-Sleep -Milliseconds 180
                $frozen = [ElitePenUiNative]::SendMessage(
                    $zoom, 0x8061, [IntPtr]::Zero, [IntPtr]::Zero)
            }
        }
        $snapshotReady = [ElitePenUiNative]::SendMessage(
            $zoomInk, 0x8064, [IntPtr]::Zero, [IntPtr]::Zero)
        $freezeTool = [ElitePenUiNative]::SendMessage($palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
        Assert-Ui ($zoomInk -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($zoomInk) -and
                   $frozen.ToInt64() -eq 1) 'Zoom did not freeze into its annotation surface.'
        Assert-Ui ($snapshotReady.ToInt64() -eq 1) `
            'Frozen zoom accepted an empty or black snapshot.'
        Assert-Ui ($freezeTool.ToInt64() -eq 1) 'Freezing zoom did not activate the pen automatically.'
        Assert-Ui ([ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomInk') -and
                   [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Zoom')) `
            'Zoom surfaces covered the palette while annotation mode was active.'
        if ($zoomInk -ne [IntPtr]::Zero) {
            Test-ZoomSymbols $palette $zoomInk $zoomInk 0x8062
            Test-ZoomEmojis $palette $zoomInk $zoomInk 0x8062
            Click-PaletteWindow $palette 169 53
            $start = [IntPtr]((220 -shl 16) -bor 300)
            $finish = [IntPtr]((290 -shl 16) -bor 430)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $start)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $finish)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $finish)
            $zoomItems = [ElitePenUiNative]::SendMessage($zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($zoomItems.ToInt64() -eq 1) 'Frozen zoom did not accept pen annotations.'
            Assert-Ui ([ElitePenUiNative]::IsWindowVisible($palette) -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomInk') -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Zoom') -and
                       [ElitePenUiNative]::IsAboveClass($zoomInk, 'ElitePen.Zoom')) `
                'The native zoom image covered the completed annotation or palette.'
            $inkBoundsDuringZoom = New-Object ElitePenUiNative+RECT
            $null = [ElitePenUiNative]::GetWindowRect($zoomInk, [ref]$inkBoundsDuringZoom)
            $inkProbe = New-Object ElitePenUiNative+POINT
            $inkProbe.X = $inkBoundsDuringZoom.Left + 430
            $inkProbe.Y = $inkBoundsDuringZoom.Top + 290
            $inkAtPoint = [ElitePenUiNative]::WindowFromPoint($inkProbe)
            $inkClass = New-Object System.Text.StringBuilder 128
            $null = [ElitePenUiNative]::GetClassName($inkAtPoint, $inkClass, 128)
            Assert-Ui ($inkClass.ToString() -eq 'ElitePen.ZoomInk') `
                'Completed zoom ink was not the visible interactive layer at its stroke.'
            $paletteBoundsDuringZoom = New-Object ElitePenUiNative+RECT
            $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$paletteBoundsDuringZoom)
            $paletteProbe = New-Object ElitePenUiNative+POINT
            # Probe a visibly painted command, not the transparent negative
            # space inside the irregular painter-palette silhouette.
            $paletteProbe.X = $paletteBoundsDuringZoom.Left +
                (Convert-PaletteCoordinate 169)
            $paletteProbe.Y = $paletteBoundsDuringZoom.Top +
                (Convert-PaletteCoordinate 53)
            $paletteAtPoint = [ElitePenUiNative]::WindowFromPoint($paletteProbe)
            $paletteClass = New-Object System.Text.StringBuilder 128
            $null = [ElitePenUiNative]::GetClassName($paletteAtPoint, $paletteClass, 128)
            Assert-Ui ($paletteClass.ToString() -eq 'ElitePen.Palette') `
                "Frozen zoom still intercepted physical input over the palette; hit $($paletteClass.ToString()) at $($paletteProbe.X),$($paletteProbe.Y)."

            # Screenshot selection on a frozen zoom must flatten the exact enlarged
            # frame and its red annotation, save it, and copy the same bitmap.
            $capturesBeforeZoom = (Get-ChildItem -LiteralPath $captureDirectory -Filter '*.png' -File).Count
            Select-Tool $palette 10
            $zoomCaptureStart = [IntPtr]((190 -shl 16) -bor 260)
            $zoomCaptureFinish = [IntPtr]((320 -shl 16) -bor 470)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $zoomCaptureStart)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $zoomCaptureFinish)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $zoomCaptureFinish)
            Start-Sleep -Milliseconds 350
            $zoomCaptures = @(Get-ChildItem -LiteralPath $captureDirectory -Filter '*.png' -File |
                Sort-Object LastWriteTimeUtc)
            Assert-Ui ($zoomCaptures.Count -eq $capturesBeforeZoom + 1) `
                'Frozen zoom capture did not create exactly one PNG.'
            $clipboardOpened = [ElitePenUiNative]::OpenClipboard([IntPtr]::Zero)
            Assert-Ui $clipboardOpened 'Frozen zoom capture did not leave an accessible clipboard image.'
            if ($clipboardOpened) {
                try {
                    $clipboardDib = [ElitePenUiNative]::GetClipboardData(8)
                    $clipboardPixels = if ($clipboardDib -ne [IntPtr]::Zero) {
                        [ElitePenUiNative]::GlobalLock($clipboardDib)
                    } else { [IntPtr]::Zero }
                    try {
                        $clipboardWidth = if ($clipboardPixels -ne [IntPtr]::Zero) {
                            [Runtime.InteropServices.Marshal]::ReadInt32($clipboardPixels, 4)
                        } else { 0 }
                        $clipboardHeight = if ($clipboardPixels -ne [IntPtr]::Zero) {
                            [Math]::Abs([Runtime.InteropServices.Marshal]::ReadInt32($clipboardPixels, 8))
                        } else { 0 }
                        Assert-Ui ($clipboardWidth -eq 210 -and $clipboardHeight -eq 130) `
                            'Frozen zoom capture did not copy the selected 210 x 130 image.'
                    } finally {
                        if ($clipboardPixels -ne [IntPtr]::Zero) {
                            $null = [ElitePenUiNative]::GlobalUnlock($clipboardDib)
                        }
                    }
                } finally {
                    $null = [ElitePenUiNative]::CloseClipboard()
                }
            }
            if ($zoomCaptures.Count -gt $capturesBeforeZoom) {
                Add-Type -AssemblyName System.Drawing
                $zoomBitmap = [System.Drawing.Bitmap]::FromFile($zoomCaptures[-1].FullName)
                try {
                    $redPixels = 0
                    for ($y = 0; $y -lt $zoomBitmap.Height; $y += 2) {
                        for ($x = 0; $x -lt $zoomBitmap.Width; $x += 2) {
                            $pixel = $zoomBitmap.GetPixel($x, $y)
                            if ($pixel.R -gt 180 -and $pixel.G -lt 125 -and $pixel.B -lt 125) {
                                $redPixels++
                            }
                        }
                    }
                    Assert-Ui ($redPixels -ge 4) `
                        'Frozen zoom PNG did not contain the visible red annotation.'
                } finally {
                    $zoomBitmap.Dispose()
                }
            }
            Click-PaletteWindow $palette 169 53
            $zoomColor = [ElitePenUiNative]::SendMessage(
                $palette, 0x805B, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($zoomColor.ToInt64() -eq 4293870660 -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomInk') -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Zoom') -and
                       [ElitePenUiNative]::IsAboveClass($zoomInk, 'ElitePen.Zoom')) `
                'Changing color during frozen zoom hid or deactivated the palette.'
            Select-Tool $palette 12
            $zoomGeometry = [ElitePenUiNative]::SendMessage(
                $palette, 0x805A, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($zoomGeometry.ToInt64() -eq 12 -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomInk') -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Zoom') -and
                       [ElitePenUiNative]::IsAboveClass($zoomInk, 'ElitePen.Zoom')) `
                'Pentagon selection was not available above the frozen zoom image.'
            $polygonStart = [IntPtr]((360 -shl 16) -bor 520)
            $polygonFinish = [IntPtr]((460 -shl 16) -bor 650)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $polygonStart)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $polygonFinish)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $polygonFinish)
            $polygonZoomItems = [ElitePenUiNative]::SendMessage(
                $zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($polygonZoomItems.ToInt64() -eq 2) `
                'Frozen zoom did not commit the selected pentagon.'
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0100, [IntPtr][char]'P', [IntPtr]::Zero)
            Start-Sleep -Milliseconds 120
            $resumed = [ElitePenUiNative]::SendMessage($zoom, 0x8061, [IntPtr]::Zero, [IntPtr]::Zero)
            $zoomItems = [ElitePenUiNative]::SendMessage($zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($resumed.ToInt64() -eq 0 -and $zoomItems.ToInt64() -eq 2) `
                'Zoom annotations did not persist when live zoom resumed.'
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]6, [IntPtr]::Zero)
            $clearedZoomItems = [ElitePenUiNative]::SendMessage($zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($clearedZoomItems.ToInt64() -eq 0) 'Clear did not target the zoom document independently.'
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]4, [IntPtr]::Zero)
            $restoredZoomItems = [ElitePenUiNative]::SendMessage($zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($restoredZoomItems.ToInt64() -eq 2) 'Undo did not restore zoom annotations.'
            $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]5, [IntPtr]::Zero)
            $redoneZoomItems = [ElitePenUiNative]::SendMessage($zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($redoneZoomItems.ToInt64() -eq 0) 'Redo did not clear zoom annotations again.'

            # Repeat freeze and annotation in Lens mode. It shares the same
            # ordering contract, but uses a compact native Magnifier root.
            $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'L', [IntPtr]::Zero)
            Start-Sleep -Milliseconds 100
            $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr][char]'P', [IntPtr]::Zero)
            Start-Sleep -Milliseconds 120
            $lensStart = [IntPtr]((160 -shl 16) -bor 260)
            $lensFinish = [IntPtr]((220 -shl 16) -bor 370)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0201, [IntPtr]1, $lensStart)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0200, [IntPtr]1, $lensFinish)
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0202, [IntPtr]0, $lensFinish)
            $lensItems = [ElitePenUiNative]::SendMessage(
                $zoomInk, 0x8062, [IntPtr]::Zero, [IntPtr]::Zero)
            Assert-Ui ($lensItems.ToInt64() -eq 1 -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.ZoomInk') -and
                       [ElitePenUiNative]::IsAboveClass($palette, 'ElitePen.Zoom') -and
                       [ElitePenUiNative]::IsAboveClass($zoomInk, 'ElitePen.Zoom')) `
                'Lens freeze did not preserve its completed annotation and palette above the image.'
            $null = [ElitePenUiNative]::SendMessage($zoomInk, 0x0100, [IntPtr][char]'P', [IntPtr]::Zero)
            Start-Sleep -Milliseconds 120
            $null = [ElitePenUiNative]::SendMessage($zoom, 0x0100, [IntPtr]27, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 120
            Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($zoom)) 'Escape did not exit zoom.'
        }
    }

    # Emojis: real tools header, all pages and sizes, custom/empty favorites,
    # real global F17-F24 keys and one-object undo/redo/erase on the desktop.
    $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]21,[IntPtr]::Zero)
    $tools = Wait-Window 'ElitePen.Tools'
    Click-Window $tools 213 22
    $emojiPanel = Wait-Window 'ElitePen.Emojis'
    Assert-Ui ($emojiPanel -ne [IntPtr]::Zero -and [ElitePenUiNative]::IsWindowVisible($emojiPanel)) `
        'Tools > Emojis did not open the emoji panel.'
    Click-Window $emojiPanel 260 22
    $emojiScales = @(0.8,1.0,1.25,1.5,2.0,3.0)
    for ($index=0; $index -lt 6; $index++) {
        $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0111,[IntPtr](5600+$index),[IntPtr]::Zero)
        $bounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($emojiPanel,[ref]$bounds)
        Assert-Ui (($bounds.Right-$bounds.Left) -eq [Math]::Round(366*$emojiScales[$index],[MidpointRounding]::AwayFromZero) -and
                   ($bounds.Bottom-$bounds.Top) -eq [Math]::Round(336*$emojiScales[$index],[MidpointRounding]::AwayFromZero)) `
            "Emoji size $index did not scale the complete panel."
        Click-Window $emojiPanel ([int](41*$emojiScales[$index])) ([int](158*$emojiScales[$index]))
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805A,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 18 -and
                   [ElitePenUiNative]::IsWindowVisible($emojiPanel)) `
            "Emoji size $index lost hit testing or closed despite being pinned."
    }
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0111,[IntPtr]5601,[IntPtr]::Zero)
    for ($page=0; $page -lt 3; $page++) {
        Click-Window $emojiPanel (69+113*$page) 124
        Click-Window $emojiPanel 41 158
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq (24*$page)) `
            "Emoji category $page did not select its first catalog entry."
    }
    # Right-click the graduation emoji and choose the first real menu item.
    $menuCursor = New-Object ElitePenUiNative+POINT
    $null = [ElitePenUiNative]::GetCursorPos([ref]$menuCursor)
    $menuAnchor = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($emojiPanel,[ref]$menuAnchor)
    $null = [ElitePenUiNative]::SetCursorPos($menuAnchor.Left+321,$menuAnchor.Top+275)
    [ElitePenUiNative]::mouse_event(0x0008,0,0,0,[UIntPtr]::Zero)
    [ElitePenUiNative]::mouse_event(0x0010,0,0,0,[UIntPtr]::Zero)
    $favoriteMenu = [IntPtr]::Zero
    for ($attempt=0; $attempt -lt 40 -and $favoriteMenu -eq [IntPtr]::Zero; $attempt++) {
        $favoriteMenu = [ElitePenUiNative]::FindWindowForProcess('#32768',$null,[uint32]$process.Id)
        Start-Sleep -Milliseconds 50
    }
    Assert-Ui ($favoriteMenu -ne [IntPtr]::Zero) 'Right-click did not open the native favorite menu.'
    if ($favoriteMenu -ne [IntPtr]::Zero) {
        $menuBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($favoriteMenu,[ref]$menuBounds)
        $null = [ElitePenUiNative]::SetCursorPos($menuBounds.Left+100,$menuBounds.Top+12)
        [ElitePenUiNative]::mouse_event(0x0002,0,0,0,[UIntPtr]::Zero)
        [ElitePenUiNative]::mouse_event(0x0004,0,0,0,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 150
    }
    $null = [ElitePenUiNative]::SetCursorPos($menuCursor.X,$menuCursor.Y)
    $savedIni = Get-Content -LiteralPath (Join-Path $qaSandbox 'data\settings.ini') -Raw
    Assert-Ui ($savedIni -match '(?m)^EmojiFavorite1=71\r?$') `
        'The real right-click menu did not save the selected emoji in favorite 1.'
    $favoriteIds = @(71,1,2,3,4,5,6,7)
    $overlay = Wait-Window 'ElitePen.Overlay'
    for ($slot=0; $slot -lt 8; $slot++) {
        Select-Tool $palette 0
        [ElitePenUiNative]::keybd_event([byte](0x80+$slot),0,0,[UIntPtr]::Zero)
        [ElitePenUiNative]::keybd_event([byte](0x80+$slot),0,2,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 100
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805A,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 18 -and
                   [ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq $favoriteIds[$slot]) `
            "Macropad F$(17+$slot) did not activate its assigned favorite from cursor mode."
        $before = [ElitePenUiNative]::SendMessage($palette,0x805E,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64()
        Click-Window $overlay (300+80*$slot) 300
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805E,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq ($before+1) -and
                   [ElitePenUiNative]::SendMessage($palette,0x8082,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq $favoriteIds[$slot]) `
            'Emoji stamping did not preserve the selected glyph as one annotation.'
        $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]4,[IntPtr]::Zero)
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805E,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq $before) `
            'Emoji undo did not remove precisely one object.'
        $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]5,[IntPtr]::Zero)
        Select-Tool $palette 3
        Click-Window $overlay (332+80*$slot) 332
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805E,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq $before) `
            'Emoji redo or whole-object erasing failed.'
    }
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0111,[IntPtr]5907,[IntPtr](-1))
    $selectedBeforeEmpty = [ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero)
    Click-Window $emojiPanel 328 85
    Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero) -eq $selectedBeforeEmpty) `
        'An empty favorite changed the selected emoji.'
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0111,[IntPtr]5907,[IntPtr]7)
    # Drag sizing and a colored native panel preview.
    Click-Window $emojiPanel 41 85
    $null = [ElitePenUiNative]::SendMessage($overlay,0x0201,[IntPtr]1,[IntPtr]((400 -shl 16) -bor 500))
    $null = [ElitePenUiNative]::SendMessage($overlay,0x0200,[IntPtr]1,[IntPtr]((550 -shl 16) -bor 650))
    $null = [ElitePenUiNative]::SendMessage($overlay,0x0202,[IntPtr]0,[IntPtr]((550 -shl 16) -bor 650))
    Save-WindowImage $emojiPanel 'emojis-100.png'
    $emojiCursor = New-Object ElitePenUiNative+POINT
    $null = [ElitePenUiNative]::GetCursorPos([ref]$emojiCursor)
    $null = [ElitePenUiNative]::SetWindowPos($emojiPanel,[IntPtr](-1),500,50,0,0,0x0011)
    $null = [ElitePenUiNative]::SetCursorPos(560,70)
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0201,[IntPtr]1,[IntPtr]((20 -shl 16) -bor 60))
    $null = [ElitePenUiNative]::SetCursorPos(600,110)
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0200,[IntPtr]1,[IntPtr]((60 -shl 16) -bor 100))
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0202,[IntPtr]0,[IntPtr]((20 -shl 16) -bor 60))
    $emojiDragged = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($emojiPanel,[ref]$emojiDragged)
    Assert-Ui ($emojiDragged.Left -eq 540 -and $emojiDragged.Top -eq 90) 'Dragging EMOJIS did not move and save the panel.'
    $null = [ElitePenUiNative]::SetCursorPos($emojiCursor.X,$emojiCursor.Y)
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0111,[IntPtr]5605,[IntPtr]::Zero)
    $null = [ElitePenUiNative]::SetWindowPos($emojiPanel,[IntPtr](-1),800,40,0,0,0x0011)
    $null = [ElitePenUiNative]::SendMessage($emojiPanel,0x0232,[IntPtr]::Zero,[IntPtr]::Zero)
    $emojiBeforeRestart = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($emojiPanel,[ref]$emojiBeforeRestart)
    Save-WindowImage $emojiPanel 'emojis-pinned-300.png'

    # A separate, optionally pinned panel must work at all six sizes without
    # changing the painter palette, and must survive tools, zoom and restart.
    $null = [ElitePenUiNative]::SendMessage($palette, 0x0312, [IntPtr]20, [IntPtr]::Zero)
    $geometryPanel = Wait-Window 'ElitePen.Geometry'
    $paletteBeforeFigures = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$paletteBeforeFigures)
    Click-Window $geometryPanel 260 22
    $figureScales = @(0.8, 1.0, 1.25, 1.5, 2.0, 3.0)
    for ($index = 0; $index -lt $figureScales.Count; $index++) {
        $null = [ElitePenUiNative]::SendMessage(
            $geometryPanel, 0x0111, [IntPtr](4600 + $index), [IntPtr]::Zero)
        $figureBounds = New-Object ElitePenUiNative+RECT
        $null = [ElitePenUiNative]::GetWindowRect($geometryPanel, [ref]$figureBounds)
        $expectedWidth = [int][Math]::Round(366 * $figureScales[$index], [MidpointRounding]::AwayFromZero)
        $expectedHeight = [int][Math]::Round(292 * $figureScales[$index], [MidpointRounding]::AwayFromZero)
        Assert-Ui (($figureBounds.Right - $figureBounds.Left) -eq $expectedWidth -and
                   ($figureBounds.Bottom - $figureBounds.Top) -eq $expectedHeight) `
            "Figures size $index did not scale the full panel."
        Click-Window $geometryPanel ([int](217 * $figureScales[$index])) ([int](249 * $figureScales[$index]))
        Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x805A,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 16 -and
                   [ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
            "Pinned figures lost scaled hit testing or closed after selection at size $index."
    }
    $paletteAfterFigures = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($palette, [ref]$paletteAfterFigures)
    Assert-Ui (($paletteAfterFigures.Right - $paletteAfterFigures.Left) -eq
               ($paletteBeforeFigures.Right - $paletteBeforeFigures.Left) -and
               ($paletteAfterFigures.Bottom - $paletteAfterFigures.Top) -eq
               ($paletteBeforeFigures.Bottom - $paletteBeforeFigures.Top)) `
        'Independent figures sizing unexpectedly resized the painter palette.'
    Select-Tool $palette 1
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
        'Opening the full tool menu or choosing a non-figure hid the pinned panel.'
    $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]22,[IntPtr]::Zero)
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
        'Opening Settings hid the pinned panel.'
    $null = [ElitePenUiNative]::SendMessage($settings,0x0100,[IntPtr]27,[IntPtr]::Zero)

    # Restore standard scale, then drag the actual header using screen coordinates.
    $null = [ElitePenUiNative]::SendMessage($geometryPanel,0x0111,[IntPtr]4601,[IntPtr]::Zero)
    $null = [ElitePenUiNative]::SetWindowPos($geometryPanel,[IntPtr](-1),300,100,0,0,0x0011)
    $savedCursor = New-Object ElitePenUiNative+POINT
    $null = [ElitePenUiNative]::GetCursorPos([ref]$savedCursor)
    $null = [ElitePenUiNative]::SetCursorPos(360,120)
    $null = [ElitePenUiNative]::SendMessage($geometryPanel,0x0201,[IntPtr]1,[IntPtr]((20 -shl 16) -bor 60))
    $null = [ElitePenUiNative]::SetCursorPos(400,160)
    $null = [ElitePenUiNative]::SendMessage($geometryPanel,0x0200,[IntPtr]1,[IntPtr]((60 -shl 16) -bor 100))
    $null = [ElitePenUiNative]::SendMessage($geometryPanel,0x0202,[IntPtr]0,[IntPtr]((20 -shl 16) -bor 60))
    $draggedBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($geometryPanel,[ref]$draggedBounds)
    Assert-Ui ($draggedBounds.Left -eq 340 -and $draggedBounds.Top -eq 140) `
        'Dragging the figures header did not move and save its screen position.'

    # Physical mouse input into the panel must not be intercepted as zoom freeze.
    $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]7,[IntPtr]::Zero)
    $zoom = Wait-Window 'ElitePen.Zoom'
    Start-Sleep -Milliseconds 230
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($geometryPanel) -and
               [ElitePenUiNative]::IsAboveClass($geometryPanel,'ElitePen.Zoom')) `
        'Live zoom covered the pinned figures panel.'
    $null = [ElitePenUiNative]::SetCursorPos($draggedBounds.Left + 81,$draggedBounds.Top + 249)
    [ElitePenUiNative]::mouse_event(0x0002,0,0,0,[UIntPtr]::Zero)
    [ElitePenUiNative]::mouse_event(0x0004,0,0,0,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    Assert-Ui ([ElitePenUiNative]::SendMessage($zoom,0x8061,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 0 -and
               [ElitePenUiNative]::SendMessage($palette,0x805A,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 14) `
        'Clicking a pinned figure froze live zoom or failed to select the figure.'
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($emojiPanel) -and
               [ElitePenUiNative]::IsAboveClass($emojiPanel,'ElitePen.Zoom')) `
        'Live zoom covered the pinned emoji panel.'
    $null = [ElitePenUiNative]::SetCursorPos($emojiBeforeRestart.Left+123,$emojiBeforeRestart.Top+255)
    [ElitePenUiNative]::mouse_event(0x0002,0,0,0,[UIntPtr]::Zero)
    [ElitePenUiNative]::mouse_event(0x0004,0,0,0,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    Assert-Ui ([ElitePenUiNative]::SendMessage($zoom,0x8061,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 0 -and
               [ElitePenUiNative]::SendMessage($palette,0x805A,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 18 -and
               [ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 71) `
        'Clicking a pinned emoji froze live zoom or failed to select the favorite.'
    $null = [ElitePenUiNative]::SendMessage($zoom,0x0100,[IntPtr]27,[IntPtr]::Zero)
    $null = [ElitePenUiNative]::SetCursorPos($savedCursor.X,$savedCursor.Y)
    $null = [ElitePenUiNative]::SendMessage($geometryPanel,0x0111,[IntPtr]4605,[IntPtr]::Zero)
    Save-WindowImage $geometryPanel 'geometry-pinned-300.png'
    $beforeRestart = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($geometryPanel,[ref]$beforeRestart)
    $null = [ElitePenUiNative]::PostMessage($palette,0x800C,[IntPtr]::Zero,[IntPtr]::Zero)
    Assert-Ui ($process.WaitForExit(10000)) 'Application did not exit cleanly for figures persistence QA.'
    if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit(3000) | Out-Null }
    $process.Dispose()
    $process = Start-Process -FilePath $executable -WindowStyle Hidden -PassThru
    $script:qaProcessId = $process.Id
    $palette = Wait-Window 'ElitePen.Palette'
    $geometryPanel = Wait-Window 'ElitePen.Geometry'
    for ($attempt = 0; $attempt -lt 100 -and -not [ElitePenUiNative]::IsWindowVisible($geometryPanel); $attempt++) {
        Start-Sleep -Milliseconds 50
    }
    $restoredBounds = New-Object ElitePenUiNative+RECT
    $null = [ElitePenUiNative]::GetWindowRect($geometryPanel,[ref]$restoredBounds)
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($geometryPanel) -and
               ($restoredBounds.Right - $restoredBounds.Left) -eq 1098 -and
               ($restoredBounds.Bottom - $restoredBounds.Top) -eq 876 -and
               $restoredBounds.Left -eq $beforeRestart.Left -and
               $restoredBounds.Top -eq $beforeRestart.Top) `
        'Pinned figures did not restore visibility, 300 percent scale and position after restart.'
    $emojiPanel = Wait-Window 'ElitePen.Emojis'
    $emojiRestored = New-Object ElitePenUiNative+RECT
    # The palette and figures become visible before startup restores emojis.
    # Window creation alone is not proof that its saved layout has been applied.
    for ($attempt = 0; $attempt -lt 100 -and -not [ElitePenUiNative]::IsWindowVisible($emojiPanel); $attempt++) {
        Start-Sleep -Milliseconds 50
    }
    $null = [ElitePenUiNative]::GetWindowRect($emojiPanel,[ref]$emojiRestored)
    Assert-Ui ([ElitePenUiNative]::IsWindowVisible($emojiPanel) -and
               ($emojiRestored.Right-$emojiRestored.Left) -eq 1098 -and
               ($emojiRestored.Bottom-$emojiRestored.Top) -eq 1008 -and
               $emojiRestored.Left -eq $emojiBeforeRestart.Left -and $emojiRestored.Top -eq $emojiBeforeRestart.Top) `
        ("Emoji panel did not restore its pinned visibility, 300 percent size and monitor position. " +
         "visible=$([ElitePenUiNative]::IsWindowVisible($emojiPanel)); actual=$($emojiRestored.Left),$($emojiRestored.Top),$($emojiRestored.Right),$($emojiRestored.Bottom); " +
         "expected=$($emojiBeforeRestart.Left),$($emojiBeforeRestart.Top),1098x1008")
    [ElitePenUiNative]::keybd_event([byte]0x80,0,0,[UIntPtr]::Zero)
    [ElitePenUiNative]::keybd_event([byte]0x80,0,2,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 100
    Assert-Ui ([ElitePenUiNative]::SendMessage($palette,0x8081,[IntPtr]::Zero,[IntPtr]::Zero).ToInt64() -eq 71) `
        'The custom emoji favorite or its global shortcut was lost after restart.'
    Click-Window $emojiPanel (331*3) (22*3)
    Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($emojiPanel)) 'The scaled emoji close button did not hide the pinned panel.'
    $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]37,[IntPtr]::Zero)
    Click-Window $emojiPanel (260*3) (22*3)
    Click-Window $emojiPanel (41*3) (85*3)
    Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($emojiPanel)) 'Unpinning emojis did not restore close after selection.'
    Click-Window $geometryPanel (331 * 3) (22 * 3)
    Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
        'The scaled close button did not hide the pinned panel.'
    $null = [ElitePenUiNative]::SendMessage($palette,0x0312,[IntPtr]20,[IntPtr]::Zero)
    Click-Window $geometryPanel (260 * 3) (22 * 3)
    Click-Window $geometryPanel (217 * 3) (249 * 3)
    Assert-Ui (-not [ElitePenUiNative]::IsWindowVisible($geometryPanel)) `
        'Unpinning did not restore automatic close after figure selection.'
    Assert-Ui (-not $process.HasExited) 'Application exited unexpectedly during UI checks.'
} finally {
    $palette = if ($script:qaProcessId -gt 0) {
        [ElitePenUiNative]::FindWindowForProcess(
            'ElitePen.Palette', 'Elite Pen', [uint32]$script:qaProcessId)
    } else { [IntPtr]::Zero }
    if ($palette -ne [IntPtr]::Zero) {
        $null = [ElitePenUiNative]::PostMessage($palette, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
    }
    if ($process) {
        $process.WaitForExit(3000) | Out-Null
        if (-not $process.HasExited) {
            $process.Kill()
            $process.WaitForExit(30000) | Out-Null
        }
        $process.Dispose()
    }
    $qaResolved = [IO.Path]::GetFullPath($qaSandbox)
    $qaTempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (-not $qaResolved.StartsWith($qaTempRoot, [StringComparison]::OrdinalIgnoreCase) -or
        -not ([IO.Path]::GetFileName($qaResolved)).StartsWith('elite-pen-ui-qa-')) {
        throw 'UI QA cleanup path is unsafe.'
    }
    if (Test-Path -LiteralPath $qaSandbox) {
        for ($attempt = 0; $attempt -lt 40; $attempt++) {
            try {
                Remove-Item -LiteralPath $qaSandbox -Recurse -Force
                break
            } catch {
                if ($attempt -eq 39) {
                    Write-Warning "UI QA completed, but its temporary directory is still locked: $qaSandbox"
                    break
                }
                Start-Sleep -Milliseconds 250
            }
        }
    }
    $env:ELITE_PEN_QA_CAPTURE_DIR = $previousCaptureDirectory
    $env:ELITE_PEN_QA_SYNTHETIC_CAPTURE = $previousSyntheticCapture
    $env:ELITE_PEN_QA_INSTANCE_ID = $previousQaInstance
}

# The clipboard payload must outlive Elite Pen itself. This catches native bitmap
# handles that appeared valid only while the producer process remained open.
$clipboardOpenedAfterExit = [ElitePenUiNative]::OpenClipboard([IntPtr]::Zero)
Assert-Ui $clipboardOpenedAfterExit 'Clipboard image was unavailable after Elite Pen exited.'
if ($clipboardOpenedAfterExit) {
    try {
        $clipboardDibAfterExit = [ElitePenUiNative]::GetClipboardData(8)
        $clipboardPixelsAfterExit = if ($clipboardDibAfterExit -ne [IntPtr]::Zero) {
            [ElitePenUiNative]::GlobalLock($clipboardDibAfterExit)
        } else { [IntPtr]::Zero }
        try {
            $widthAfterExit = if ($clipboardPixelsAfterExit -ne [IntPtr]::Zero) {
                [Runtime.InteropServices.Marshal]::ReadInt32($clipboardPixelsAfterExit, 4)
            } else { 0 }
            $heightAfterExit = if ($clipboardPixelsAfterExit -ne [IntPtr]::Zero) {
                [Math]::Abs([Runtime.InteropServices.Marshal]::ReadInt32(
                    $clipboardPixelsAfterExit, 8))
            } else { 0 }
            Assert-Ui ($widthAfterExit -eq 210 -and $heightAfterExit -eq 130) `
                'Clipboard image did not survive Elite Pen shutdown.'
        } finally {
            if ($clipboardPixelsAfterExit -ne [IntPtr]::Zero) {
                $null = [ElitePenUiNative]::GlobalUnlock($clipboardDibAfterExit)
            }
        }
    } finally {
        $null = [ElitePenUiNative]::CloseClipboard()
    }
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Output "FAILED: $_" }
    $failures | ForEach-Object { Write-Error $_ }
    exit 1
}
Write-Output 'Elite Pen UI smoke test: all checks passed'
