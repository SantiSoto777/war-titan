"""Voces provisionales en japonés para las burbujas de Levi y Eren (titán).

Sintetizador de formantes muy simple que pronuncia romaji (sílabas CV del
japonés: 5 vocales, oclusivas, fricativas, nasales, sokuon y vocales largas).
Suena robótico, pero es japonés con el ritmo de moras correcto. Para una voz
real instala una voz japonesa de Windows y ejecuta tools/generate_voice_lines_tts.ps1
(sobrescribe estos mismos archivos), o pon tus propios clips con el mismo nombre.

    python tools/generate_voice_lines.py

Lee assets/audio/voices/voice_lines.json y escribe
assets/audio/voices/<personaje>/<id>.wav
"""

import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_titan_sounds as gts  # noqa: E402
from generate_titan_sounds import (SR, Biquad, fade_out_tail, filt, normalize,  # noqa: E402
                                   reverb, soft_clip)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICE_DIR = os.path.join(ROOT, "assets", "audio", "voices")

# Formantes de vocales japonesas (voz masculina).
VOWEL_F = {
    "a": (750, 1200, 2600),
    "i": (300, 2200, 2950),
    "u": (340, 1300, 2400),
    "e": (480, 1900, 2550),
    "o": (500, 850, 2500),
}
MORA = 0.125  # segundos por mora


# ------------------------------------------------------------------
# romaji -> fonemas
# ------------------------------------------------------------------

CONSONANTS = [
    "sh", "ch", "ts", "ky", "gy", "ny", "hy", "by", "py", "my", "ry", "j",
    "k", "g", "s", "z", "t", "d", "n", "h", "b", "p", "m", "y", "r", "w", "f",
]


def parse(text):
    """Devuelve una lista de tokens: (cons, vowel, flags) o ('pause', dur, kind)."""
    tokens = []
    words = text.lower().replace("...", " … ").replace("…", " … ")
    i = 0
    s = words
    while i < len(s):
        c = s[i]
        if c in " \t":
            i += 1
            continue
        if c in ".!?…,":
            kind = c
            dur = {".": 0.32, "!": 0.32, "?": 0.32, "…": 0.45, ",": 0.18}[c]
            tokens.append(("pause", dur, kind))
            i += 1
            continue
        # sokuon: consonante doble (kk, tt, ss...)
        if i + 1 < len(s) and c == s[i + 1] and c not in "aiueon":
            tokens.append(("pause", MORA * 0.9, "q"))
            i += 1
            continue
        # n moraica: n seguida de consonante, fin o apóstrofo
        if c == "n" and (i + 1 >= len(s) or s[i + 1] not in "aiueoy"):
            tokens.append(("N", "", {}))
            i += 1
            continue
        if c in "aiueo":
            v = c
            long_v = i + 1 < len(s) and (s[i + 1] == c or (c == "o" and s[i + 1] == "u"))
            tokens.append(("", v, {"long": long_v}))
            i += 2 if long_v else 1
            continue
        cons = None
        for cand in CONSONANTS:
            if s.startswith(cand, i):
                cons = cand
                break
        if cons is None:
            i += 1
            continue
        j = i + len(cons)
        if j < len(s) and s[j] in "aiueo":
            v = s[j]
            long_v = j + 1 < len(s) and (s[j + 1] == v or (v == "o" and s[j + 1] == "u"))
            tokens.append((cons, v, {"long": long_v}))
            i = j + (2 if long_v else 1)
        else:
            i = j
    return tokens


VOICELESS = {"k", "s", "sh", "t", "ch", "ts", "h", "p", "f", "ky", "hy", "py"}


# ------------------------------------------------------------------
# segmentos -> pistas de control
# ------------------------------------------------------------------

class Track:
    """Pistas de control por muestra, construidas por segmentos."""

    def __init__(self):
        self.segs = []  # (dur, params)

    def add(self, dur, **p):
        self.segs.append((dur, p))


