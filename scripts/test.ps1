[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
& (Join-Path $PSScriptRoot 'build.ps1') -Configuration $Configuration -TestsOnly
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$testExecutable = Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-tests.exe"
& $testExecutable
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$performanceExecutable = Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-performance-tests.exe"
$boardExecutable = Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-board-tests.exe"
& $boardExecutable
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $performanceExecutable
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$preferencesExecutable = Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\preferences-qa\elite-pen-preferences-tests.exe"
& $preferencesExecutable
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& (Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-rgb-tests.exe")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& (Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-picker-tests.exe")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& (Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\elite-pen-engine-tests.exe") `
    (Join-Path $repoRoot "build\$($Configuration.ToLowerInvariant())\Elite Pen Engine.exe") `
    (Join-Path $repoRoot 'tests\fixtures\engine-v1.jsonl')
exit $LASTEXITCODE
