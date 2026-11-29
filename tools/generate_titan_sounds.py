"""Genera los sonidos de los titanes (voces, mordiscos, pisadas...) por síntesis.

Solo usa la librería estándar de Python. Ejecuta desde la raíz del proyecto:

    python tools/generate_titan_sounds.py

Los WAV se escriben en assets/audio/titans/ (44.1 kHz, mono, 16 bit). Son
sonidos originales: fuente glotal grave + filtros de formantes "gigantes"
(tracto vocal ~1.8x más largo que el humano), gruñido, distorsión y reverb.
"""

import math
import os
import random
import struct
import wave

SR = 44100
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                       "assets", "audio", "titans")

# Formantes de vocales humanas (F1, F2, F3) escalados a un titán.
GIANT = 0.55
VOWELS = {
    "a": (700, 1100, 2450),
    "o": (450, 800, 2350),
    "u": (320, 870, 2250),
    "uh": (600, 1200, 2400),
    "e": (500, 1700, 2500),
}


def vowel(name):
    f = VOWELS[name]
    return tuple(x * GIANT for x in f)


# ------------------------------------------------------------------
# utilidades
# ------------------------------------------------------------------

def contour(points, t):
    """Interpolación lineal de [(t, valor), ...]."""
    if t <= points[0][0]:
        return points[0][1]
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            k = (t - t0) / max(t1 - t0, 1e-9)
            return v0 + (v1 - v0) * k
    return points[-1][1]


def contour_vec(points, t):
    if t <= points[0][0]:
        return points[0][1]
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            k = (t - t0) / max(t1 - t0, 1e-9)
            return tuple(a + (b - a) * k for a, b in zip(v0, v1))
    return points[-1][1]


class SmoothNoise:
    """Ruido de baja frecuencia (para jitter y temblor)."""

    def __init__(self, rate_hz, rng):
        self.rng = rng
        self.step = rate_hz / SR
        self.phase = 0.0
        self.a = rng.uniform(-1, 1)
        self.b = rng.uniform(-1, 1)

    def next(self):
        self.phase += self.step
        if self.phase >= 1.0:
            self.phase -= 1.0
            self.a = self.b
            self.b = self.rng.uniform(-1, 1)
        k = 0.5 - 0.5 * math.cos(math.pi * self.phase)
        return self.a + (self.b - self.a) * k


class Biquad:
    def __init__(self):
        self.b0 = self.b1 = self.b2 = self.a1 = self.a2 = 0.0
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def set_bandpass(self, f, q):
        f = min(max(f, 20.0), SR * 0.45)
        w = 2 * math.pi * f / SR
        alpha = math.sin(w) / (2 * q)
        a0 = 1 + alpha
        self.b0 = alpha / a0
        self.b1 = 0.0
        self.b2 = -alpha / a0
        self.a1 = -2 * math.cos(w) / a0
        self.a2 = (1 - alpha) / a0

    def set_lowpass(self, f, q=0.707):
        f = min(max(f, 20.0), SR * 0.45)
        w = 2 * math.pi * f / SR
        alpha = math.sin(w) / (2 * q)
        c = math.cos(w)
        a0 = 1 + alpha
        self.b0 = (1 - c) / 2 / a0
        self.b1 = (1 - c) / a0
        self.b2 = (1 - c) / 2 / a0
        self.a1 = -2 * c / a0
        self.a2 = (1 - alpha) / a0

    def set_highpass(self, f, q=0.707):
        f = min(max(f, 20.0), SR * 0.45)
        w = 2 * math.pi * f / SR
        alpha = math.sin(w) / (2 * q)
        c = math.cos(w)
        a0 = 1 + alpha
        self.b0 = (1 + c) / 2 / a0
        self.b1 = -(1 + c) / a0
        self.b2 = (1 + c) / 2 / a0
        self.a1 = -2 * c / a0
        self.a2 = (1 - alpha) / a0

    def process(self, x):
        y = (self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2
             - self.a1 * self.y1 - self.a2 * self.y2)
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def filt(signal, kind, f, q=0.707):
    bq = Biquad()
    getattr(bq, "set_" + kind)(f, q)
    return [bq.process(x) for x in signal]


def reverb(signal, mix=0.25, size=1.0, tail=1.5):
    """Reverb Schroeder sencilla: 4 combs en paralelo + 2 allpass."""
    n = len(signal) + int(tail * SR)
    dry = signal + [0.0] * (n - len(signal))
    combs = [int(d * size) for d in (1557, 1617, 1491, 1422)]
    out = [0.0] * n
    for d in combs:
        buf = [0.0] * d
        idx = 0
        lp = 0.0
        for i in range(n):
            y = buf[idx]
            lp = y * 0.7 + lp * 0.3
            buf[idx] = dry[i] + lp * 0.80
            idx = (idx + 1) % d
            out[i] += y * 0.25
    for d, g in ((int(225 * size), 0.5), (int(556 * size), 0.5)):
        buf = [0.0] * d
        idx = 0
        for i in range(n):
            b = buf[idx]
            x = out[i]
            y = -g * x + b
            buf[idx] = x + g * y
            idx = (idx + 1) % d
            out[i] = y
    return [dry[i] * (1 - mix) + out[i] * mix for i in range(n)]


