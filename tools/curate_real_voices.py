"""Selecciona y limpia las frases reales de cada personaje para que no suenen
cosas raras en el juego.

Entrada: assets/audio/voices/<id>/real_*.wav (tools/split_cast_voices.ps1).
Salida:  assets/audio/voices/<id>/voz_XX.wav + lista en voice_lines.json.

Descarta:
  - duración < 0.7 s (ruidos, respiraciones) o > 5.5 s (suelen llevar música);
  - fondo continuo (música/ambiente): sin pausas entre sílabas;
  - saturación (muchas muestras al tope);
  - frases cortadas a mitad de palabra (empiezan o acaban con mucha energía);
  - tono muy distinto al del personaje (probablemente otra persona).
Arregla: recorta silencios, iguala el volumen (RMS) y suaviza entrada/salida.

    python tools/curate_real_voices.py
"""
import json
import math
import os
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICES = os.path.join(ROOT, "assets", "audio", "voices")
CAST = ["levi", "eren_jaeger", "mikasa", "armin", "jean", "connie", "sasha", "marco", "reiner", "bertholdt",
        "annie", "thomas", "ian", "rico", "mitabi", "pixis", "narrador"]
MAX_KEEP = 12
TARGET_RMS = 0.12


def read(path):
    with wave.open(path) as w:
        sr, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
        d = struct.unpack("<%dh" % (n * ch), w.readframes(n))
    return [sum(d[i:i + ch]) / (ch * 32768.0) for i in range(0, len(d), ch)], sr


def write(path, x, sr):
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(struct.pack("<%dh" % len(x), *[int(max(-32767, min(32767, v * 32767))) for v in x]))


def envelope(x, sr, ms=20):
    hop = max(1, int(sr * ms / 1000))
    return [math.sqrt(sum(v * v for v in x[i:i + hop]) / hop) for i in range(0, len(x) - hop, hop)], hop


def f0(x, sr):
    """Tono por autocorrelación normalizada sobre los tramos con voz (mediana)."""
    size = int(sr * 0.04)
    vals = []
    step = max(size, len(x) // 30)
    for s in range(0, len(x) - size, step):
        fr = x[s:s + size:2]
        e = sum(v * v for v in fr)
        if e / len(fr) < 0.0004:
            continue
        best, lag_best = 0.0, 0
        lo, hi = int(sr / 2 / 400), int(sr / 2 / 70)
        for lag in range(lo, hi):
            c = sum(fr[i] * fr[i + lag] for i in range(len(fr) - lag))
            nrm = c / (e + 1e-9)
            if nrm > best:
                best, lag_best = nrm, lag
        if best > 0.45 and lag_best:
            vals.append(sr / (2.0 * lag_best))
    if not vals:
        return None
    vals.sort()
    return vals[len(vals) // 2]


def analyse(path):
    x, sr = read(path)
    dur = len(x) / sr
    env, hop = envelope(x, sr)
    if not env:
        return None
    peak_env = max(env) or 1e-9
    # Recorte de silencios (umbral relativo).
    thr = peak_env * 0.06
    a = next((i for i, v in enumerate(env) if v > thr), 0)
    b = len(env) - next((i for i, v in enumerate(reversed(env)) if v > thr), 0)
    x = x[max(0, a * hop - int(0.06 * sr)): min(len(x), b * hop + int(0.12 * sr))]
    env, hop = envelope(x, sr)
    dur = len(x) / sr
    quiet = sum(1 for v in env if v < peak_env * 0.12) / max(1, len(env))
    clip = sum(1 for v in x if abs(v) > 0.985) / max(1, len(x))
    edge = max(env[0], env[-1]) / peak_env if env else 1.0
    return {"x": x, "sr": sr, "dur": dur, "quiet": quiet, "clip": clip, "edge": edge, "f0": f0(x, sr)}


def main():
    path = os.path.join(VOICES, "voice_lines.json")
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    report = {}
    for cid in CAST:
        folder = os.path.join(VOICES, cid)
        if not os.path.isdir(folder):
            continue
        for old in os.listdir(folder):
            if old.startswith("voz_") and old.endswith(".wav"):
                os.remove(os.path.join(folder, old))
        items = []
        for name in sorted(os.listdir(folder)):
            if name.startswith("real_") and name.endswith(".wav"):
                a = analyse(os.path.join(folder, name))
                if a:
                    a["name"] = name
                    items.append(a)
        reasons = {}
        ok = []
        for a in items:
            why = None
            if a["dur"] < 0.7:
                why = "corta"
            elif a["dur"] > 5.5:
                why = "larga/música"
            elif a["quiet"] < 0.08 and a["dur"] > 1.6:
                why = "fondo continuo"
            elif a["clip"] > 0.002:
                why = "saturada"
            elif a["edge"] > 0.45:
                why = "cortada"
            if why:
                reasons[why] = reasons.get(why, 0) + 1
            else:
                ok.append(a)
        pitches = sorted(a["f0"] for a in ok if a["f0"])
        if len(pitches) >= 4:
            med = pitches[len(pitches) // 2]
            kept = []
            for a in ok:
                p = a["f0"]
                # Se tolera el salto de octava del detector (x2 / x0.5).
                if p and min(abs(math.log2(p / med)), abs(math.log2(p / med) - 1), abs(math.log2(p / med) + 1)) > 0.45:
                    reasons["otra voz"] = reasons.get("otra voz", 0) + 1
                else:
                    kept.append(a)
            ok = kept
        # Las mejores: con pausas naturales y duración media.
        ok.sort(key=lambda a: abs(a["dur"] - 2.2) - a["quiet"])
        ok = ok[:MAX_KEEP]
        names = []
        for i, a in enumerate(ok):
            x = a["x"]
            rms = math.sqrt(sum(v * v for v in x) / len(x)) or 1e-9
            g = min(TARGET_RMS / rms, 0.95 / (max(abs(v) for v in x) or 1e-9))
            x = [v * g for v in x]
            n = min(int(a["sr"] * 0.05), len(x) // 4)
            for k in range(n):
                f = k / n
                x[k] *= f
                x[-1 - k] *= f
            nm = "voz_%02d" % (i + 1)
            write(os.path.join(folder, nm + ".wav"), x, a["sr"])
            names.append(nm)
        report[cid] = (len(items), len(names), reasons)
        if cid in data:
            data[cid]["voice_clips"] = names
            data[cid]["prefer_clips"] = bool(names)
        print("%-12s %2d frases -> %2d buenas   descartadas: %s" % (cid, len(items), len(names), reasons))
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent="\t")


if __name__ == "__main__":
    main()
