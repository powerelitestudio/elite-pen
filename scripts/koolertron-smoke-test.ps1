[CmdletBinding()]
param([string]$ExecutablePath, [switch]$SkipRealKeys)
# Checks the Koolertron HCY-K016 profile with an isolated portable copy: migration, a second launch
# (what K14 does), lost settings, a busy key, the Settings section and the real key codes. Close the
# installed Elite Pen first: it holds the same combinations. The device's keys are never reprogrammed.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $ExecutablePath) { $ExecutablePath = Join-Path $repoRoot 'build\release\Elite Pen.exe' }
if (Get-Process 'Elite Pen' -ErrorAction SilentlyContinue) { throw 'Close Elite Pen before running this check.' }
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class KeypadNative {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
 public delegate bool Callback(IntPtr w, IntPtr data);
 [DllImport("user32.dll")] static extern bool EnumWindows(Callback c, IntPtr p);
 [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr w, Callback c, IntPtr p);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint pid);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr w, StringBuilder t, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr w, uint m, IntPtr a, StringBuilder b);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr p);
 [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr w, uint m, IntPtr a, IntPtr b, uint f, uint t, out IntPtr r);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr w, uint m, IntPtr a, IntPtr b);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr w);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out RECT r);
 [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr w, int id);
 [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr w, IntPtr dc, uint flags);
 [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr w, int id, uint modifiers, uint key);
 [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr w, int id);
 [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr data);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr w);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("dwmapi.dll")] public static extern int DwmFlush();
 public static string Text(IntPtr w) { var t = new StringBuilder(4096); SendMessageW(w, 0x000D, (IntPtr)4096, t); return t.ToString(); }
 public static string AllText(IntPtr w) { var all = new StringBuilder(); EnumChildWindows(w, (c, p) => { all.AppendLine(Text(c)); return true; }, IntPtr.Zero); return all.ToString(); }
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
$null = [KeypadNative]::SetThreadDpiAwarenessContext([IntPtr](-4))
$captures = Join-Path $repoRoot 'artifacts\qa\koolertron-captures'
New-Item -ItemType Directory -Force -Path $captures | Out-Null
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('elite-pen-koolertron-' + [Guid]::NewGuid().ToString('N'))
$data = Join-Path $sandbox 'data'
New-Item -ItemType Directory -Path $data | Out-Null
$exe = Join-Path $sandbox 'Elite Pen.exe'
Copy-Item -LiteralPath $ExecutablePath -Destination $exe
Set-Content -LiteralPath (Join-Path $sandbox 'portable.flag') -Value 'Isolated Koolertron QA' -Encoding ascii
$ini = Join-Path $data 'settings.ini'; $profileFile = Join-Path $data 'koolertron-profile.ini'; $log = Join-Path $data 'hotkeys.log'

# Number, settings key, saved binding, tool it selects, modifiers and virtual key.
$keys = @(
    @(1, 'HotkeyLine', '0,124', 4), @(2, 'HotkeyArrow', '0,125', 7), @(3, 'HotkeyCurvedArrow', '0,126', 8),
    @(4, 'HotkeyCurvedArrowDown', '0,127', 25), @(5, 'HotkeyTriangle', '0,128', 21), @(6, 'HotkeyEllipse', '0,129', 6),
    @(7, 'HotkeyRectangle', '0,130', 5), @(8, 'HotkeyPentagon', '0,131', 12), @(9, 'HotkeyCross', '0,132', 14),
    @(10, 'HotkeyCheckmark', '0,133', 15), @(11, 'HotkeyWarning', '0,134', 16), @(12, 'HotkeyProhibition', '0,135', 17),
    @(13, 'HotkeyText', '6,84', 9), @(15, 'HotkeyScreenshot', '6,122', 10), @(16, 'HotkeyBoardBackground', '6,123', -1))

