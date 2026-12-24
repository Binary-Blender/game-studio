#!/usr/bin/env python3
"""Synthesises Faraway Greens' sound effects into audio/sfx/*.wav (stack/04-art-and-audio.md).

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files: if git shows a sound
changed, someone changed its recipe on purpose. Music isn't made here; it comes from
the owner's Suno tracks.

    python3 games/faraway-greens/audio/src/make_audio.py            # every sound
    python3 games/faraway-greens/audio/src/make_audio.py hit cup  # just these

Prints each sound's length, peak and loudness (RMS) so new sounds can be matched to
the old ones. Somebody still has to listen.
"""

import os
import sys
import wave

import numpy as np

PINNED_NUMPY = "2.1.3"   # requirements.txt
if np.__version__ != PINNED_NUMPY:
    sys.exit(f"make_audio.py needs numpy {PINNED_NUMPY} (requirements.txt), not {np.__version__}")

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sfx")


# --- building blocks (the studio's) ---------------------------------

def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def tone(freq, seconds, shape="sine"):
    """An oscillator. freq may be a number or an array (a glide), one value per sample."""
    n = int(seconds * RATE)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    if shape == "sine":
        return np.sin(phase)
    if shape == "triangle":
        return 2 / np.pi * np.arcsin(np.sin(phase))
    if shape == "square":   # soft: the first few odd harmonics, no harsh aliasing
        return sum(np.sin(k * phase) / k for k in (1, 3, 5, 7)) * 0.8
    if shape == "saw":      # soft brassy saw from the first eight harmonics
        return sum(np.sin(k * phase) / k for k in range(1, 9)) * 0.6
    raise ValueError(shape)


def noise(seconds, seed):
    return np.random.default_rng(seed).uniform(-1, 1, int(seconds * RATE))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a number or an array (a sweep)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def band(x, low, high):
    """A rough band-pass: what's left between two one-pole filters."""
    return lowpass(highpass(x, low), high)


def decay(seconds, length, attack=0.003):
    """A quick attack, then an exponential fall that's near silent at the end."""
    tt = t(length)
    env = np.exp(-tt / seconds)
    rise = np.clip(tt / attack, 0, 1)
    return env * rise * fade_out(len(tt))


def swell(length, attack, hold_decay, tail=0.05):
    """A slower rise, an exponential fall, and a fade at the end (horns, hums)."""
    tt = t(length)
    return np.minimum(tt / attack, 1) * np.exp(-tt / hold_decay) * fade_out(len(tt), tail)


def fade_out(n, tail=0.01):
    """A short ramp to zero at the very end, so no sound ends with a click."""
    env = np.ones(n)
    k = min(n, int(tail * RATE))
    env[n - k:] = np.linspace(1, 0, k)
    return env


def at(seconds, sound, length):
    """Places `sound` starting `seconds` into a silent clip `length` long."""
    out = np.zeros(int(length * RATE))
    i = int(seconds * RATE)
    j = min(len(out), i + len(sound))
    out[i:j] += sound[: j - i]
    return out


def note(name):
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + 12 * (octave - 4)) / 12)


def thump(length, start=120, end=42, ring=0.1, seed=0):
    """A heavy, low impact: a falling sine and a puff of low noise."""
    tt = t(length)
    drop = end + (start - end) * np.exp(-tt / 0.04)
    body = tone(drop, length) * decay(ring, length, attack=0.001)
    puff = lowpass(noise(length, seed), 900) * decay(ring * 0.5, length, attack=0.001)
    return body + 0.7 * puff


# --- the sounds -------------------------------------------------------------------------
# Each returns float samples in -1..1; write() normalises them to the peak given in SOUNDS.

def bell(freq, length, ring, parts=((1, 1.0), (2.76, 0.45), (5.4, 0.2))):
    return sum(a * tone(freq * k, length) * decay(ring / k ** 0.6, length, attack=0.001) for k, a in parts)