def soft_clip(signal, drive):
    if drive <= 0:
        return signal
    norm = math.tanh(drive)
    return [math.tanh(x * drive) / norm for x in signal]


def fade_out_tail(signal, seconds=0.05):
    n = min(len(signal), int(seconds * SR))
    for i in range(n):
        signal[len(signal) - 1 - i] *= i / n
    return signal


def normalize(signal, peak=0.89):
    m = max(abs(x) for x in signal) or 1.0
    return [x * peak / m for x in signal]


def mix(*layers):
    n = max(len(l) for l, _ in layers)
    out = [0.0] * n
    for layer, gain in layers:
        for i, x in enumerate(layer):
            out[i] += x * gain
    return out


def offset(signal, seconds):
    return [0.0] * int(seconds * SR) + signal


def write_wav(name, signal):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    signal = fade_out_tail(normalize(signal))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32767)) for x in signal))
    print("  %-28s %.2f s" % (name, len(signal) / SR))


# ------------------------------------------------------------------
# voz de titán
# ------------------------------------------------------------------

def titan_voice(duration, f0_pts, vowel_pts, amp_pts, seed,
                breath=0.25, fry=0.35, fry_rate=27.0, sub=0.0,
                drive=1.5, jitter=0.03, brightness=1.0):
    """Fuente glotal + formantes variables. Devuelve la señal seca."""
    rng = random.Random(seed)
    n = int(duration * SR)
    jit = SmoothNoise(9.0, rng)
    trem = SmoothNoise(4.0, rng)
    fry_noise = SmoothNoise(fry_rate * 0.5, rng)
    formants = [Biquad() for _ in range(3)]
    breath_f = [Biquad() for _ in range(3)]
    gains = (1.0, 0.55 * brightness, 0.22 * brightness)
    qs = (5.0, 7.0, 9.0)
    phase = 0.0
    sub_phase = 0.0
    fry_phase = 0.0
    out = [0.0] * n
    block = 64
    for i in range(n):
        t = i / SR
        if i % block == 0:
            fs = contour_vec(vowel_pts, t)
            for k in range(3):
                formants[k].set_bandpass(fs[k], qs[k])
                breath_f[k].set_bandpass(fs[k] * 1.1, qs[k] * 0.6)
        f0 = contour(f0_pts, t) * (1.0 + jitter * jit.next())
        phase += f0 / SR
        if phase >= 1.0:
            phase -= 1.0
        # Pulso glotal tipo Rosenberg (más "carnoso" que un diente de sierra).
        if phase < 0.6:
            g = 0.5 * (1 - math.cos(math.pi * phase / 0.6))
        else:
            g = math.cos(math.pi * (phase - 0.6) / 0.8)
        g = g * 2.0 - 0.6
        if sub > 0:
            sub_phase += f0 * 0.5 / SR
            if sub_phase >= 1.0:
                sub_phase -= 1.0
            g += sub * (2.0 * sub_phase - 1.0)
        # Gruñido / vocal fry: modulación de amplitud irregular.
        fry_phase += fry_rate * (1.0 + 0.3 * fry_noise.next()) / SR
        if fry_phase >= 1.0:
            fry_phase -= 1.0
        am = 1.0 - fry * (0.5 + 0.5 * math.sin(2 * math.pi * fry_phase))
        src = g * am
        nz = rng.gauss(0.0, 1.0) * breath
        v = 0.0
        for k in range(3):
            v += formants[k].process(src) * gains[k]
            v += breath_f[k].process(nz) * gains[k] * 0.7
        amp = contour(amp_pts, t) * (1.0 + 0.08 * trem.next())
        out[i] = v * amp
    out = normalize(out, 1.0)
    out = soft_clip(out, drive)
    # Cuerpo grave del pecho.
    low = filt(out, "lowpass", 260.0)
    out = [a + b * 0.6 for a, b in zip(out, low)]
    return filt(out, "highpass", 35.0)


# ------------------------------------------------------------------
# sonidos
# ------------------------------------------------------------------

