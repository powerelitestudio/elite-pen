# Deja el icono de la marca donde lo esperan el recurso de Windows y el instalador.
# El dibujo se cambia en design/brand y se convierte con build-brand-icon.ps1.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repoRoot 'design\brand\elite-pen\v1.0.0\elite-pen.ico'
$outputDirectory = Join-Path $repoRoot 'resources\generated'
if (-not (Test-Path -LiteralPath $source)) { throw "Missing brand icon: $source" }
New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
Copy-Item -LiteralPath $source -Destination (Join-Path $outputDirectory 'elite_pen.ico') -Force