def pluck(name, length=0.5, ring=0.16):
    """A soft wooden bar: the voice of every little tune in the game."""
    f = note(name)
    return tone(f, length) * decay(ring, length, 0.002) + 0.3 * tone(f * 4, length) * decay(ring * 0.25, length, 0.001)


def tune(notes, length, ring=0.18):
    out = np.zeros(int(length * RATE))
    for when, name, loud in notes:
        out += loud * at(when, pluck(name, 0.9, ring), length)
    return out


def click():
    return tone(1500, 0.04, "triangle") * decay(0.008, 0.04)


def tick():
    return pluck("E5", 0.12, 0.03) + 0.2 * highpass(noise(0.12, 1), 4000) * decay(0.004, 0.12)


def hit():
    # A crack, a short woody body, and the air going with it.
    length = 0.45
    crack = band(noise(length, 2), 1200, 7000) * decay(0.012, length, 0.0005)
    body = tone(620, length) * decay(0.03, length, 0.0005) + 0.6 * tone(1370, length) * decay(0.016, length, 0.0005)
    whoosh = band(noise(length, 3), 500, 2600) * swell(length, 0.04, 0.1, 0.1)
    return crack + body + 0.35 * whoosh + 0.4 * thump(length, 170, 80, 0.03, 4)


def putt():
    length = 0.16
    return tone(880, length) * decay(0.022, length, 0.0005) + 0.5 * tone(2100, length) * decay(0.008, length, 0.0005) + 0.2 * thump(length, 200, 120, 0.02, 5)


def perfect():
    return bell(note("B5"), 0.8, 0.2) + 0.7 * at(0.06, bell(note("E6"), 0.74, 0.22), 0.8)


def land():
    """A ball into turf: a dull thud and a brush of grass, with no click at the front."""
    length = 0.24
    return lowpass(thump(length, 105, 50, 0.045, 6), 500) + 0.6 * band(noise(length, 7), 200, 900) * decay(0.04, length, 0.006)


def stone():
    length = 0.18
    return tone(1150, length) * decay(0.018, length, 0.0005) + 0.6 * tone(2680, length) * decay(0.009, length, 0.0005) + 0.4 * thump(length, 220, 110, 0.02, 8)


def sand():
    length = 0.4
    return band(noise(length, 9), 700, 5200) * swell(length, 0.006, 0.07, 0.15) + 0.4 * thump(length, 110, 60, 0.03, 10)


def knock():
    length = 0.2
    return tone(430, length) * decay(0.03, length, 0.0005) + 0.5 * tone(1010, length) * decay(0.016, length, 0.0005) + 0.25 * band(noise(length, 11), 800, 4000) * decay(0.008, length, 0.0005)


def leaves():
    length = 0.6
    return highpass(noise(length, 12), 2200) * swell(length, 0.02, 0.14, 0.2) * (0.6 + 0.4 * np.sign(tone(31, length)) * lowpass(noise(length, 13), 60) * 6)


def splash():
    length = 1.1
    tt = t(length)
    plunge = band(noise(length, 14), 250, np.geomspace(5000, 700, len(tt))) * swell(length, 0.012, 0.24, 0.3)
    drops = np.zeros(len(tt))
    rng = np.random.default_rng(15)
    for _ in range(14):
        when = 0.18 + rng.random() * 0.6
        f = rng.uniform(700, 1900)
        drops += rng.uniform(0.1, 0.3) * at(when, tone(np.linspace(f, f * 1.7, int(0.06 * RATE)), 0.06) * decay(0.018, 0.06), length)
    return plunge + 0.5 * thump(length, 130, 50, 0.08, 16) + 0.5 * drops


def oops():
    return tune([(0, "E4", 1), (0.16, "D#4", 1), (0.32, "D4", 1.1)], 1.0, 0.22)


