# Genera las voces "transcritas" listadas en tools/_voice_jobs.json
# (lo crea tools/transcribed_voices.py) con las voces de Windows, cada una con
# su tono y velocidad (SSML). Las de Eren titán pasan luego por el filtro de
# "voz de titán" de tools/generate_voice_lines.py.
#   python tools\transcribed_voices.py
#   powershell -ExecutionPolicy Bypass -File tools\generate_transcribed_voices.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$jobs = Get-Content (Join-Path $root "tools\_voice_jobs.json") -Raw -Encoding UTF8 | ConvertFrom-Json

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
$synth = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$titan = @()
$n = 0
foreach ($job in $jobs) {
    $voice = $all | Where-Object { $_.DisplayName -like "*$($job.voice)*" } | Select-Object -First 1
    if (-not $voice) { $voice = $all | Where-Object { $_.Language -like "es-*" } | Select-Object -First 1 }
    $synth.Voice = $voice
    $text = [System.Security.SecurityElement]::Escape($job.text)
    $ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='$($voice.Language)'><prosody pitch='$($job.pitch)' rate='$($job.rate)'>$text</prosody></speak>"
    $stream = Wait-WinRt ($synth.SynthesizeSsmlToStreamAsync($ssml)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
    $size = [uint32]$stream.Size
    $reader = New-Object Windows.Storage.Streams.DataReader($stream.GetInputStreamAt(0))
    [void](Wait-WinRt ($reader.LoadAsync($size)) ([uint32]))
    $bytes = New-Object byte[] $size
    $reader.ReadBytes($bytes)
    $out = Join-Path $root $job.out
    New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
    [IO.File]::WriteAllBytes($out, $bytes)
    if ($job.titan) { $titan += $out }
    $n++
}
Write-Host "Voces generadas: $n"
if ($titan.Count -gt 0) {
    python (Join-Path $root "tools\generate_voice_lines.py") --titanize @titan | Out-Null
    Write-Host "Con voz de titán: $($titan.Count)"
}
