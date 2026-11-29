# Genera las voces de Levi y Eren (titán) con una voz japonesa REAL de Windows.
#
# 1) Instala una voz japonesa: Configuración > Hora e idioma > Voz >
#    "Agregar voces" > Japonés (Ichiro es masculina; Haruka/Ayumi femeninas).
# 2) Desde la raíz del proyecto:
#       powershell -ExecutionPolicy Bypass -File tools\generate_voice_lines_tts.ps1
# 3) Abre Godot para que reimporte los WAV.
#
# Sobrescribe assets/audio/voices/<personaje>/<id>.wav (las voces sintéticas de
# tools/generate_voice_lines.py). La de Eren titán se pasa después por un
# filtro de "voz de titán" (más grave, saturada y con eco).
param(
    [string]$VoiceName = "",      # p. ej. "Ichiro". Vacío = la primera voz ja-JP masculina.
    [string]$Language = "ja-JP",
    [string]$OutDir = "",
    [string]$TextField = "ja"     # "es" para probar con una voz española.
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root "assets\audio\voices" }
$json = Get-Content (Join-Path $root "assets\audio\voices\voice_lines.json") -Raw -Encoding UTF8 | ConvertFrom-Json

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

$voices = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.Language -eq $Language }
if ($VoiceName) { $voices = $voices | Where-Object { $_.DisplayName -like "*$VoiceName*" } }
$voice = ($voices | Sort-Object { if ($_.Gender -eq 'Male') { 0 } else { 1 } } | Select-Object -First 1)
if (-not $voice) {
    Write-Host "No hay ninguna voz $Language instalada." -ForegroundColor Yellow
    Write-Host "Instálala en Configuración > Hora e idioma > Voz > Agregar voces > Japonés, y vuelve a ejecutar."
    Write-Host "Voces disponibles:"
    [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | ForEach-Object { "  " + $_.DisplayName + " (" + $_.Language + ")" }
    exit 1
}
Write-Host "Usando la voz: $($voice.DisplayName) ($($voice.Language))"

$synth = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$synth.Voice = $voice
$titanFiles = @()

foreach ($char in $json.PSObject.Properties) {
    $info = $char.Value
    $dir = Join-Path $OutDir $char.Name
    New-Item -ItemType Directory -Force $dir | Out-Null
    $rate = 1.0; $pitch = 1.0
    if ($info.voice.tts_rate) { $rate = [double]$info.voice.tts_rate }
    if ($info.voice.tts_pitch) { $pitch = [double]$info.voice.tts_pitch }
    $synth.Options.SpeakingRate = $rate
    $synth.Options.AudioPitch = $pitch

    foreach ($line in $info.lines.PSObject.Properties) {
        $text = $line.Value.$TextField
        $stream = Wait-WinRt ($synth.SynthesizeTextToStreamAsync($text)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
        $reader = New-Object Windows.Storage.Streams.DataReader($stream.GetInputStreamAt(0))
        $size = [uint32]$stream.Size
        if ($size -lt 2000) {
            # La voz no sabe leer este idioma: no se pisa el WAV existente.
            Write-Host ("  {0,-12} {1,-12} SIN AUDIO (la voz no pronuncia este texto)" -f $char.Name, $line.Name) -ForegroundColor Yellow
            continue
        }
        [void](Wait-WinRt ($reader.LoadAsync($size)) ([uint32]))
        $bytes = New-Object byte[] $size
        $reader.ReadBytes($bytes)
        $path = Join-Path $dir ($line.Name + ".wav")
        [IO.File]::WriteAllBytes($path, $bytes)
        Write-Host ("  {0,-12} {1,-12} {2}" -f $char.Name, $line.Name, $text)
        if ($info.voice.titan) { $titanFiles += $path }
    }
}

if ($titanFiles.Count -gt 0) {
    & python (Join-Path $PSScriptRoot "generate_voice_lines.py") --titanize @titanFiles
}
Write-Host "Listo. Abre el proyecto en Godot para reimportar los WAV."