def groan(seed, length, base_f0):
    rng = random.Random(seed)
    v1 = rng.choice(["o", "u"])
    v2 = rng.choice(["a", "uh"])
    dry = titan_voice(
        length,
        [(0, base_f0 * 0.95), (length * 0.35, base_f0 * 1.12), (length, base_f0 * 0.78)],
        [(0, vowel(v1)), (length * 0.45, vowel(v2)), (length, vowel("u"))],
        [(0, 0), (0.35, 0.8), (length * 0.55, 1.0), (length - 0.5, 0.6), (length, 0)],
        seed, breath=0.45, fry=0.45, fry_rate=24 + rng.uniform(-4, 4),
        drive=1.2, jitter=0.04, brightness=0.8)
    return reverb(dry, mix=0.28, size=1.3, tail=1.4)


def roar(seed, pitch=1.0, length=2.8):
    p = pitch
    dry = titan_voice(
        length,
        [(0, 70 * p), (length * 0.09, 105 * p), (length * 0.29, 138 * p),
         (length * 0.6, 120 * p), (length * 0.86, 92 * p), (length, 70 * p)],
        [(0, vowel("o")), (0.4, vowel("a")), (length * 0.7, vowel("a")), (length, vowel("o"))],
        [(0, 0), (0.18, 0.9), (0.6, 1.0), (length * 0.7, 0.9), (length * 0.88, 0.45), (length, 0)],
        seed, breath=0.55, fry=0.4, fry_rate=31, sub=0.45,
        drive=3.2, jitter=0.05, brightness=1.3)
    return reverb(dry, mix=0.30, size=1.5, tail=1.8)


def hurt(seed):
    rng = random.Random(seed)
    length = 0.85
    f = rng.uniform(105, 125)
    dry = titan_voice(
        length,
        [(0, f * 0.85), (0.08, f), (length, f * 0.6)],
        [(0, vowel("uh")), (length, vowel("o"))],
        [(0, 0), (0.04, 1.0), (0.35, 0.8), (length, 0)],
        seed, breath=0.5, fry=0.5, fry_rate=29, sub=0.25,
        drive=2.4, jitter=0.05, brightness=1.1)
    return reverb(dry, mix=0.22, size=1.1, tail=0.9)


def death():
    length = 3.8
    scream = titan_voice(
        length,
        [(0, 120), (0.3, 155), (1.1, 140), (2.4, 85), (length, 42)],
        [(0, vowel("a")), (1.2, vowel("a")), (2.6, vowel("o")), (length, vowel("u"))],
        [(0, 0), (0.12, 1.0), (1.4, 0.9), (2.8, 0.45), (length, 0)],
        11, breath=0.6, fry=0.55, fry_rate=26, sub=0.35,
        drive=2.8, jitter=0.07, brightness=1.2)
    # Gorgoteo final (aire saliendo por la garganta).
    rng = random.Random(12)
    n = int(1.6 * SR)
    gurgle = []
    lfo = 0.0
    for i in range(n):
        lfo += (9.0 + 4.0 * math.sin(i / SR * 3.0)) / SR
        env = math.sin(math.pi * i / n) * 0.6
        gurgle.append(rng.gauss(0, 1) * env * (0.5 + 0.5 * math.sin(2 * math.pi * lfo)))
    gurgle = filt(filt(gurgle, "bandpass", 320, 2.0), "lowpass", 900)
    sig = mix((scream, 1.0), (offset(normalize(gurgle, 0.5), 2.6), 1.0))
    return reverb(sig, mix=0.32, size=1.5, tail=2.0)


def thud(length, f_start, f_end, decay, noise_amt, seed, debris=0.15):
    rng = random.Random(seed)
    n = int(length * SR)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = f_end + (f_start - f_end) * math.exp(-t * 18.0)
        phase += f / SR
        env = math.exp(-t / decay) * min(1.0, t / 0.004)
        out[i] = math.sin(2 * math.pi * phase) * env
    rumble = [rng.gauss(0, 1) * math.exp(-(i / SR) / (decay * 1.6)) for i in range(n)]
    rumble = filt(filt(rumble, "lowpass", 180), "lowpass", 180)
    rumble = normalize(rumble, 1.0)
    # Escombros: chasquidos dispersos de tierra y piedra.
    grit = [0.0] * n
    for _ in range(int(60 * length)):
        pos = int(rng.expovariate(1.0 / (0.18 * SR)))
        if pos >= n:
            continue
        amp = rng.uniform(0.3, 1.0) * math.exp(-(pos / SR) / 0.35)
        for k in range(min(120, n - pos)):
            grit[pos + k] += rng.gauss(0, 1) * amp * math.exp(-k / 25.0)
    grit = normalize(filt(grit, "bandpass", 2200, 0.8), 1.0)
    sig = mix((out, 1.0), (rumble, noise_amt), (grit, debris))
    return soft_clip(normalize(sig, 1.0), 1.6)


def step(seed):
    rng = random.Random(seed)
    sig = thud(1.3, rng.uniform(85, 100), rng.uniform(30, 38), 0.32, 0.55, seed, 0.12)
    return reverb(sig, mix=0.18, size=1.4, tail=0.8)