def rewind():
    length = 0.6
    tt = t(length)
    return tone(np.geomspace(300, 1500, len(tt)) * (1 + 0.04 * np.sin(2 * np.pi * 22 * tt)), length, "triangle") * swell(length, 0.12, 0.35, 0.15)


def drum():
    # A steel pan the size of a house.
    length = 1.1
    return thump(length, 190, 88, 0.22, 17) + 0.55 * bell(note("A3"), length, 0.3, ((1, 1), (2.02, 0.7), (3.01, 0.35), (4.2, 0.2)))


def load():
    length = 0.9
    clank = bell(210, length, 0.12, ((1, 1), (2.7, 0.8), (4.3, 0.6), (6.1, 0.3)))
    return clank + 0.8 * at(0.35, clank[: int(0.5 * RATE)] * 0.8, length) + 0.4 * band(noise(length, 18), 100, 600) * swell(length, 0.3, 0.4, 0.2)


def cannon():
    length = 1.8
    tt = t(length)
    body = tone(np.geomspace(120, 28, len(tt)), length) * decay(0.3, length, 0.002)
    crack = lowpass(noise(length, 19), np.geomspace(4200, 130, len(tt))) * decay(0.34, length, 0.001)
    return body + 1.2 * crack


def boost():
    length = 0.7
    tt = t(length)
    return tone(np.geomspace(170, 900, len(tt)), length, "saw") * swell(length, 0.05, 0.22, 0.2) * 0.6 + 0.3 * band(noise(length, 20), 900, 6000) * swell(length, 0.1, 0.2, 0.2)


def sizzle():
    # A ball in lava: a gulp, then a long hiss.
    length = 1.6
    tt = t(length)
    hiss = band(noise(length, 27), np.geomspace(700, 3400, len(tt)), 9000) * swell(length, 0.05, 0.45, 0.5)
    spit = np.clip(lowpass(noise(length, 28), 40) * 9, 0, 1)
    return thump(length, 110, 40, 0.1, 29) * 0.8 + hiss * (0.55 + 0.6 * spit)


def gurgle():
    # A ball dropping down a wet pipe, and what's under it stirring.
    length = 1.3
    out = 0.35 * band(noise(length, 30), 90, 420) * swell(length, 0.6, 0.4, 0.3)
    rng = np.random.default_rng(31)
    for k in range(11):
        f = rng.uniform(150, 340) * (1 + k * 0.05)
        out += rng.uniform(0.3, 0.7) * at(0.06 + k * 0.1 + rng.uniform(0, 0.04), tone(np.linspace(f, f * 1.9, int(0.12 * RATE)), 0.12) * decay(0.04, 0.12, 0.01), length)
    return out


def whoosh():
    # A geyser going up.
    length = 2.4
    tt = t(length)
    jet = band(noise(length, 32), 160, np.geomspace(900, 6500, len(tt))) * swell(length, 0.12, 0.8, 0.8)
    return jet + 0.9 * thump(length, 90, 34, 0.25, 33) + 0.35 * lowpass(noise(length, 34), 160) * swell(length, 0.05, 0.7, 0.8) * 3


def ring():
    length = 1.4
    return sum(at(k * 0.07, bell(note(n), length - k * 0.07, 0.35), length) for k, n in enumerate(["E5", "G#5", "B5", "E6", "G#6"]))


def cup():
    # Rattle, rattle, drop.
    length = 0.6
    out = np.zeros(int(length * RATE))
    for when, f, loud in ((0, 900, 0.7), (0.05, 760, 0.8), (0.1, 840, 0.6), (0.17, 420, 1.1), (0.27, 380, 0.5), (0.34, 360, 0.25)):
        out += loud * at(when, tone(f, 0.18) * decay(0.028, 0.18, 0.0005) + 0.4 * tone(f * 2.4, 0.18) * decay(0.012, 0.18, 0.0005), length)
    return out