def build(tokens, fscale):
    tr = Track()
    tr.add(0.08, voice=0, asp=0, fric=0, f=VOWEL_F["a"], amp=0)
    for idx, tok in enumerate(tokens):
        if tok[0] == "pause":
            tr.add(tok[1], voice=0, asp=0, fric=0, f=None, amp=0, kind=tok[2])
            continue
        cons, v, flags = tok
        nxt = tokens[idx + 1] if idx + 1 < len(tokens) else ("pause", 0, ".")
        if cons == "N":
            tr.add(MORA * 0.85, voice=0.55, asp=0, fric=0, f=(260, 1300, 2500), amp=0.55, nasal=True)
            continue
        vf = VOWEL_F[v]
        vdur = MORA * (1.9 if flags.get("long") else 1.0)
        # Vocal ensordecida (desu, shita, tsu): i/u entre sordas o al final.
        next_cons = nxt[0] if nxt[0] != "pause" else ""
        devoice = v in "iu" and cons in VOICELESS and (next_cons in VOICELESS or nxt[0] == "pause")
        devoice = devoice and not flags.get("long")
        base = cons[:-1] if cons.endswith("y") and len(cons) == 2 else cons
        glide_i = cons.endswith("y") and len(cons) == 2 or cons == "y"

        cdur = 0.0
        if base in ("k", "t", "p"):
            tr.add(0.045, voice=0, asp=0, fric=0, f=vf, amp=0)
            center = {"k": 2000, "t": 4200, "p": 900}[base]
            if v == "i" and base == "k":
                center = 3000
            tr.add(0.018, voice=0, asp=0, fric=1.0, fc=center, fq=1.2, f=vf, amp=0)
            tr.add(0.025, voice=0, asp=0.6, fric=0, f=vf, amp=0.5)
            cdur = 0.088
        elif base in ("g", "d", "b"):
            tr.add(0.035, voice=0.35, asp=0, fric=0, f=(250, 900, 2400), amp=0.25)
            center = {"g": 1800, "d": 3600, "b": 800}[base]
            tr.add(0.012, voice=0.6, asp=0, fric=0.6, fc=center, fq=1.2, f=vf, amp=0.4)
            cdur = 0.047
        elif base in ("s", "sh"):
            tr.add(0.085, voice=0, asp=0, fric=0.8, fc=6200 if base == "s" else 3300, fq=1.6, f=vf, amp=0)
            cdur = 0.085
        elif base in ("ts", "ch"):
            tr.add(0.035, voice=0, asp=0, fric=0, f=vf, amp=0)
            tr.add(0.06, voice=0, asp=0, fric=0.9, fc=5500 if base == "ts" else 3400, fq=1.5, f=vf, amp=0)
            cdur = 0.095
        elif base in ("z", "j"):
            tr.add(0.07, voice=0.4, asp=0, fric=0.5, fc=5800 if base == "z" else 3200, fq=1.4,
                   f=(280, 1600, 2600), amp=0.3)
            cdur = 0.07
        elif base in ("h", "f"):
            tr.add(0.07, voice=0, asp=0.9, fric=0.15 if base == "f" else 0, fc=1500, fq=0.8, f=vf, amp=0.45)
            cdur = 0.07
        elif base in ("n", "m"):
            tr.add(0.06, voice=0.7, asp=0, fric=0, f=(260, 1400 if base == "n" else 1000, 2500),
                   amp=0.5, nasal=True)
            cdur = 0.06
        elif base == "r":
            tr.add(0.025, voice=0.8, asp=0, fric=0, f=(330, 1400, 1900), amp=0.55)
            cdur = 0.025
        elif base == "w":
            tr.add(0.05, voice=0.9, asp=0, fric=0, f=VOWEL_F["u"], amp=0.6)
            cdur = 0.05
        if glide_i:
            tr.add(0.045, voice=0.9, asp=0, fric=0, f=VOWEL_F["i"], amp=0.7)
            cdur += 0.045

        vdur = max(vdur - cdur * 0.6, 0.05)
        if devoice:
            tr.add(vdur * 0.6, voice=0, asp=0.7, fric=0, f=vf, amp=0.35)
        else:
            tr.add(vdur, voice=1.0, asp=0.05, fric=0, f=vf, amp=1.0, vowel=True)
    tr.add(0.15, voice=0, asp=0, fric=0, f=None, amp=0)

    # Escala de formantes (tracto vocal más largo para el titán).
    out = []
    last_f = VOWEL_F["a"]
    for dur, p in tr.segs:
        f = p.get("f") or last_f
        last_f = f
        p["f"] = tuple(x * fscale for x in f)
        if "fc" in p:
            p["fc"] = p["fc"] * (0.85 + 0.15 * fscale)
        out.append((dur, p))
    return out


