#!/usr/bin/env python3
"""Synthesises The Wren Palace's sound effects into audio/sfx/*.wav
(stack/04-art-and-audio.md): quiet, soft sounds for a book you walk through.

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files. Music isn't made here;
it comes from the owner's Suno tracks.

    python3 games/wren-palace/audio/src/make_audio.py

Prints each sound's length, peak and loudness (RMS). Somebody still has to listen.
"""

import os
import sys
import wave

import numpy as np

PINNED_NUMPY = "2.1.3"
if np.__version__ != PINNED_NUMPY:
    sys.exit(f"make_audio.py needs numpy {PINNED_NUMPY}, not {np.__version__}")

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sfx")


def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def tone(freq, seconds):
    n = int(seconds * RATE)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def env(seconds, attack, decay_rate):
    x = t(seconds)
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x * decay_rate)


def noise(seconds, seed):
    return np.random.default_rng(seed).uniform(-1, 1, int(seconds * RATE))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be an array (a sweep)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / RATE)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def bell(freq, seconds, decay):
    """A soft glassy bell: a sine and two inharmonic partials."""
    e = env(seconds, 0.004, decay)
    return e * (tone(freq, seconds) + 0.35 * tone(freq * 2.76, seconds) * np.exp(-t(seconds) * decay) + 0.15 * tone(freq * 5.4, seconds) * np.exp(-t(seconds) * decay * 2))


def pad(n, seconds):
    out = np.zeros(int(seconds * RATE))
    out[:len(n)] += n[:len(out)]
    return out


def click():
    s = 0.05
    return 0.5 * lowpass(noise(s, 1), 3000) * env(s, 0.001, 90) + 0.2 * tone(1400, s) * env(s, 0.001, 120)


def page():
    """A page turning: a brushed swish of filtered noise."""
    s = 0.32
    x = t(s)
    shape = np.sin(np.pi * np.clip(x / s, 0, 1)) ** 2
    sweep = 900 + 2600 * (x / s)
    return 0.55 * lowpass(noise(s, 2), sweep) * shape


def take():
    s = 0.25
    return 0.35 * bell(660, s, 18) + 0.3 * lowpass(noise(s, 3), 1800) * env(s, 0.002, 40)


def shift():
    """Sinking through time: a slow low swell with a shimmer and a falling glide."""
    s = 1.6
    x = t(s)
    swell = np.sin(np.pi * np.clip(x / s, 0, 1)) ** 1.5
    low = tone(110 + 0 * x, s) + 0.5 * tone(165, s)
    glide = tone(880 * np.exp(-x * 0.8), s) * 0.18
    shimmer = lowpass(noise(s, 4), 5000) * 0.15 * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * x))
    return 0.4 * swell * (low * 0.5 + glide + shimmer)


def chime():
    s = 1.2
    """A small glass chime: two bells, the second a moment later."""
    second = np.concatenate([np.zeros(int(0.09 * RATE)), 0.7 * bell(1318.5, s - 0.09, 4.5)])
    return 0.35 * (bell(1046.5, s, 4) + pad(second, s))


def reclaim():
    """Something set back where it belongs: a rising three-note bell figure over a warm swell."""
    s = 2.4
    out = np.zeros(int(s * RATE))
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        start = int(i * 0.16 * RATE)
        b = bell(f, s - i * 0.16, 2.6)
        out[start:start + len(b)] += 0.6 * b[:len(out) - start]
    x = t(s)
    warm = (tone(261.6, s) + 0.5 * tone(392, s)) * np.sin(np.pi * np.clip(x / s, 0, 1)) * 0.25
    return 0.32 * (out + warm)


SOUNDS = {"click": click, "page": page, "take": take, "shift": shift, "chime": chime, "reclaim": reclaim}


def write(name, x):
    x = np.clip(x, -1, 1)
    fade = min(len(x), int(0.01 * RATE))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"{name:8s} {len(x) / RATE:5.2f}s peak {np.max(np.abs(x)):.2f} rms {np.sqrt(np.mean(x ** 2)):.3f}")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        write(name, SOUNDS[name]())
