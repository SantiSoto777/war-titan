"""Corta un audio de diálogos en frases sueltas (separadas por silencios).

    python tools/split_voice_clips.py entrada.wav carpeta_salida prefijo [inicio-fin ...]

Sin rangos, detecta las frases solo. Con rangos (en segundos, p. ej.
"7.0-12.1 12.5-15.1") corta exactamente esos tramos. Cada frase se guarda
como <prefijo>_01.wav, <prefijo>_02.wav... (mono, 16 bit) con un pequeño
fundido para que no haga "clic". Para MP3, conviértelo antes con
tools/mp3_to_wav.ps1.
"""

import math
import os
import struct
import sys
import wave

PAD = 0.12      # segundos de margen antes/después de cada frase
FADE = 0.03     # fundido de entrada/salida
MIN_SIL = 0.30  # silencio que separa dos frases
MIN_LEN = 0.35  # frases más cortas se descartan (respiraciones, ruidos)
MAX_LEN = 5.0   # frases más largas se intentan partir por pausas cortas


def load(path):
    w = wave.open(path)
    sr, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
    d = struct.unpack("<%dh" % (n * ch), w.readframes(n))
    return [sum(d[i:i + ch]) / (ch * 32768.0) for i in range(0, len(d), ch)], sr


def envelope(x, sr, ms=20):
    hop = int(sr * ms / 1000)
    env = [math.sqrt(sum(v * v for v in x[i:i + hop]) / hop) for i in range(0, len(x) - hop, hop)]
    return env, hop / sr


def find_segments(env, frame, thr, min_sil, lo=0, hi=None):
    hi = len(env) if hi is None else hi
    segs, start, sil = [], None, 0
    for i in range(lo, hi):
        if env[i] > thr:
            if start is None:
                start = i
            sil = 0
        elif start is not None:
            sil += 1
            if sil * frame >= min_sil:
                segs.append((start, i - sil + 1))
                start, sil = None, 0
    if start is not None:
        segs.append((start, hi))
    return segs


def auto_segments(x, sr):
    env, frame = envelope(x, sr)
    srt = sorted(env)
    noise, peak = srt[int(len(srt) * 0.10)], srt[int(len(srt) * 0.98)]
    thr = noise + (peak - noise) * 0.08
    out = []
    for a, b in find_segments(env, frame, thr, MIN_SIL):
        if (b - a) * frame > MAX_LEN:
            parts = find_segments(env, frame, thr * 1.3, 0.16, a, b)
            if len(parts) > 1:
                out.extend(parts)
                continue
        out.append((a, b))
    return [(a * frame, b * frame) for a, b in out if (b - a) * frame >= MIN_LEN]


def write_clip(path, x, sr, a, b):
    i0 = max(0, int((a - PAD) * sr))
    i1 = min(len(x), int((b + PAD) * sr))
    clip = x[i0:i1]
    f = int(FADE * sr)
    for i in range(min(f, len(clip))):
        clip[i] *= i / f
        clip[-1 - i] *= i / f
    peak = max((abs(v) for v in clip), default=1.0) or 1.0
    gain = min(0.9 / peak, 4.0)  # normaliza sin subir el ruido más de 12 dB
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * gain)) * 32767)) for v in clip))
    return len(clip) / sr


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    src, out_dir, prefix = sys.argv[1:4]
    x, sr = load(src)
    if len(sys.argv) > 4:
        segs = [tuple(float(v) for v in r.split("-")) for r in sys.argv[4:]]
    else:
        segs = auto_segments(x, sr)
    os.makedirs(out_dir, exist_ok=True)
    for n, (a, b) in enumerate(segs, 1):
        path = os.path.join(out_dir, "%s_%02d.wav" % (prefix, n))
        dur = write_clip(path, x, sr, a, b)
        print("  %s  %.2f-%.2f s  (%.2f s)" % (os.path.basename(path), a, b, dur))


if __name__ == "__main__":
    main()