def render(segs, f0_base, seed, titan=False, emphasis_end=False):
    rng = random.Random(seed)
    total = sum(d for d, _ in segs)
    n = int(total * SR)
    # Pistas por muestra (valores objetivo por segmento).
    keys = ["voice", "asp", "fric", "amp", "fc", "fq", "f1", "f2", "f3"]
    defaults = {"fc": 3000.0, "fq": 1.0, "f1": 700.0, "f2": 1200.0, "f3": 2500.0}
    target = {k: [defaults.get(k, 0.0)] * n for k in keys}
    starts = []
    pos = 0
    phrase_start = 0
    phrase_marks = []
    for dur, p in segs:
        m = int(dur * SR)
        for i in range(pos, min(pos + m, n)):
            target["voice"][i] = p.get("voice", 0)
            target["asp"][i] = p.get("asp", 0)
            target["fric"][i] = p.get("fric", 0)
            target["amp"][i] = p.get("amp", 0)
            target["fc"][i] = p.get("fc", 3000)
            target["fq"][i] = p.get("fq", 1.0)
            target["f1"][i], target["f2"][i], target["f3"][i] = p["f"]
        starts.append(pos)
        if p.get("kind") in (".", "!", "?", "…"):
            phrase_marks.append((phrase_start, pos, p.get("kind")))
            phrase_start = pos + m
        pos += m
    if phrase_start < n:
        phrase_marks.append((phrase_start, n, "!" if emphasis_end else "."))

    # Contorno de f0: declinación por frase, subida en "!" / "?".
    f0 = [f0_base] * n
    for a, b, kind in phrase_marks:
        length = max(b - a, 1)
        for i in range(a, min(b, n)):
            t = (i - a) / length
            accent = 1.0 + 0.18 * math.exp(-((t - 0.12) ** 2) / 0.01)
            decl = 1.08 - 0.25 * t
            if kind == "!":
                decl += 0.25 * max(0.0, t - 0.55)
            elif kind == "?":
                decl += 0.45 * max(0.0, t - 0.7) / 0.3
            f0[i] = f0_base * decl * accent

    # Suavizado de pistas (coarticulación): rápido para ruido, lento para formantes.
    def smooth(arr, ms):
        a = math.exp(-1.0 / (SR * ms / 1000.0))
        y = arr[0]
        out = [0.0] * len(arr)
        for i, x in enumerate(arr):
            y = a * y + (1 - a) * x
            out[i] = y
        return out

    voice = smooth(target["voice"], 8)
    asp = smooth(target["asp"], 6)
    fric = smooth(target["fric"], 2)
    amp = smooth(target["amp"], 10)
    f1 = smooth(target["f1"], 22)
    f2 = smooth(target["f2"], 28)
    f3 = smooth(target["f3"], 30)
    fc = target["fc"]
    fq = target["fq"]

    bank = [Biquad() for _ in range(3)]
    fbq = Biquad()
    jit = gts.SmoothNoise(7.0, rng)
    phase = 0.0
    sub_phase = 0.0
    out = [0.0] * n
    gains = (1.0, 0.6, 0.3)
    for i in range(n):
        if i % 32 == 0:
            bank[0].set_bandpass(f1[i], 4.5)
            bank[1].set_bandpass(f2[i], 6.0)
            bank[2].set_bandpass(f3[i], 8.0)
            fbq.set_bandpass(fc[i], fq[i])
        f = f0[i] * (1.0 + 0.015 * jit.next())
        phase += f / SR
        if phase >= 1.0:
            phase -= 1.0
        if phase < 0.6:
            g = 0.5 * (1 - math.cos(math.pi * phase / 0.6))
        else:
            g = math.cos(math.pi * (phase - 0.6) / 0.8)
        g = g * 2.0 - 0.6
        if titan:
            sub_phase += f * 0.5 / SR
            if sub_phase >= 1.0:
                sub_phase -= 1.0
            g += 0.35 * (2.0 * sub_phase - 1.0)
        nz = rng.gauss(0.0, 1.0)
        src = g * voice[i] + nz * (asp[i] * 0.6 + (0.25 if titan else 0.04) * voice[i])
        v = 0.0
        for k in range(3):
            v += bank[k].process(src) * gains[k]
        v *= amp[i]
        v += fbq.process(nz) * fric[i] * 0.9
        out[i] = v
    out = normalize(out, 1.0)
    if titan:
        out = soft_clip(out, 2.6)
        low = filt(out, "lowpass", 220.0)
        out = [a + b * 0.7 for a, b in zip(out, low)]
        out = filt(out, "highpass", 40.0)
        return reverb(out, mix=0.32, size=1.5, tail=1.4)
    out = filt(out, "highpass", 80.0)
    return reverb(out, mix=0.08, size=0.6, tail=0.3)


