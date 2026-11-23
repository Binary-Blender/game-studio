#!/usr/bin/env python3
"""Synthesises Iron East's sound effects into audio/sfx/*.wav (stack/04-art-and-audio.md).

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files: if git shows a sound
changed, someone changed its recipe on purpose. Music isn't made here; it comes from
the owner's Suno tracks.

    python3 games/iron-east/audio/src/make_audio.py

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


# --- building blocks ---------------------------------------------------------------------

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


def decay(seconds, length, attack=0.003):
    """A quick attack, then an exponential fall that's near silent at the end."""
    tt = t(length)
    env = np.exp(-tt / seconds)
    rise = np.clip(tt / attack, 0, 1)
    return env * rise * fade_out(len(tt))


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


# --- the sounds -------------------------------------------------------------------------
# Each returns float samples in -1..1; write() normalises them to the peak given in SOUNDS.
# click, error, fixed, star, win and lose are Boomtown's recipes, so the studio's games
# share a voice for the same moments.

def error():
    """A click that can't happen (coins, already built): two dull low blips."""
    length = 0.2
    a = tone(190, 0.08, "square") * decay(0.025, 0.08)
    b = tone(150, 0.1, "square") * decay(0.03, 0.1)
    return lowpass(at(0, a, length) + at(0.09, b, length), 1200)


def click():
    """A button press: a tiny, bright tick."""
    length = 0.05
    return tone(1900, length) * decay(0.008, length, attack=0.001)


def fixed():
    """A repair: three ratchet clicks, then a rising two-note chime."""
    length = 0.55
    out = np.zeros(int(length * RATE))
    for i in range(3):
        out += at(i * 0.06, highpass(noise(0.03, 9 + i), 1500) * decay(0.008, 0.03), length)
    for i, n in enumerate(["C6", "G6"]):
        out += 0.8 * at(0.2 + i * 0.1, tone(note(n), 0.25) * decay(0.08, 0.25), length)
    return out


def star():
    """A star on the results card: a clear, short bell."""
    length = 0.55
    bell = tone(note("G6"), length) + 0.35 * tone(note("G6") * 2.76, length) + 0.2 * tone(note("G6") * 5.4, length)
    return bell * decay(0.16, length, attack=0.002)


def win():
    """The town booms: a bright brassy fanfare that lands on a held major chord."""
    length = 1.8
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["C5", "E5", "G5"]):
        out += at(i * 0.12, tone(note(n), 0.2, "saw") * decay(0.12, 0.2, attack=0.01), length)
    chord_len = length - 0.4
    chord = sum(tone(note(n), chord_len, "saw") for n in ["C5", "E5", "G5", "C6"]) / 3
    swell = np.minimum(t(chord_len) / 0.05, 1) * np.exp(-t(chord_len) / 0.7) * fade_out(int(chord_len * RATE), 0.2)
    out += at(0.36, chord * swell, length)
    return lowpass(out, 4200)


def lose():
    """Time's up: a short, falling, slightly wobbly phrase."""
    length = 1.2
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["G4", "F#4", "F4"]):
        out += at(i * 0.22, tone(note(n), 0.2, "triangle") * decay(0.12, 0.2, attack=0.01), length)
    last = t(0.55)
    wobble = note("E4") * (1 + 0.012 * np.sin(2 * np.pi * 6 * last))
    out += at(0.66, tone(wobble, 0.55, "triangle") * decay(0.25, 0.55, attack=0.01), length)
    return out


def whistle():
    """A train sets off: a steam whistle, two reedy pipes a third apart, breathy at the start."""
    length = 0.9
    tt = t(length)
    bend = 1 + 0.03 * np.minimum(tt / 0.08, 1) - 0.03
    pipes = sum(tone(note(n) * bend, length, "saw") * w for n, w in [("A4", 1.0), ("C#5", 0.8), ("E5", 0.5)])
    breath = highpass(noise(length, 21), 1800) * 0.25
    env = np.minimum(tt / 0.06, 1) * np.exp(-np.maximum(tt - 0.5, 0) / 0.15) * fade_out(len(tt), 0.05)
    return lowpass((pipes / 2.3 + breath) * env, 3200)


