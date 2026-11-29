# Genera la voz del narrador del modo historia con las voces de Windows.
#   Español (subtítulos leídos):  powershell -ExecutionPolicy Bypass -File tools\generate_story_narration.ps1
#   Japonés (voz original):       powershell -ExecutionPolicy Bypass -File tools\generate_story_narration.ps1 -Japanese
# Lee assets/story/trost_story.json (sección "narration": textos "es" y "ja")
# y escribe assets/audio/story/<id>.wav (español) o assets/audio/story/ja/<id>.wav
# (japonés). El juego usa la japonesa si existe y deja el español como subtítulo.
# Para la voz japonesa hay que instalar el paquete de voz "Japonés" en
# Configuración > Hora e idioma > Voz (voces Haruka / Ichiro / Ayumi).
param(
    [switch]$Japanese,
    [string]$VoiceName = "",
    [double]$Rate = 0.92
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$json = Get-Content (Join-Path $root "assets\story\trost_story.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$lang = if ($Japanese) { "ja" } else { "es" }
$outDir = if ($Japanese) { Join-Path $root "assets\audio\story\ja" } else { Join-Path $root "assets\audio\story" }
New-Item -ItemType Directory -Force $outDir | Out-Null

Add-Type -AssemblyName System.Runtime.WindowsRuntime
[void][Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media.SpeechSynthesis, ContentType = WindowsRuntime]
[void][Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType = WindowsRuntime]
$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-WinRt($op, [Type]$resultType) {
    $task = $asTaskGeneric.MakeGenericMethod($resultType).Invoke($null, @($op))
    $task.Wait(-1) | Out-Null
    return $task.Result
}

$all = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices
$voices = $all | Where-Object { $_.Language -like "$lang-*" }
if ($VoiceName -ne "") { $voices = $voices | Where-Object { $_.DisplayName -like "*$VoiceName*" } }
elseif (-not $Japanese) { $pablo = $voices | Where-Object { $_.DisplayName -like "*Pablo*" }; if ($pablo) { $voices = $pablo } }
$voice = $voices | Select-Object -First 1
if (-not $voice) {
    Write-Host "No hay ninguna voz '$lang' instalada en Windows." -ForegroundColor Yellow
    if ($Japanese) { Write-Host "Instala el paquete de voz japonés (Configuración > Hora e idioma > Voz > Agregar voces > Japonés) y vuelve a ejecutar." }
    exit 1
}
Write-Host "Narrador: $($voice.DisplayName)"

$synth = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$synth.Voice = $voice
$synth.Options.SpeakingRate = $Rate

foreach ($line in $json.narration.PSObject.Properties) {
    $text = if ($line.Value -is [string]) { $line.Value } else { $line.Value.$lang }
    if (-not $text) { continue }
    $stream = Wait-WinRt ($synth.SynthesizeTextToStreamAsync($text)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
    $size = [uint32]$stream.Size
    $reader = New-Object Windows.Storage.Streams.DataReader($stream.GetInputStreamAt(0))
    [void](Wait-WinRt ($reader.LoadAsync($size)) ([uint32]))
    $bytes = New-Object byte[] $size
    $reader.ReadBytes($bytes)
    [IO.File]::WriteAllBytes((Join-Path $outDir ($line.Name + ".wav")), $bytes)
    Write-Host ("  {0,-6} {1}" -f $line.Name, $text)
}
Write-Host "Listo."