def cup_done():
    return tune([(0, "C5", 1), (0.14, "E5", 1)], 1.0)


def par():
    return tune([(0, "C5", 1), (0.13, "E5", 1), (0.26, "G5", 1.1)], 1.3)


def birdie():
    return tune([(0, "C5", 1), (0.11, "E5", 1), (0.22, "G5", 1), (0.33, "C6", 1.1), (0.52, "G5", 0.8), (0.63, "C6", 1.2), (0.63, "E6", 0.8)], 2.0, 0.25)


def ace():
    out = tune([(0, "C5", 1), (0.1, "E5", 1), (0.2, "G5", 1), (0.3, "C6", 1), (0.4, "E6", 1), (0.5, "G6", 1.1), (0.8, "F6", 0.9), (0.95, "G6", 1.2), (0.95, "C6", 0.9), (0.95, "E6", 0.9)], 3.0, 0.4)
    return out + 0.5 * at(0.95, bell(note("C7"), 2.0, 0.6), 3.0)


def fanfare():
    out = np.zeros(int(3.2 * RATE))
    for when, names in ((0, ("C4", "G4", "C5", "E5")), (0.36, ("F4", "A4", "C5", "F5")), (0.6, ("G4", "B4", "D5", "G5")), (0.96, ("C4", "G4", "C5", "E5", "G5", "C6"))):
        for n in names:
            out += at(when, pluck(n, 2.0, 0.45), 3.2)
    return out


def seamless(x, blend=1.0):
    """Folds a clip's end over its start, so it loops without a seam."""
    k = int(blend * RATE)
    fade = np.linspace(0, 1, k)
    out = x[:-k].copy()
    out[:k] = out[:k] * np.sqrt(fade) + x[-k:] * np.sqrt(1 - fade)
    return out


def alpine():
    # High wind that rises and falls, and a bird now and then.
    length = 25.0
    tt = t(length)
    gust = 0.55 + 0.3 * np.sin(2 * np.pi * tt / 12) + 0.15 * np.sin(2 * np.pi * tt / 4.8 + 1)
    out = band(noise(length, 21), 180, 300 + 520 * gust) * gust
    rng = np.random.default_rng(22)
    for when in (3.2, 3.55, 10.4, 17.1, 17.4, 17.75):
        f = rng.uniform(2500, 3400)
        n = int(0.16 * RATE)
        chirp = tone(np.linspace(f, f * 1.25, n) + 250 * np.sin(np.linspace(0, 30, n)), 0.16) * swell(0.16, 0.03, 0.09, 0.04)
        out += 0.035 * at(when, chirp, length)
    return seamless(out)


def tropic():
    # Two sets of waves, out of step, over a warm breeze.
    length = 25.0
    tt = t(length)
    surf = np.zeros(len(tt))
    for period, shift, seed in ((8.0, 0.0, 23), (6.0, 2.6, 24)):
        k = ((tt + shift) % period) / period
        swell_ = np.where(k < 0.3, (k / 0.3) ** 2, np.exp(-(k - 0.3) * 4.2))
        surf += band(noise(length, seed), 220, 500 + 2600 * swell_) * (0.12 + swell_)
    return seamless(surf + 0.25 * lowpass(noise(length, 25), 400))