$failures = [Collections.Generic.List[string]]::new(); $script:checks = 0
function Check([bool]$Condition, [string]$Message) {
    $script:checks++
    if (-not $Condition) { $failures.Add($Message); Write-Output "FAIL: $Message" }
}
function Find([string]$Class) {
    for ($n = 0; $n -lt 120; $n++) {
        $window = [KeypadNative]::Find([uint32]$script:app.Id, $Class)
        if ($window -ne [IntPtr]::Zero) { return $window }
        Start-Sleep -Milliseconds 50
    }
    throw "Missing $Class"
}
function Send([IntPtr]$Window, [uint32]$Message, [long]$W = 0, [long]$L = 0) {
    $result = [IntPtr]::Zero
    if ([KeypadNative]::SendMessageTimeout($Window, $Message, [IntPtr]$W, [IntPtr]$L, 2, 7000, [ref]$result) -eq [IntPtr]::Zero) {
        throw "UI command timed out: $Message"
    }
    return $result.ToInt64()
}
function Start-App {
    $script:app = Start-Process -FilePath $exe -PassThru
    $script:palette = Find 'ElitePen.Palette'
    $null = Send $script:palette 0x805A
}
function Stop-App {
    $null = [KeypadNative]::PostMessage($script:palette, 0x800C, [IntPtr]::Zero, [IntPtr]::Zero)
    Check ($script:app.WaitForExit(15000) -and $script:app.ExitCode -eq 0) 'Application exits cleanly'
}
function Saved([string]$Path = $ini) {
    $values = @{}
    foreach ($line in [IO.File]::ReadAllLines($Path)) { $at = $line.IndexOf('='); if ($at -gt 0) { $values[$line.Substring(0, $at)] = $line.Substring($at + 1) } }
    return $values
}
function Whole-Map { $saved = Saved; return -not ($keys | Where-Object { $saved[$_[1]] -ne $_[2] }) }
function Click([int]$Id) { $null = [KeypadNative]::PostMessage([KeypadNative]::GetDlgItem($settings, $Id), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero) }
function Settle { Start-Sleep -Milliseconds 250; $null = Send $script:palette 0x805A }
# Answers the confirmation and returns what it said.
function Answer([int]$Button) {
    $dialog = Find '#32770'; Start-Sleep -Milliseconds 150
    $text = [KeypadNative]::AllText($dialog)
    $null = [KeypadNative]::PostMessage($dialog, 0x0111, [IntPtr]$Button, [IntPtr]::Zero); Settle
    return $text
}
function No-Dialog { return [KeypadNative]::Find([uint32]$script:app.Id, '#32770') -eq [IntPtr]::Zero }
function Panel { return [KeypadNative]::Text([KeypadNative]::GetDlgItem($settings, 4106)) }
# Renders only the given window: copying the screen could save whatever covers it.
function Save-Window([IntPtr]$Window, [string]$Name) {
    $null = [KeypadNative]::DwmFlush()
    $area = [KeypadNative+RECT]::new(); $null = [KeypadNative]::GetWindowRect($Window, [ref]$area)
    $image = [Drawing.Bitmap]::new([int]($area.Right - $area.Left), [int]($area.Bottom - $area.Top))
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $dc = $graphics.GetHdc()
        try { Check ([KeypadNative]::PrintWindow($Window, $dc, 2)) "Window image $Name is available" } finally { $graphics.ReleaseHdc($dc) }
        $image.Save((Join-Path $captures $Name), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $image.Dispose() }
}
function Press([int[]]$Modifiers, [int]$Key) {
    foreach ($modifier in $Modifiers) { [KeypadNative]::keybd_event([byte]$modifier, 0, 0, [UIntPtr]::Zero) }
    [KeypadNative]::keybd_event([byte]$Key, 0, 0, [UIntPtr]::Zero); [KeypadNative]::keybd_event([byte]$Key, 0, 2, [UIntPtr]::Zero)
    foreach ($modifier in $Modifiers) { [KeypadNative]::keybd_event([byte]$modifier, 0, 2, [UIntPtr]::Zero) }
    Start-Sleep -Milliseconds 90
}

