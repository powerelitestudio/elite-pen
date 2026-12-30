[CmdletBinding()]
param(
    # Omite la prueba de interfaz, que mueve el puntero: instala, compara y desinstala.
    [switch]$SkipUi
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$version = (Get-Content -LiteralPath (Join-Path $repoRoot 'VERSION') -Raw).Trim()
$installer = Join-Path $repoRoot "dist\installer\Elite Pen Setup $version.exe"
$target = Join-Path $repoRoot 'artifacts\qa\installer-smoke'
$log = Join-Path $repoRoot 'artifacts\qa\installer-smoke.log'
$resolvedRepo = [IO.Path]::GetFullPath($repoRoot).TrimEnd('\') + '\'
$resolvedTarget = [IO.Path]::GetFullPath($target)
if (-not $resolvedTarget.StartsWith($resolvedRepo, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Unsafe installer test target: $resolvedTarget"
}
if (-not (Test-Path -LiteralPath $installer)) { throw "Missing installer: $installer" }
if (Get-Process -Name 'Elite Pen' -ErrorAction SilentlyContinue) {
    throw 'Close Elite Pen before running the installer smoke test.'
}
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $log) | Out-Null
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

# The installer keeps its real AppId, so this test would replace and then remove the
# shortcuts and uninstall entry of a copy already installed for the current user.
$uninstallKey = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\{A6182B1A-4B96-4E6C-AE4F-C3B56D952CEE}_is1'
$backup = Join-Path $repoRoot ('artifacts\qa\installer-backup-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup | Out-Null
$shortcuts = @(
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Power Elite Studio\Elite Pen.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Elite Pen.lnk')
)
for ($index = 0; $index -lt $shortcuts.Count; $index++) {
    if (Test-Path -LiteralPath $shortcuts[$index]) {
        Copy-Item -LiteralPath $shortcuts[$index] -Destination (Join-Path $backup "$index.lnk")
    }
}

function Invoke-Reg([string]$Arguments) {
    # reg.exe reports success on stderr, which Windows PowerShell 5.1 treats as an error.
    $reg = Start-Process -FilePath 'reg.exe' -ArgumentList $Arguments -PassThru -Wait -WindowStyle Hidden
    if ($reg.ExitCode -ne 0) { throw "reg.exe failed with $($reg.ExitCode): $Arguments" }
}

function Restore-ExistingInstallation {
    for ($index = 0; $index -lt $shortcuts.Count; $index++) {
        $saved = Join-Path $backup "$index.lnk"
        if (-not (Test-Path -LiteralPath $saved)) { continue }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $shortcuts[$index]) | Out-Null
        Copy-Item -LiteralPath $saved -Destination $shortcuts[$index] -Force
    }
    if ($hadUninstallKey) {
        if (Test-Path -LiteralPath "Registry::$uninstallKey") { Invoke-Reg "delete `"$uninstallKey`" /f" }
        Invoke-Reg "import `"$backup\uninstall.reg`""
        Invoke-Reg "export `"$uninstallKey`" `"$backup\restored.reg`" /y"
        if ((Get-FileHash -LiteralPath "$backup\uninstall.reg").Hash -ne
            (Get-FileHash -LiteralPath "$backup\restored.reg").Hash) {
            throw "The uninstall entry was not restored. Its copy is in $backup"
        }
    }
    Remove-Item -LiteralPath $backup -Recurse -Force
}

# Another application of the family may have the engine open at any moment.
function Open-InstalledEngine {
    $start = New-Object Diagnostics.ProcessStartInfo -ArgumentList $installedEngine, '--contract 1'
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $process = [Diagnostics.Process]::Start($start)
    if (-not "$($process.StandardOutput.ReadLine())".StartsWith('{"engine":"elite-pen"')) {
        throw 'The installed engine does not answer.'
    }
    $process
}

$engineInUse = $null
$hadUninstallKey = Test-Path -LiteralPath "Registry::$uninstallKey"
if ($hadUninstallKey) { Invoke-Reg "export `"$uninstallKey`" `"$backup\uninstall.reg`" /y" }

try {
    $installArguments = @(
        '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/NOICONS',
        "/DIR=`"$resolvedTarget`"", "/LOG=`"$log`""
    )
    $installation = Start-Process -FilePath $installer -ArgumentList $installArguments `
        -PassThru -Wait -WindowStyle Hidden
    if ($installation.ExitCode -ne 0) {
        $details = if (Test-Path -LiteralPath $log) {
            (Get-Content -LiteralPath $log -Tail 20) -join [Environment]::NewLine
        } else { 'No installer log was created.' }
        throw "Installer exited with $($installation.ExitCode).`n$details"
    }

    $installedExecutable = Join-Path $target 'Elite Pen.exe'
    if (-not (Test-Path -LiteralPath $installedExecutable)) {
        throw 'Installer completed but Elite Pen.exe is missing.'
    }
    $packagedExecutable = Join-Path $repoRoot 'dist\Elite Pen\Elite Pen.exe'
    if ((Get-FileHash -LiteralPath $installedExecutable -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath $packagedExecutable -Algorithm SHA256).Hash) {
        throw 'Installed Elite Pen.exe does not match the packaged one.'
    }
    $installedEngine = Join-Path $target 'Elite Pen Engine.exe'
    if (-not (Test-Path -LiteralPath $installedEngine) -or
        (Get-FileHash -LiteralPath $installedEngine -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path $repoRoot 'dist\Elite Pen\Elite Pen Engine.exe') -Algorithm SHA256).Hash) {
        throw 'Installed Elite Pen Engine.exe is missing or does not match the packaged one.'
    }
    $packagedEngineHash = (Get-FileHash -LiteralPath $installedEngine -Algorithm SHA256).Hash
    [IO.File]::AppendAllText($installedEngine, 'older')
    $engineInUse = Open-InstalledEngine
    $update = Start-Process -FilePath $installer -ArgumentList $installArguments `
        -PassThru -Wait -WindowStyle Hidden
    if ($update.ExitCode -ne 0) { throw "Updating with the engine open exited with $($update.ExitCode)." }
    if (-not $engineInUse.WaitForExit(5000) -or
        (Get-FileHash -LiteralPath $installedEngine -Algorithm SHA256).Hash -ne $packagedEngineHash) {
        throw 'Updating with the engine open did not replace it.'
    }
    $installedDocuments = @{
        'LICENSE.txt' = Join-Path $repoRoot 'LICENSE'
        'NOTICE' = Join-Path $repoRoot 'NOTICE'
        'TRADEMARKS.md' = Join-Path $repoRoot 'TRADEMARKS.md'
        'LEEME.txt' = Join-Path $repoRoot 'packaging\README_PORTABLE.txt'
    }
    foreach ($document in $installedDocuments.GetEnumerator()) {
        $installedPath = Join-Path $target $document.Key
        if (-not (Test-Path -LiteralPath $installedPath)) {
            throw "Installer completed but $($document.Key) is missing."
        }
        if ((Get-FileHash -LiteralPath $installedPath -Algorithm SHA256).Hash -ne
            (Get-FileHash -LiteralPath $document.Value -Algorithm SHA256).Hash) {
            throw "Installed $($document.Key) does not match the repository source."
        }
    }
    if (-not $SkipUi) {
        $powerShell = (Get-Process -Id $PID).Path
        $uiTestScript = Join-Path $PSScriptRoot 'ui-smoke-test.ps1'
        $uiTestLog = Join-Path $repoRoot 'artifacts\qa\installer-ui-smoke.log'
        $uiTestErrorLog = Join-Path $repoRoot 'artifacts\qa\installer-ui-smoke-error.log'
        foreach ($uiLog in @($uiTestLog, $uiTestErrorLog)) {
            if (Test-Path -LiteralPath $uiLog) { Remove-Item -LiteralPath $uiLog -Force }
        }
        $uiTestArguments = @('-NoProfile', '-File', "`"$uiTestScript`"",
                             '-ExecutablePath', "`"$installedExecutable`"")
        $uiTest = Start-Process -FilePath $powerShell -ArgumentList $uiTestArguments `
            -PassThru -Wait -WindowStyle Hidden -RedirectStandardOutput $uiTestLog `
            -RedirectStandardError $uiTestErrorLog
        if ($uiTest.ExitCode -ne 0) {
            $uiDetails = @($uiTestLog, $uiTestErrorLog) |
                Where-Object { Test-Path -LiteralPath $_ } |
                ForEach-Object { Get-Content -LiteralPath $_ -Raw } |
                Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            $uiSummary = if ($uiDetails) {
                $uiDetails -join [Environment]::NewLine
            } else {
                'No UI diagnostic output was produced.'
            }
            throw "Installed application failed its UI smoke test.`n$uiSummary"
        }
    }
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
    Start-Sleep -Milliseconds 500

    $uninstaller = Join-Path $target 'unins000.exe'
    if (-not (Test-Path -LiteralPath $uninstaller)) { throw 'Uninstaller is missing.' }
    $engineInUse = Open-InstalledEngine
    $uninstallation = Start-Process -FilePath $uninstaller `
        -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') `
        -PassThru -Wait -WindowStyle Hidden
    if ($uninstallation.ExitCode -ne 0) { throw "Uninstaller exited with $($uninstallation.ExitCode)." }
    for ($index = 0; $index -lt 40 -and (Test-Path -LiteralPath $target); $index++) {
        Start-Sleep -Milliseconds 250
    }
    if (Test-Path -LiteralPath $uninstaller) {
        $secondPass = Start-Process -FilePath $uninstaller `
            -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') `
            -PassThru -Wait -WindowStyle Hidden
        if ($secondPass.ExitCode -ne 0) { throw "Second uninstall pass exited with $($secondPass.ExitCode)." }
        for ($index = 0; $index -lt 40 -and (Test-Path -LiteralPath $target); $index++) {
            Start-Sleep -Milliseconds 250
        }
    }
    if (Test-Path -LiteralPath $installedEngine) { throw 'Uninstalling with the engine open left it behind.' }
} finally {
    try {
        if ($engineInUse -and -not $engineInUse.HasExited) { $engineInUse.Kill() }
        if (Test-Path -LiteralPath $target) {
            Start-Sleep -Milliseconds 500
            Remove-Item -LiteralPath $target -Recurse -Force
        }
    } finally {
        Restore-ExistingInstallation
    }
}

if ($SkipUi) {
    Write-Output 'Elite Pen installer smoke test: install and uninstall passed (UI skipped)'
} else {
    Write-Output 'Elite Pen installer smoke test: install, launch, UI and uninstall passed'
}
