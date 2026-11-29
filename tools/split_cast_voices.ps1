# Convierte las voces del reparto (assets/audio/voices/<Personaje>/*.mp3) a WAV
# y las corta en frases sueltas: assets/audio/voices/<id>/real_01.wav ...
#   powershell -ExecutionPolicy Bypass -File tools\split_cast_voices.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$map = [ordered]@{
    "armin" = "Armin Arlet"; "annie" = "Annie Leonhart"; "bertholdt" = "Bertholdt Hoover";
    "connie" = "Connie Springer"; "pixis" = "Dot Pixis"; "ian" = "Ian Dietrech";
    "jean" = "Jean Kirstein"; "marco" = "Marco Bot"; "mitabi" = "Mitabi Jarnach";
    "reiner" = "Reiner Braun"; "rico" = "Riko Brzenska"; "sasha" = "Sasha Braus";
    "thomas" = "Thomas Wagner"; "mikasa" = "Mikasa Ackerman"; "eren_jaeger" = "Eren Jaeger";
    "narrador" = "NARRADOR"; "levi" = "Levi Ackerman"
}
$tmp = Join-Path $env:TEMP "aot_voice_tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null
foreach ($id in $map.Keys) {
    $src = Join-Path $root ("assets\audio\voices\" + $map[$id])
    $mp3 = Get-ChildItem $src -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in ".mp3", ".wav", ".m4a", ".ogg" -and $_.Name -notmatch "^(real|voz)_" } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $mp3) { Write-Host "$id : sin audio"; continue }
    $wav = Join-Path $tmp "$id.wav"
    if ($mp3.Extension -eq ".wav") { Copy-Item $mp3.FullName $wav -Force }
    else { & powershell -ExecutionPolicy Bypass -File (Join-Path $root "tools\mp3_to_wav.ps1") $mp3.FullName $wav | Out-Null }
    $out = Join-Path $root "assets\audio\voices\$id"
    New-Item -ItemType Directory -Force $out | Out-Null
    Get-ChildItem $out -Filter "real_*.wav" -ErrorAction SilentlyContinue | Remove-Item
    python (Join-Path $root "tools\split_voice_clips.py") $wav $out real | Select-Object -Last 1
    $n = (Get-ChildItem $out -Filter "real_*.wav").Count
    Write-Host "$id : $n frases"
}
