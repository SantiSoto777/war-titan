"""Sonidos de agua (chapuzones, brazadas, pisadas de titán en el río).

    python tools/generate_water_sounds.py

Escribe assets/audio/water/*.wav (44,1 kHz mono). Usa las utilidades de
generate_titan_sounds.py (filtros, reverb...).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_titan_sounds as gts  # noqa: E402
from generate_titan_sounds import SR, filt, mix, normalize, offset, reverb  # noqa: E402

gts.OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                           "assets", "audio", "water")


def bubbles(length, count, seed, f_lo=300.0, f_hi=1400.0):
    """Burbujas: tonos cortos que suben de frecuencia (el 'glu-glu' del agua)."""
    rng = random.Random(seed)
    n = int(length * SR)
    out = [0.0] * n
    for _ in range(count):
        start = int(rng.expovariate(1.0 / (length * 0.3 * SR)))
        if start >= n:
            continue
        f0 = rng.uniform(f_lo, f_hi)
        dur = int(rng.uniform(0.015, 0.06) * SR)
        amp = rng.uniform(0.2, 1.0) * math.exp(-start / (length * 0.5 * SR))
        phase = 0.0
        for k in range(min(dur, n - start)):
            t = k / SR
            f = f0 * (1.0 + 2.5 * t / 0.06)
            phase += f / SR
            out[start + k] += math.sin(2 * math.pi * phase) * amp * math.sin(math.pi * k / dur)
    return out


def splash(seed, length, body_hz, wash, bub):
    rng = random.Random(seed)
    n = int(length * SR)
    # Golpe sordo contra el agua.
    thump = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = body_hz * (1.0 + 1.5 * math.exp(-t * 25.0))
        ph += f / SR
        thump[i] = math.sin(2 * math.pi * ph) * math.exp(-t / 0.08)
    # Lavado: ruido filtrado que cae como lluvia de gotas.
    noise = []
    for i in range(n):
        t = i / SR
        env = (1.0 - math.exp(-t / 0.01)) * math.exp(-t / (length * 0.3))
        noise.append(rng.gauss(0, 1) * env)
    noise = filt(filt(noise, "bandpass", 2200, 0.6), "highpass", 400)
    drops = [0.0] * n
    for _ in range(int(120 * length)):
        p = int(rng.uniform(0.03, length * 0.8) * SR)
        a = rng.uniform(0.1, 0.6) * math.exp(-(p / SR) / (length * 0.4))
        for k in range(min(60, n - p)):
            drops[p + k] += rng.gauss(0, 1) * a * math.exp(-k / 8.0)
    drops = filt(drops, "bandpass", 3500, 1.0)
    sig = mix((thump, 0.8), (normalize(noise, 1.0), wash), (normalize(drops, 1.0), 0.35),
              (normalize(bubbles(length, int(40 * bub), seed + 1), 1.0), 0.4 * bub))
    return reverb(normalize(sig, 1.0), mix=0.18, size=1.1, tail=0.6)


def stroke(seed):
    """Brazada al nadar: chapoteo corto y suave."""
    rng = random.Random(seed)
    n = int(0.45 * SR)
    sig = []
    for i in range(n):
        t = i / SR
        env = math.sin(math.pi * min(1.0, t / 0.45)) ** 2
        sig.append(rng.gauss(0, 1) * env)
    sig = filt(filt(sig, "bandpass", 1300, 0.7), "lowpass", 4000)
    sig = mix((normalize(sig, 1.0), 0.8), (normalize(bubbles(0.45, 18, seed), 1.0), 0.35))
    return reverb(normalize(sig, 1.0), mix=0.1, size=0.8, tail=0.3)


def main():
    print("Generando sonidos de agua en", gts.OUT_DIR)
    gts.write_wav("splash_small.wav", splash(11, 1.0, 140, 0.9, 0.6))
    gts.write_wav("splash_big.wav", splash(12, 2.2, 55, 1.0, 1.0))
    gts.write_wav("swim_stroke_1.wav", stroke(21))
    gts.write_wav("swim_stroke_2.wav", stroke(22))
    gts.write_wav("titan_wade_1.wav", splash(31, 1.6, 45, 0.8, 0.8))
    gts.write_wav("titan_wade_2.wav", splash(32, 1.6, 50, 0.8, 0.8))


if __name__ == "__main__":
    main()
