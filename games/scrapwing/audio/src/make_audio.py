#!/usr/bin/env python3
"""Synthesises Scrapwing's sound effects into audio/sfx/*.wav (stack/04-art-and-audio.md).

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files: if git shows a sound
changed, someone changed its recipe on purpose. Music isn't made here; it comes from
the owner's Suno tracks.

    python3 games/scrapwing/audio/src/make_audio.py            # every sound
    python3 games/scrapwing/audio/src/make_audio.py shot medal  # just these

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


# --- building blocks (Rustline's) ---------------------------------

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
# click and error are Boomtown's and Iron East's recipes, so the studio's games share a
# voice for the same moments.


def boom(length, start, end, ring, seed, bright=1500):
    """An explosion: a falling low thump under a burst of filtered noise."""
    tt = t(length)
    body = tone(np.geomspace(start, end, len(tt)), length) * decay(ring, length, attack=0.002)
    crack = lowpass(noise(length, seed), np.geomspace(bright, 120, len(tt))) * decay(ring * 1.4, length, attack=0.001)
    return 0.8 * body + 1.1 * crack


# --- the sounds ------------------------------------------------------------------------

def click():
    return tone(1800, 0.03, "triangle") * decay(0.006, 0.03)


def shot():
    # Fired about 12 times a second: short, soft, and high enough to sit over the music.
    length = 0.06
    tt = t(length)
    return tone(np.linspace(1500, 900, len(tt)), length, "triangle") * decay(0.012, length) + 0.25 * highpass(noise(length, 1), 3000) * decay(0.006, length)


def enemy_shot():
    length = 0.09
    tt = t(length)
    return tone(np.linspace(700, 420, len(tt)), length, "square") * decay(0.025, length) * 0.7


def arc():
    length = 0.1
    crackle = band(noise(length, 3), 1500, 7000) * decay(0.03, length)
    buzz = tone(110, length, "saw") * decay(0.04, length)
    return crackle + 0.4 * buzz


def dart():
    length = 0.14
    tt = t(length)
    return band(noise(length, 4), 800, 4000) * swell(length, 0.03, 0.05) + 0.3 * tone(np.linspace(600, 1200, len(tt)), length) * decay(0.05, length)


def buster():
    return thump(0.12, start=200, end=90, ring=0.04, seed=5)


def explode():
    return boom(0.45, 160, 45, 0.11, 6)


def explode_big():
    return boom(1.0, 120, 30, 0.25, 7, bright=2200)


def explode_boss():
    length = 3.0
    out = boom(length, 90, 22, 0.8, 8, bright=2500)
    for k, s in enumerate([0.25, 0.6, 1.0, 1.5]):
        out += 0.7 * at(s, boom(1.0, 140, 35, 0.2, 20 + k), length)
    return out * fade_out(int(length * RATE), 0.3)


def bomb():
    length = 1.6
    tt = t(length)
    whoomp = boom(length, 70, 25, 0.5, 9, bright=900)
    sweep = band(noise(length, 10), 300, np.geomspace(6000, 400, len(tt))) * swell(length, 0.05, 0.6, 0.2)
    return whoomp + 0.8 * sweep


def die():
    length = 1.2
    tt = t(length)
    fall = tone(np.geomspace(900, 80, len(tt)), length, "saw") * swell(length, 0.01, 0.5, 0.2)
    return 0.6 * fall + boom(length, 140, 30, 0.3, 11)


def powerup():
    length = 0.5
    out = np.zeros(int(length * RATE))
    for k, n in enumerate(["C5", "E5", "G5", "C6"]):
        out += at(k * 0.07, tone(note(n), 0.2, "triangle") * decay(0.08, 0.2), length)
    return out


def medal():
    length = 0.35
    return (tone(note("E6"), length) + 0.5 * tone(note("B6"), length) + 0.2 * tone(note("E7"), length)) * decay(0.09, length, attack=0.001)


def extend():
    length = 1.1
    out = np.zeros(int(length * RATE))
    for k, n in enumerate(["G4", "C5", "E5", "G5"]):
        out += at(k * 0.1, tone(note(n), 0.7, "square") * swell(0.7, 0.01, 0.3), length)
    return out * 0.6


def warning():
    # Three rises of a two-tone siren: the boss is coming (3 s, the warning's length).
    length = 3.0
    out = np.zeros(int(length * RATE))
    for k in range(3):
        cyc = 0.9
        tt = t(cyc)
        f = np.where(tt < cyc / 2, 520, 390)
        out += at(k * 1.0, tone(f, cyc, "square") * swell(cyc, 0.02, 0.8, 0.05), length)
    return lowpass(out, 3000)


def ping():
    # A bullet bursting on the hull: a short metallic tick.
    length = 0.12
    return (tone(2400, length) + 0.6 * tone(3710, length)) * decay(0.018, length, attack=0.0005) + 0.4 * highpass(noise(length, 12), 4000) * decay(0.008, length)


SOUNDS = {
    "click": (click, -12),
    "shot": (shot, -22),
    "enemy_shot": (enemy_shot, -20),
    "arc": (arc, -18),
    "dart": (dart, -20),
    "buster": (buster, -16),
    "explode": (explode, -8),
    "explode_big": (explode_big, -5),
    "explode_boss": (explode_boss, -3),
    "bomb": (bomb, -4),
    "die": (die, -5),
    "powerup": (powerup, -10),
    "medal": (medal, -12),
    "extend": (extend, -8),
    "warning": (warning, -14),
    "ping": (ping, -18),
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