$previous = @($env:ELITE_PEN_QA_INSTANCE_ID, $env:ELITE_PEN_BOARD_QA, $env:ELITE_PEN_QA_REAL_HOTKEYS)
$env:ELITE_PEN_QA_INSTANCE_ID = [Guid]::NewGuid().ToString('N'); $env:ELITE_PEN_BOARD_QA = '1'; $env:ELITE_PEN_QA_REAL_HOTKEYS = '1'
$script:app = $null; $occupied = $false
try {
    # An installation from before the profile, with the approved map only in settings.ini.
    $before = "[ElitePen]`r`nHotkeySchemeVersion=2`r`nExcludePaletteFromCapture=0`r`nStartInInteractMode=1`r`nHasPalettePosition=1`r`nPaletteX=60`r`nPaletteY=60`r`nCustomColors=#FF69B4;#A52A2A`r`n" +
        (($keys | ForEach-Object { "$($_[1])=$($_[2])" }) -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText($ini, $before)
    Start-App; Settle
    $stored = Saved $profileFile
    Check ($stored['Enabled'] -eq '1' -and $stored['K1'] -eq '0,124' -and $stored['K16'] -eq '6,123' -and -not $stored.ContainsKey('K14')) 'The map in use becomes the profile'
    Check (Whole-Map) 'Migration keeps settings.ini as it was'
    Check ((Send $palette 0x806C) -eq 1) 'Every combination registers once'

    # K14 while Elite Pen is open: this is what replaced the settings with factory values.
    $hash = (Get-FileHash -LiteralPath $ini).Hash
    $second = Start-Process -FilePath $exe -PassThru
    Check ($second.WaitForExit(10000)) 'A second launch ends by itself'
    Check ((Get-FileHash -LiteralPath $ini).Hash -eq $hash) 'A second launch leaves the settings untouched'

    if (-not $SkipRealKeys) {
        foreach ($key in $keys | Where-Object { $_[3] -ge 0 }) {
            $modifiers, $code = $key[2].Split(',')
            Press $(if ($modifiers -eq '6') { @(0x11, 0x10) } else { @() }) ([int]$code)
            Check ((Send $palette 0x805A) -eq $key[3]) "K$($key[0]) selects its tool"
        }
        # K16 belongs to the editable board and does nothing outside it.
        $null = Send $palette 0x0312 1
    }
    $null = Send $palette 0x0312 70; $board = Find 'ElitePenBoardWindow'; Start-Sleep -Milliseconds 400
    if (-not $SkipRealKeys) {
        $null = [KeypadNative]::SetForegroundWindow($board); Start-Sleep -Milliseconds 150
        if ([KeypadNative]::GetForegroundWindow() -eq $board) {
            $first = Send $board 0x80D2
            Press @(0x11, 0x10) 0x7B; $changed = Send $board 0x80D2
            Press @(0x11, 0x10) 0x7B
            Check ($changed -ne $first -and (Send $board 0x80D2) -eq $first) 'K16 alternates the board background both ways'
            Press @() 0x80; Check ((Send $board 0x80F2) -eq 21) 'K5 selects the triangle inside the board'
        } else { Write-Output 'SKIPPED: Windows did not bring the board to the front; K16 was not pressed.' }
    }
    $null = [KeypadNative]::PostMessage($board, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero); Settle

    # Settings > Shortcuts > Koolertron profile.
    $null = Send $palette 0x0312 22; $settings = Find 'ElitePen.Settings'
    Click 4102; Settle; Save-Window $settings 'atajos.png'
    Click 4301; Settle; Save-Window $settings 'perfil-completo.png'
    Check ([KeypadNative]::IsWindowVisible([KeypadNative]::GetDlgItem($settings, 4304)) -and
           -not [KeypadNative]::IsWindowVisible([KeypadNative]::GetDlgItem($settings, 4300))) 'The section shows its own controls'
    Check ((Panel).StartsWith('Perfil Koolertron activo.') -and (Panel).Contains('K5 Triángulo: F17.')) 'The section describes the map in use'
    Click 4304; Settle
    Check ((No-Dialog) -and (Whole-Map)) 'Restoring an intact map needs no confirmation'

    $null = Send $board 0x80FD 70 0                       # Triangle: switched off on purpose
    $null = Send $board 0x80FD 12 ((82 -shl 16) -bor 3)   # Rectangle: Ctrl+Alt+R
    $null = Send $board 0x80FD 8 ((80 -shl 16) -bor 3)    # Pen, outside the keypad: Ctrl+Alt+P
    Click 4302; Settle; Click 4301; Settle; Save-Window $settings 'perfil-personalizado.png'
    Check ((Saved $profileFile)['K5'] -eq 'off' -and (Saved)['HotkeyRectangle'] -eq '3,82') 'A disabled key and a personal combination are saved'
    Click 4304; $text = Answer 7
    Check ($text.Contains('K5') -and $text.Contains('Triángulo') -and $text.Contains('K7') -and -not $text.Contains('Lapiz') -and
           (Saved)['HotkeyTriangle'] -eq '0,0') 'Restoring asks first, names both keys and respects No'
    Click 4304; $null = Answer 6
    Check ((Whole-Map) -and (Saved)['HotkeyPen'] -eq '3,80') 'Restoring returns the map and leaves other shortcuts alone'
    Click 4303; Settle
    Check ((Saved $profileFile)['Enabled'] -eq '0' -and (Saved)['HotkeyLine'] -eq '0,0' -and (Saved)['HotkeyText'] -eq '6,84') 'Switching off frees the keypad combinations'
    Save-Window $settings 'perfil-inactivo.png'
    Click 4303; Settle; Check (Whole-Map) 'Switching on again needs no question and returns the map'
    Click 4302; Settle; Click 4300; $text = Answer 6
    Check ($text.Contains('Lapiz') -and (Whole-Map) -and (Saved)['HotkeyPen'] -eq '0,0') 'A general reset asks and keeps the keypad'
    Check ([IO.File]::ReadAllText($log).Contains('restablecer los atajos generales | HotkeyPen 3,80 -> 0,0')) 'The log names the operation that emptied a shortcut'
    Stop-App

    # The state found on 23, 25 and 29 December: fourteen empty shortcuts.
    $wiped = [IO.File]::ReadAllText($ini)
    foreach ($key in $keys | Where-Object { $_[0] -ne 13 }) { $wiped = $wiped.Replace("$($key[1])=$($key[2])", "$($key[1])=0,0") }
    [IO.File]::WriteAllText($ini, $wiped)
    Check (@($keys | Where-Object { (Saved)[$_[1]] -eq '0,0' }).Count -eq 14) 'The fixture has the fourteen empty shortcuts'

    # At the same time, another program holds K1's combination.
    $occupied = [KeypadNative]::RegisterHotKey([IntPtr]::Zero, 1, 0, 0x7C)
    Check $occupied 'The test holds F13'
    Start-App; Settle
    Check (Whole-Map) 'Lost shortcuts return from the profile on the next start'
    Check ([IO.File]::ReadAllText($log).Contains('recuperar desde el perfil Koolertron')) 'The recovery is logged'
    Check ((Send $palette 0x806C) -eq 0 -and [IO.File]::ReadAllText($log).Contains('K1 · Línea (F13)')) 'The busy key, action and combination are named'
    Check ((Saved)['HotkeyLine'] -eq '0,124' -and (Saved $profileFile)['K1'] -eq '0,124') 'The busy shortcut stays saved'
    if (-not $SkipRealKeys) {
        Press @() 0x80; Check ((Send $palette 0x805A) -eq 21) 'The other keys keep working while one is busy'
        $null = Send $palette 0x0312 1
    }
    $null = Send $palette 0x0312 22; $settings = Find 'ElitePen.Settings'; Click 4102; Settle; Click 4301; Settle
    Check ((Panel).Contains('K1 Línea: F13 (ocupada).')) 'The section marks the busy key'
    Save-Window $settings 'perfil-ocupada.png'
    $null = [KeypadNative]::UnregisterHotKey([IntPtr]::Zero, 1); $occupied = $false
    Stop-App
    Start-App; Settle
    Check ((Send $palette 0x806C) -eq 1 -and (Whole-Map)) 'Once freed, the saved key works again'
    Stop-App
} finally {
    if ($occupied) { $null = [KeypadNative]::UnregisterHotKey([IntPtr]::Zero, 1) }
    if ($script:app -and -not $script:app.HasExited) { $script:app.Kill(); $null = $script:app.WaitForExit(3000) }
    $env:ELITE_PEN_QA_INSTANCE_ID = $previous[0]; $env:ELITE_PEN_BOARD_QA = $previous[1]; $env:ELITE_PEN_QA_REAL_HOTKEYS = $previous[2]
    if (Test-Path -LiteralPath $log) { Copy-Item -LiteralPath $log -Destination (Join-Path $captures 'hotkeys.log') -Force }
    if ([IO.Path]::GetFileName($sandbox) -like 'elite-pen-koolertron-*') { Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue }
}
if ($failures.Count) { throw "$($failures.Count) of $script:checks Koolertron checks failed" }
Write-Output "$script:checks Koolertron checks passed. Evidence: $captures"