def track():
    """A line is built: hammered spikes, a quick clack-clack-clack of steel."""
    length = 0.5
    out = np.zeros(int(length * RATE))
    for i, (when, pitch) in enumerate([(0.0, 1500), (0.11, 1700), (0.22, 1400), (0.3, 1800)]):
        hit = tone(pitch, 0.12) * 0.6 + tone(pitch * 2.7, 0.12) * 0.3 + highpass(noise(0.12, 30 + i), 2000) * 0.5
        out += at(when, hit * decay(0.02, 0.12, attack=0.001), length)
    return out


def cash():
    """A delivery pays: a little cash-register ding with a coin rattle."""
    length = 0.4
    ding = (tone(note("E6"), length) + 0.4 * tone(note("E6") * 2.0, length) + 0.2 * tone(note("B6") * 2, length)) * decay(0.1, length, attack=0.001)
    rattle = highpass(noise(0.06, 40), 3500) * decay(0.015, 0.06)
    return ding * 0.8 + at(0.0, rattle, length)


def bell():
    """A quarter ends: a station bell, two strokes."""
    length = 1.1
    out = np.zeros(int(length * RATE))
    base = note("D5")
    for i in range(2):
        stroke = (tone(base, 0.7) + 0.5 * tone(base * 2.4, 0.7) + 0.3 * tone(base * 3.9, 0.7)) * decay(0.22, 0.7, attack=0.002)
        out += at(i * 0.32, stroke, length)
    return out


def clank():
    """A breakdown: a metallic clank, a hiss of escaping steam."""
    length = 0.7
    hit = (tone(220, 0.3) + 0.6 * tone(220 * 2.9, 0.3) + 0.4 * tone(220 * 5.1, 0.3)) * decay(0.06, 0.3, attack=0.001)
    hiss = highpass(noise(0.55, 50), 2500) * np.minimum(t(0.55) / 0.05, 1) * np.exp(-t(0.55) / 0.25) * fade_out(int(0.55 * RATE))
    return at(0, hit, length) + 0.5 * at(0.12, hiss, length)


def sold():
    """Money raised (a bond or shares): a rising pair of bright notes and a coin."""
    length = 0.4
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["G5", "D6"]):
        out += at(i * 0.08, tone(note(n), 0.2, "triangle") * decay(0.07, 0.2), length)
    return out + 0.5 * at(0.16, highpass(noise(0.05, 60), 3500) * decay(0.012, 0.05), length)


def bankrupt():
    """Bankruptcy: a long, sinking steam horn that runs out of breath."""
    length = 1.8
    tt = t(length)
    sink = np.linspace(1.0, 0.8, len(tt))
    horn = sum(tone(note(n) * sink, length, "saw") * w for n, w in [("F3", 1.0), ("A#3", 0.7), ("C#4", 0.5)])
    env = np.minimum(tt / 0.1, 1) * np.exp(-tt / 0.9) * fade_out(len(tt), 0.1)
    return lowpass(horn * env, 1800)


SOUNDS = {
    "click": (click, -16),
    "error": (error, -15),
    "fixed": (fixed, -9),
    "star": (star, -8),
    "win": (win, -4),
    "lose": (lose, -6),
    "whistle": (whistle, -12),
    "track": (track, -11),
    "cash": (cash, -15),
    "bell": (bell, -10),
    "clank": (clank, -9),
    "sold": (sold, -12),
    "bankrupt": (bankrupt, -6),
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
    print(f"  {name:11s} {len(samples) / RATE:5.2f} s   peak {peak_db:4d} dBFS   rms {rms:6.1f} dBFS")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for name, (recipe, peak_db) in SOUNDS.items():
        if not only or name in only:
            write(name, recipe(), peak_db)