def write(path, signal):
    import struct
    import wave
    os.makedirs(os.path.dirname(path), exist_ok=True)
    signal = fade_out_tail(normalize(signal, 0.9))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32767)) for x in signal))


def read_wav(path):
    import struct
    import wave
    with wave.open(path, "rb") as w:
        rate, ch, width, n = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
        raw = w.readframes(n)
    if width != 2:
        raise ValueError("solo WAV de 16 bit")
    data = struct.unpack("<%dh" % (len(raw) // 2), raw)
    mono = [sum(data[i:i + ch]) / (ch * 32768.0) for i in range(0, len(data), ch)]
    return mono, rate


def titanize(path):
    """Convierte una voz normal (p. ej. TTS de Windows) en voz de titán:
    más grave y lenta, saturada y con reverb de espacio grande."""
    mono, rate = read_wav(path)
    step = rate / SR * 0.74  # remuestreo a 44.1 kHz y un 26 % más grave
    out = []
    pos = 0.0
    while pos < len(mono) - 1:
        i = int(pos)
        frac = pos - i
        out.append(mono[i] * (1 - frac) + mono[i + 1] * frac)
        pos += step
    out = normalize(out, 1.0)
    out = soft_clip(out, 2.2)
    low = filt(out, "lowpass", 240.0)
    out = [a + b * 0.8 for a, b in zip(out, low)]
    out = filt(out, "highpass", 45.0)
    write(path, reverb(out, mix=0.3, size=1.5, tail=1.2))


def main():
    if "--titanize" in sys.argv:
        for path in sys.argv[sys.argv.index("--titanize") + 1:]:
            titanize(path)
            print("  titanizado", path)
        return
    only_missing = "--missing" in sys.argv
    with open(os.path.join(VOICE_DIR, "voice_lines.json"), encoding="utf-8") as f:
        data = json.load(f)
    for char, info in data.items():
        voice = info.get("voice", {})
        titan = bool(voice.get("titan", False))
        for idx, (line_id, line) in enumerate(info["lines"].items()):
            if not line.get("romaji"):
                continue  # frases que usan clips reales (sin romaji)
            path = os.path.join(VOICE_DIR, char, line_id + ".wav")
            if only_missing and os.path.exists(path):
                continue
            tokens = parse(line["romaji"])
            segs = build(tokens, float(voice.get("formant_scale", 1.0)))
            f0 = float(voice.get("f0", 110)) * (1.0 + 0.04 * (idx % 3 - 1))
            sig = render(segs, f0, 1000 + idx, titan=titan,
                         emphasis_end=line["romaji"].strip().endswith("!"))
            write(path, sig)
            print("  %-12s %-12s %.2f s  %s" % (char, line_id, len(sig) / SR, line["romaji"]))


if __name__ == "__main__":
    main()
