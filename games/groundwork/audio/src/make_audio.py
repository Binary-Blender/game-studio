"""Every sound, worked out from scratch (no recordings): python3 -I audio/src/make_audio.py
Writes audio/sfx/*.wav and audio/manifest.json."""
import json
import os
import site
import sys
import wave

sys.path.append(site.getusersitepackages())
import numpy as np  # noqa: E402

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rng = np.random.default_rng(8)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def band(x, low, high):
    """Keeps only these pitches (soft edges)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    k = 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * k, len(x))


def noise(sec, low, high):
    x = band(rng.normal(size=int(sec * SR)), low, high)
    return x / (np.abs(x).max() + 1e-9)


def fall(sec, rate, attack=0.004):
    x = t(sec)
    return np.minimum(x / attack, 1) * np.exp(-x * rate)


def put(out, x, at, k=1.0):
    i = int(at * SR)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += x[:n] * k


def thud(freq, sec, rate):
    x = t(sec)
    return np.sin(2 * np.pi * (freq * x + freq * 0.05 * (1 - np.exp(-x * 25)))) * fall(sec, rate)


def rattle(sec, many, low, high, rate, spread=1.0):
    """Lumps landing one after another."""
    out = np.zeros(int(sec * SR))
    for _ in range(many):
        at = min(rng.random() ** spread, 1) * sec * 0.75
        n = rng.uniform(0.02, 0.09)
        lo = rng.uniform(low, high)
        put(out, noise(n + 0.05, lo * 0.6, lo * 1.8) * fall(n + 0.05, rate * rng.uniform(0.7, 1.5), 0.001), at, rng.uniform(0.2, 1))
    return out


def seamless(x, fade=0.25):
    n = int(fade * SR)
    k = np.linspace(0, 1, n)
    head = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return np.concatenate([head, x[n:-n]])


def engine():
    """A big diesel turning over: a knock for each cylinder, and the block humming with it."""
    sec = 2.0
    out = np.zeros(int(sec * SR))
    per = 44                       # firings in the loop, a whole number so it joins up
    x = t(sec)
    shape = [1.0, 0.82, 0.93, 0.78, 0.97, 0.85]
    for k in range(per):
        hit = thud(78, 0.16, 26) * 0.9 + thud(141, 0.16, 40) * 0.35
        hit[: int(0.03 * SR)] += noise(0.03, 700, 3200) * fall(0.03, 130, 0.001) * 0.28
        w = np.zeros_like(out)
        put(w, hit, 0, shape[k % 6])
        out += np.roll(w, int(k * sec / per * SR))
    hum = sum(np.sin(2 * np.pi * h * per / sec / 2 * x + h) / h for h in (1, 2, 3, 4, 6)) * 0.22
    air = noise(sec + 0.25, 180, 1100)
    return out * 0.7 + hum + seamless(air)[: len(out)] * 0.12


def beeper():
    x = t(1.0)
    on = (x < 0.5) * np.minimum(np.minimum(x / 0.01, np.maximum(0.5 - x, 0) / 0.01), 1)
    return (np.sin(2 * np.pi * 1240 * x) + 0.25 * np.sin(2 * np.pi * 2480 * x)) * on


def crash(big):
    sec = 2.4 if big else 1.1
    out = np.zeros(int(sec * SR))
    put(out, thud(44 if big else 70, sec * 0.6, 7 if big else 14), 0, 1.0)
    put(out, noise(sec, 60, 900 if big else 1500) * fall(sec, 3.6 if big else 7.5), 0, 0.8)
    put(out, rattle(sec, 46 if big else 16, 500, 3200, 34, 1.7), 0.02, 0.42)
    return out


def strike():
    out = np.zeros(int(0.9 * SR))
    put(out, thud(92, 0.4, 13), 0, 1)
    put(out, noise(0.3, 300, 3000) * fall(0.3, 24, 0.001), 0, 0.8)
    for f, k in ((610, 0.2), (1030, 0.12), (1710, 0.07)):
        put(out, np.sin(2 * np.pi * f * t(0.7)) * fall(0.7, 9), 0, k)
    put(out, rattle(0.8, 12, 700, 3000, 40), 0.06, 0.4)
    return out


def slide(sec, low, high, many):
    x = t(sec)
    swell = np.minimum(x / (sec * 0.25), 1) * np.clip((sec - x) / (sec * 0.45), 0, 1)
    return noise(sec, low, high) * swell * 0.7 + rattle(sec, many, 400, 2400, 42) * 0.55 + band(noise(sec, 40, 160), 40, 160) * swell * 0.5


def river():
    sec = 8.5
    a = noise(sec, 120, 700) * (0.75 + 0.25 * np.sin(2 * np.pi * t(sec) / 4.25))
    b = noise(sec, 900, 3800) * (0.6 + 0.4 * np.sin(2 * np.pi * t(sec) / 2.83 + 1)) * 0.25
    wind = noise(sec, 60, 260) * (0.6 + 0.4 * np.sin(2 * np.pi * t(sec) / 8.5 + 2)) * 0.6
    return seamless(a * 0.6 + b + wind, 0.5)


def flood():
    x = t(5.0)
    return noise(5, 50, 1600) * np.minimum(x / 1.2, 1) * np.clip((5 - x) / 2.2, 0, 1) + band(noise(5, 30, 110), 30, 110) * np.minimum(x / 0.8, 1) * np.clip((5 - x) / 2.5, 0, 1)


def notes(seq, sec, rate, tone=(1, 0.35, 0.15)):
    out = np.zeros(int(sec * SR))
    for at, f in seq:
        x = t(sec - at)
        put(out, sum(k * np.sin(2 * np.pi * f * (i + 1) * x) for i, k in enumerate(tone)) * fall(sec - at, rate, 0.006), at)
    return out


def crush():
    """The jaw closing on concrete, over and over, with stones cracking and running down the belt."""
    sec = 2.4
    n = int(sec * SR)
    out = np.zeros(n)
    beats = 10
    for k in range(beats):
        w = np.zeros(n)
        put(w, thud(52, 0.2, 16), 0, rng.uniform(0.7, 1.0))
        put(w, noise(0.16, 250, 2100) * fall(0.16, 26, 0.002), 0.01, rng.uniform(0.35, 0.8))
        out += np.roll(w, int(k * sec / beats * SR))
    for _ in range(52):
        w = np.zeros(n)
        lo = rng.uniform(600, 2600)
        put(w, noise(0.09, lo * 0.6, lo * 1.8) * fall(0.09, 48, 0.001), 0, rng.uniform(0.08, 0.38))
        out += np.roll(w, rng.integers(n))
    return out + seamless(noise(sec + 0.25, 70, 420))[:n] * 0.4


def bog():
    """Wind over wet grass, water somewhere, and a few frogs."""
    sec = 11.0
    x = t(sec)
    wind = noise(sec, 90, 520) * (0.55 + 0.45 * np.sin(2 * np.pi * x / 11.0 + 1)) + noise(sec, 1200, 4200) * (0.5 + 0.5 * np.sin(2 * np.pi * x / 5.5)) * 0.2
    out = wind * 0.8
    for at, f in ((1.4, 610), (1.75, 640), (4.6, 540), (7.1, 700), (7.4, 690), (7.75, 705), (9.3, 560)):
        s = t(0.22)
        put(out, np.sin(2 * np.pi * f * s) * (0.5 + 0.5 * np.sin(2 * np.pi * 46 * s)) * np.sin(np.pi * s / 0.22) ** 2, at, 0.09)
    return seamless(out, 0.5)


SOUNDS = {
    # id: [samples, volume in dB, shortest gap in ms]
    "engine": [engine(), 0, 0],
    "beeper": [beeper(), -10, 0],
    "river": [river(), -19, 0],
    "crash": [crash(False), -8, 70],
    "crash_big": [crash(True), -4, 140],
    "strike": [strike(), -7, 120],
    "scoop": [slide(0.9, 150, 1500, 14), -11, 150],
    "load": [slide(1.0, 90, 1300, 22), -10, 150],
    "tip": [slide(2.4, 70, 1200, 60), -7, 200],
    "breach": [flood(), -3, 1000],
    "click": [notes([(0, 1400)], 0.06, 90, (1, 0.2)) + np.pad(noise(0.02, 1500, 6000) * fall(0.02, 200, 0.001), (0, int(0.06 * SR) - int(0.02 * SR))) * 0.5, -17, 30],
    "order": [notes([(0, 620), (0.075, 930)], 0.28, 20), -14, 60],
    "held": [notes([(0, 392), (0.16, 523), (0.32, 659), (0.5, 784)], 1.9, 3.2, (1, 0.45, 0.25, 0.1)), -9, 1500],
    "crush": [crush(), -3, 0],
    "bog": [bog(), -20, 0],
}

if __name__ == "__main__":
    os.makedirs(ROOT + "/sfx", exist_ok=True)
    manifest = {"sounds": {}, "music": {}}
    for name, (x, db, gap) in SOUNDS.items():
        x = np.asarray(x, float)
        x = x - x.mean()
        x = np.tanh(x / np.abs(x).max() * 1.15) * 0.86
        if name not in ("engine", "beeper", "river", "crush", "bog"):          # loops must stay whole
            n = min(int(0.02 * SR), len(x) // 3)
            x[-n:] *= np.linspace(1, 0, n)
        with wave.open(f"{ROOT}/sfx/{name}.wav", "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        manifest["sounds"][name] = {"file": f"sfx/{name}.wav", "volume_db": db, "min_gap_ms": gap}
        print(name, "%.1f s" % (len(x) / SR), "loudness %.2f" % np.sqrt((x ** 2).mean()))
    json.dump(manifest, open(ROOT + "/manifest.json", "w"), indent=2)
