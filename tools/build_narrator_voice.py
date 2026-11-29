"""Narrador del modo historia con la voz de assets/audio/voices/NARRADOR.

Usa las frases cortadas de esa voz (assets/audio/voices/narrador/real_*.wav,
con tools/split_voice_clips.py). Los tramos largos se parten en trozos de
3-6 s por los puntos más silenciosos. Para cada línea de narración de
assets/story/trost_story.json se encadenan trozos (sin repetir en orden)
hasta durar lo que tarda en leerse el subtítulo, y se guarda en
assets/audio/story/narrador/<id>.wav. El juego la reproduce con el texto en
español como subtítulo.

    python tools/build_narrator_voice.py
"""
import json
import math
import os
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLIPS = os.path.join(ROOT, "assets", "audio", "voices", "narrador")
STORY = os.path.join(ROOT, "assets", "story", "trost_story.json")
OUT = os.path.join(ROOT, "assets", "audio", "story", "narrador")
GAP = 0.35


def read(path):
    with wave.open(path) as w:
        sr, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
        d = struct.unpack("<%dh" % (n * ch), w.readframes(n))
    return [sum(d[i:i + ch]) / ch for i in range(0, len(d), ch)], sr


def pieces_of(x, sr, lo=3.0, hi=6.0):
    """Parte un tramo largo en trozos de lo-hi s por el punto más silencioso."""
    out = []
    hop = int(sr * 0.02)
    env = [math.sqrt(sum(v * v for v in x[i:i + hop]) / hop) for i in range(0, len(x) - hop, hop)]
    start = 0
    while (len(x) - start) / sr > hi:
        a = start + int(lo * sr)
        b = min(len(x), start + int(hi * sr))
        best = min(range(a // hop, max(a // hop + 1, b // hop)), key=lambda k: env[k] if k < len(env) else 1e9)
        cut = best * hop
        out.append(x[start:cut])
        start = cut
    if (len(x) - start) / sr > 0.5:
        out.append(x[start:])
    return out


def fade(x, sr, t=0.04):
    n = min(int(sr * t), len(x) // 2)
    x = list(x)
    for i in range(n):
        k = i / n
        x[i] *= k
        x[-1 - i] *= k
    return x


def has_pauses(x, sr):
    """Voz limpia: hay momentos casi en silencio entre sílabas (la música no para)."""
    hop = int(sr * 0.02)
    env = [math.sqrt(sum(v * v for v in x[i:i + hop]) / hop) for i in range(0, len(x) - hop, hop)]
    if not env:
        return False
    peak = max(env) or 1e-9
    return sum(1 for v in env if v < peak * 0.12) / len(env) >= 0.1


def level(x, target=0.12 * 32768.0):
    """Mismo volumen para todos los trozos."""
    rms = math.sqrt(sum(v * v for v in x) / max(1, len(x))) or 1e-9
    peak = max(abs(v) for v in x) or 1e-9
    g = min(target / rms, 0.95 * 32767.0 / peak)
    return [v * g for v in x]


def main():
    pool = []
    sr0 = None
    for name in sorted(os.listdir(CLIPS)):
        long_real = name.startswith("real_") and name.endswith(".wav")
        if not ((name.startswith("voz_") and name.endswith(".wav")) or long_real):
            continue
        x, sr = read(os.path.join(CLIPS, name))
        sr0 = sr0 or sr
        if sr != sr0:
            continue
        secs = len(x) / sr
        # De las frases sin limpiar solo se aprovechan los tramos largos de
        # narración, troceados y sin fondo de música (pausas entre sílabas).
        if long_real and secs <= 6.0:
            continue
        if secs < 0.6:
            continue
        for p in (pieces_of(x, sr) if secs > 6.0 else [x]):
            if long_real and not has_pauses(p, sr):
                continue
            pool.append(level(fade(p, sr)))
    if not pool:
        raise SystemExit("No hay frases en " + CLIPS)
    with open(STORY, encoding="utf-8") as f:
        story = json.load(f)
    os.makedirs(OUT, exist_ok=True)
    gap = [0.0] * int(sr0 * GAP)
    idx = 0
    for lid, line in story["narration"].items():
        text = line["es"] if isinstance(line, dict) else str(line)
        # Una o dos frases por línea: con pocas frases limpias, mejor breve que repetitivo.
        target = max(2.0, min(4.5, len(text) * 0.04))
        audio = []
        while len(audio) / sr0 < target:
            audio += pool[idx % len(pool)] + gap
            idx += 1
        audio = audio[:-len(gap)] if len(audio) > len(gap) else audio
        peak = max(1.0, max(abs(v) for v in audio))
        gain = min(1.0, 30000.0 / peak)
        with wave.open(os.path.join(OUT, lid + ".wav"), "w") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(sr0)
            w.writeframes(struct.pack("<%dh" % len(audio), *[int(max(-32767, min(32767, v * gain))) for v in audio]))
        print("%-5s %5.1f s  %s" % (lid, len(audio) / sr0, text[:60]))
    print("trozos de voz:", len(pool))


if __name__ == "__main__":
    main()
