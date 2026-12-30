# Genera los PNG de Windows y el ICO de Elite Pen a partir de los SVG maestros.
# Solo hace falta al cambiar el dibujo: la compilacion usa el ICO ya guardado en design/brand.
# El SVG compacto se usa hasta 24 px y el normal desde 32 px. Requiere Microsoft Edge.
[CmdletBinding()]
param([string]$Version = 'v1.0.0')

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$brand = Join-Path $repoRoot "design\brand\elite-pen\$Version"
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
$edge = @("${env:ProgramFiles(x86)}", $env:ProgramFiles) |
    ForEach-Object { Join-Path $_ 'Microsoft\Edge\Application\msedge.exe' } |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $edge) { throw 'Microsoft Edge is required to render the SVG masters.' }

function Read-Base64([string]$Name) {
    [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $brand $Name)))
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('elite-pen-brand-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    # Un lienzo por tamano entrega el PNG y los pixeles RGBA sin premultiplicar que necesita el ICO.
    $page = @'
<!doctype html><meta charset="utf-8"><pre id="out"></pre><script>
const masters={compact:"@COMPACT@",regular:"@REGULAR@"};
(async()=>{const result=[];
for(const size of [@SIZES@]){
 const image=new Image();image.src="data:image/svg+xml;base64,"+masters[size<=24?"compact":"regular"];await image.decode();
 const canvas=document.createElement("canvas");canvas.width=canvas.height=size;
 const context=canvas.getContext("2d");context.imageSmoothingQuality="high";context.drawImage(image,0,0,size,size);
 const pixels=context.getImageData(0,0,size,size).data;let raw="";for(const value of pixels)raw+=String.fromCharCode(value);
 result.push(size+":"+canvas.toDataURL("image/png").split(",")[1]+":"+btoa(raw));
}
document.getElementById("out").textContent="BEGIN|"+result.join("|")+"|END";})();
</script>
'@
    $page = $page.Replace('@COMPACT@', (Read-Base64 'elite-pen-compact.svg')).
        Replace('@REGULAR@', (Read-Base64 'elite-pen-regular.svg')).Replace('@SIZES@', ($sizes -join ','))
    $html = Join-Path $work 'icon.html'
    $dump = Join-Path $work 'icon.txt'
    [IO.File]::WriteAllText($html, $page)
    $arguments = @('--headless=new', '--disable-gpu', '--no-first-run', "--user-data-dir=`"$work\profile`"",
        '--disable-extensions', '--disable-background-networking', '--disable-sync',
        '--virtual-time-budget=3000', '--dump-dom', "`"$(([Uri]$html).AbsoluteUri)`"")
    $null = Start-Process -FilePath $edge -ArgumentList $arguments -WindowStyle Hidden `
        -RedirectStandardOutput $dump -RedirectStandardError (Join-Path $work 'icon.err')
    # Edge puede terminar su proceso inicial antes de soltar el archivo: se lee compartido hasta ver el final.
    $match = $null
    $deadline = (Get-Date).AddSeconds(45)
    while ((Get-Date) -lt $deadline -and -not ($match -and $match.Success)) {
        Start-Sleep -Milliseconds 200
        $shared = [IO.File]::Open($dump, 'Open', 'Read', 'ReadWrite, Delete')
        try { $text = (New-Object IO.StreamReader $shared).ReadToEnd() } finally { $shared.Dispose() }
        $match = [regex]::Match($text, 'BEGIN\|(.+?)\|END')
    }
    if (-not $match.Success) { throw 'Edge did not return the rendered icon.' }

    $windows = Join-Path $brand 'windows'
    New-Item -ItemType Directory -Force -Path $windows | Out-Null
    $entries = foreach ($item in $match.Groups[1].Value.Split('|')) {
        $parts = $item.Split(':')
        $size = [int]$parts[0]
        $png = [Convert]::FromBase64String($parts[1])
        $rgba = [Convert]::FromBase64String($parts[2])
        if ($rgba.Length -ne $size * $size * 4) { throw "Unexpected render for $size px." }
        if ($size -eq 256) {
            for ($i = 0; $i -lt $size; $i++) {
                foreach ($pixel in $i, (($size - 1) * $size + $i), ($i * $size), ($i * $size + $size - 1)) {
                    if ($rgba[$pixel * 4 + 3] -ne 0) { throw 'The drawing touches the edge of the canvas.' }
                }
            }
        }
        [IO.File]::WriteAllBytes((Join-Path $windows "$size.png"), $png)
        if ($size -ge 128) { [pscustomobject]@{ Size = $size; Data = $png }; continue }
        # DIB de 32 bits: filas BGRA de abajo arriba y una mascara AND vacia.
        $maskRow = [int][Math]::Ceiling($size / 32) * 4
        $data = New-Object byte[] (40 + $rgba.Length + $maskRow * $size)
        [BitConverter]::GetBytes([int]40).CopyTo($data, 0)
        [BitConverter]::GetBytes([int]$size).CopyTo($data, 4)
        [BitConverter]::GetBytes([int]($size * 2)).CopyTo($data, 8)
        [BitConverter]::GetBytes([int16]1).CopyTo($data, 12)
        [BitConverter]::GetBytes([int16]32).CopyTo($data, 14)
        [BitConverter]::GetBytes([int]($rgba.Length + $maskRow * $size)).CopyTo($data, 20)
        for ($y = 0; $y -lt $size; $y++) {
            for ($x = 0; $x -lt $size; $x++) {
                $from = ($y * $size + $x) * 4
                $to = 40 + (($size - 1 - $y) * $size + $x) * 4
                $data[$to] = $rgba[$from + 2]
                $data[$to + 1] = $rgba[$from + 1]
                $data[$to + 2] = $rgba[$from]
                $data[$to + 3] = $rgba[$from + 3]
            }
        }
        [pscustomobject]@{ Size = $size; Data = $data }
    }
    if (@($entries).Count -ne $sizes.Count) { throw 'Some icon sizes are missing.' }

    $stream = New-Object IO.MemoryStream
    $writer = New-Object IO.BinaryWriter $stream
    $writer.Write([int16]0); $writer.Write([int16]1); $writer.Write([int16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    foreach ($entry in $entries) {
        $writer.Write([byte]($entry.Size % 256)); $writer.Write([byte]($entry.Size % 256))
        $writer.Write([int16]0); $writer.Write([int16]1); $writer.Write([int16]32)
        $writer.Write([int]$entry.Data.Length); $writer.Write([int]$offset)
        $offset += $entry.Data.Length
    }
    foreach ($entry in $entries) { $writer.Write([byte[]]$entry.Data) }
    $writer.Flush()
    [IO.File]::WriteAllBytes((Join-Path $brand 'elite-pen.ico'), $stream.ToArray())
    Copy-Item -LiteralPath (Join-Path $brand 'elite-pen-regular.svg') `
        -Destination (Join-Path $repoRoot 'assets\elite-pen-mark.svg') -Force
} finally {
    # Solo los procesos de Edge abiertos aqui: usan el perfil temporal de esta ejecucion.
    Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($work) } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    for ($attempt = 0; $attempt -lt 20 -and (Test-Path -LiteralPath $work); $attempt++) {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $work) { Start-Sleep -Milliseconds 250 }
    }
}
Write-Output "Elite Pen icon ready: $($sizes.Count) sizes in $brand"