def bodyfall():
    a = thud(2.4, 75, 28, 0.55, 0.8, 41, 0.22)
    b = thud(2.0, 90, 32, 0.4, 0.7, 42, 0.18)
    sig = mix((a, 1.0), (offset(b, 0.32), 0.7))
    return reverb(sig, mix=0.25, size=1.6, tail=1.5)


def chomp(seed):
    rng = random.Random(seed)
    length = 0.75
    n = int(length * SR)

    def clack(at, amp):
        sig = [0.0] * n
        start = int(at * SR)
        for k in range(min(int(0.04 * SR), n - start)):
            sig[start + k] = rng.gauss(0, 1) * amp * math.exp(-k / (0.006 * SR))
        return filt(sig, "highpass", 700)

    # Mandíbulas chocando (dos golpes de dientes).
    teeth = mix((clack(0.0, 1.0), 1.0), (clack(0.17, 0.7), 1.0))
    # Golpe grave de la mandíbula.
    jaw = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 55 + 70 * math.exp(-t * 30)
        phase += f / SR
        jaw[i] = math.sin(2 * math.pi * phase) * math.exp(-t / 0.09)
    # Crujido húmedo.
    crunch = [0.0] * n
    for _ in range(140):
        pos = int(rng.uniform(0.02, 0.45) * SR)
        amp = rng.uniform(0.2, 1.0) * math.exp(-(pos / SR) / 0.25)
        for k in range(min(90, n - pos)):
            crunch[pos + k] += rng.gauss(0, 1) * amp * math.exp(-k / 14.0)
    crunch = normalize(filt(crunch, "bandpass", 1500, 1.2), 1.0)
    sig = mix((normalize(teeth, 1.0), 0.9), (jaw, 0.9), (crunch, 0.45))
    return reverb(soft_clip(normalize(sig, 1.0), 1.3), mix=0.15, size=1.0, tail=0.5)


def breath(seed):
    rng = random.Random(seed)
    inhale, exhale = 1.25, 1.55
    n_in = int(inhale * SR)
    n_ex = int(exhale * SR)
    bq = [Biquad() for _ in range(2)]
    out = []
    for i in range(n_in + n_ex):
        if i % 64 == 0:
            if i < n_in:
                k = i / n_in
                bq[0].set_bandpass(420 + 260 * k, 2.5)
                bq[1].set_bandpass(1150 + 300 * k, 3.0)
            else:
                k = (i - n_in) / n_ex
                bq[0].set_bandpass(380 - 120 * k, 2.5)
                bq[1].set_bandpass(900 - 200 * k, 3.0)
        if i < n_in:
            t = i / n_in
            env = math.sin(math.pi * t) ** 1.5 * 0.55
        else:
            t = (i - n_in) / n_ex
            env = (math.sin(math.pi * min(1.0, t * 1.3)) ** 0.8) * (1 - t) ** 0.5
        x = rng.gauss(0, 1)
        out.append((bq[0].process(x) + bq[1].process(x) * 0.5) * env)
    out = normalize(out, 1.0)
    # Un poco de voz en la exhalación (ronquido grave).
    hum = titan_voice(exhale, [(0, 52), (exhale, 44)], [(0, vowel("u")), (exhale, vowel("u"))],
                      [(0, 0), (0.3, 0.35), (exhale - 0.3, 0.2), (exhale, 0)], seed,
                      breath=0.2, fry=0.6, fry_rate=18, drive=1.0, brightness=0.5)
    sig = mix((out, 1.0), (offset(normalize(hum, 0.5), inhale), 0.6))
    return reverb(sig, mix=0.2, size=1.2, tail=0.7)


def main():
    print("Generando sonidos de titanes en", OUT_DIR)
    write_wav("titan_groan_1.wav", groan(101, 3.2, 62))
    write_wav("titan_groan_2.wav", groan(202, 2.6, 70))
    write_wav("titan_groan_3.wav", groan(303, 3.6, 55))
    write_wav("titan_roar_1.wav", roar(401))
    write_wav("titan_roar_2.wav", roar(402, pitch=0.82, length=3.4))
    write_wav("titan_hurt_1.wav", hurt(501))
    write_wav("titan_hurt_2.wav", hurt(502))
    write_wav("titan_hurt_3.wav", hurt(503))
    write_wav("titan_death_scream.wav", death())
    write_wav("titan_bodyfall.wav", bodyfall())
    write_wav("titan_chomp_1.wav", chomp(601))
    write_wav("titan_chomp_2.wav", chomp(602))
    write_wav("titan_footstep_1.wav", step(701))
    write_wav("titan_footstep_2.wav", step(702))
    write_wav("titan_footstep_3.wav", step(703))
    write_wav("titan_breath.wav", breath(801))


if __name__ == "__main__":
    main()