def desert():
    # Dry wind over rock, a thread of crickets, and a hawk a long way up.
    length = 25.0
    tt = t(length)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * tt / 12 + 0.6) * np.sin(2 * np.pi * tt / 8)
    out = band(noise(length, 26), 160, 420 + 700 * gust) * gust * 0.8
    chirr = np.sin(2 * np.pi * 4100 * tt) * np.clip(np.sin(2 * np.pi * 17 * tt), 0, 1) ** 2
    out += 0.018 * chirr * np.clip(np.sin(2 * np.pi * tt / 6 + 1), 0, 1)
    for when, f in ((5.2, 2500), (16.4, 2300)):
        n = int(1.1 * RATE)
        cry = tone(np.concatenate([np.linspace(f * 0.85, f, n // 8), np.linspace(f, f * 0.68, n - n // 8)]) + 35 * np.sin(np.linspace(0, 150, n)), 1.1) * swell(1.1, 0.08, 0.4, 0.6)
        out += 0.05 * at(when, cry, length)
    return seamless(out)


def heights():
    # Thin, steady wind a long way up, with nothing in it but itself.
    length = 25.0
    tt = t(length)
    gust = 0.6 + 0.4 * np.sin(2 * np.pi * tt / 24 + 2) * np.sin(2 * np.pi * tt / 8)
    out = band(noise(length, 35), 240, 420 + 900 * gust) * gust
    whistle = band(noise(length, 36), 820, 900) * np.clip(gust - 0.55, 0, 1) * 2.2
    return seamless(out + 0.5 * whistle)


def volcano():
    # The ground grumbling under a slow sea, and lava ticking as it cools.
    length = 25.0
    tt = t(length)
    growl = lowpass(noise(length, 37), 85) * (0.55 + 0.45 * np.sin(2 * np.pi * tt / 12) * np.sin(2 * np.pi * tt / 4.8)) * 3.2
    k = (tt % 8.0) / 8.0
    swell_ = np.where(k < 0.3, (k / 0.3) ** 2, np.exp(-(k - 0.3) * 4.2))
    surf = band(noise(length, 38), 220, 500 + 1800 * swell_) * (0.1 + 0.6 * swell_)
    out = growl + surf
    rng = np.random.default_rng(39)
    for _ in range(60):
        n = 0.03
        out += rng.uniform(0.03, 0.12) * at(rng.uniform(1, length - 1), highpass(noise(n, int(rng.integers(1 << 30))), 1800) * decay(0.006, n), length)
    return seamless(out)


def water():
    # Falls somewhere round the bend.
    length = 25.0
    tt = t(length)
    pour = band(noise(length, 40), 260, 2400) * (0.85 + 0.15 * np.sin(2 * np.pi * tt / 6))
    return seamless(pour + 0.6 * lowpass(noise(length, 41), 380) + 0.12 * highpass(noise(length, 42), 4200))


SOUNDS = {
    "sizzle": (sizzle, -7), "gurgle": (gurgle, -8), "whoosh": (whoosh, -4),
    "heights": (heights, -18), "volcano": (volcano, -15), "water": (water, -20),
    "click": (click, -14), "tick": (tick, -13), "hit": (hit, -5), "putt": (putt, -9), "perfect": (perfect, -13),
    "land": (land, -10), "stone": (stone, -10), "sand": (sand, -9), "knock": (knock, -8), "leaves": (leaves, -13),
    "splash": (splash, -6), "oops": (oops, -10), "rewind": (rewind, -13), "drum": (drum, -5), "load": (load, -9),
    "cannon": (cannon, -2), "boost": (boost, -10), "ring": (ring, -9), "cup": (cup, -6), "cup_done": (cup_done, -10),
    "par": (par, -9), "birdie": (birdie, -8), "ace": (ace, -6), "fanfare": (fanfare, -6),
    "alpine": (alpine, -18), "tropic": (tropic, -16), "desert": (desert, -18),
}


def write(name, samples, peak_db):
    peak = np.max(np.abs(samples))
    samples = samples / peak * 10 ** (peak_db / 20)
    pcm = np.round(samples * 32767).astype("<i2")
    path = os.path.join(OUT, f"{name}.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    rms = 20 * np.log10(np.sqrt(np.mean(samples ** 2)) + 1e-12)
    print(f"  {name:13s} {len(samples) / RATE:5.2f} s   peak {peak_db:4d} dBFS   rms {rms:6.1f} dBFS")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for name, (recipe, peak_db) in SOUNDS.items():
        if not only or name in only:
            write(name, recipe(), peak_db)
