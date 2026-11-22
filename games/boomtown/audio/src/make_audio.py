#!/usr/bin/env python3
"""Synthesises Boomtown's sound effects into audio/sfx/*.wav (stack/04-art-and-audio.md).

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files: if git shows a sound
changed, someone changed its recipe on purpose. Music isn't made here; it comes from
the owner's Suno tracks.

    python3 games/boomtown/audio/src/make_audio.py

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

def pop():
    """A building grows: a round, bubbly blip that glides up. Pitched up in-game per combo."""
    length = 0.16
    glide = np.linspace(520, 1040, int(length * RATE)) ** 1.0
    body = tone(glide, length) + 0.3 * tone(glide * 2, length)
    return body * decay(0.045, length, attack=0.002)


def place():
    """A lot is painted: a soft wooden tok."""
    length = 0.12
    body = tone(np.linspace(330, 250, int(length * RATE)), length) * decay(0.03, length)
    knock = lowpass(noise(length, 1), 2500) * decay(0.008, length)
    return body + 0.5 * knock


def road():
    """A road tile: a low, gritty thud."""
    length = 0.12
    thud = tone(np.linspace(150, 90, int(length * RATE)), length) * decay(0.035, length)
    grit = lowpass(noise(length, 2), 1800) * decay(0.02, length)
    return thud + 0.6 * grit


def bulldoze():
    """Something is cleared: a crunch that falls away, with a rumble under it."""
    length = 0.36
    crunch = lowpass(noise(length, 3), np.linspace(3500, 400, int(length * RATE))) * decay(0.09, length)
    rumble = tone(np.linspace(90, 55, int(length * RATE)), length) * decay(0.12, length)
    return crunch + 0.7 * rumble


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


def combo_up():
    """The multiplier goes up: a quick rising three-note sparkle."""
    length = 0.32
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["C6", "E6", "G6"]):
        out += at(i * 0.06, tone(note(n), 0.16, "square") * decay(0.05, 0.16), length)
    return lowpass(out, 5000)


def combo_lost():
    """The combo runs out: two soft notes falling."""
    length = 0.36
    a = tone(note("G4"), 0.16, "triangle") * decay(0.07, 0.16)
    b = tone(np.linspace(note("D4"), note("C4"), int(0.2 * RATE)), 0.2, "triangle") * decay(0.09, 0.2)
    return at(0, a, length) + at(0.14, b, length)


def fire():
    """A fire breaks out: a two-tone alarm, urgent but not shrill."""
    length = 0.72
    out = np.zeros(int(length * RATE))
    for i in range(4):
        f = 880 if i % 2 == 0 else 660
        beep = tone(f, 0.16, "square") * decay(0.2, 0.16, attack=0.005)
        out += at(i * 0.18, beep, length)
    return lowpass(out, 3000) * fade_out(len(out))


def fire_out():
    """A fire is put out: a hiss of water, then a little chime."""
    length = 0.6
    hiss = highpass(lowpass(noise(0.4, 4), np.linspace(7000, 1500, int(0.4 * RATE))), 600) * decay(0.15, 0.4, attack=0.02)
    chime = (tone(note("E6"), 0.35) + 0.4 * tone(note("B6"), 0.35)) * decay(0.12, 0.35)
    return at(0, hiss, length) + 0.6 * at(0.22, chime, length)


def burned():
    """A building burns down: a low collapse with crackles."""
    length = 0.7
    rumble = lowpass(noise(length, 5), np.linspace(900, 150, int(length * RATE))) * decay(0.25, length, attack=0.01)
    rng = np.random.default_rng(6)
    crackle = np.zeros(int(length * RATE))
    for start in rng.uniform(0.0, 0.45, 9):
        crackle += at(start, highpass(noise(0.02, int(start * 1000)), 2000) * decay(0.006, 0.02), length)
    fall = tone(np.linspace(110, 45, int(length * RATE)), length) * decay(0.3, length)
    return rumble + 0.5 * crackle + 0.6 * fall


def tick():
    """The last ten seconds: a dry clock tick."""
    length = 0.06
    return highpass(tone(1200, length) * decay(0.012, length, attack=0.001), 400)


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


def star():
    """A star on the results card: a clear, short bell."""
    length = 0.55
    bell = tone(note("G6"), length) + 0.35 * tone(note("G6") * 2.76, length) + 0.2 * tone(note("G6") * 5.4, length)
    return bell * decay(0.16, length, attack=0.002)


def turn():
    """The map turns: a soft swoosh up and down."""
    length = 0.28
    sweep = np.concatenate([np.linspace(500, 3000, int(0.14 * RATE)), np.linspace(3000, 700, int(length * RATE) - int(0.14 * RATE))])
    whoosh = highpass(lowpass(noise(length, 7), sweep), 300)
    env = np.sin(np.pi * t(length) / length) ** 2
    return whoosh * env


def power_down():
    """A blackout: a buzzing whine falling away, with a crackle."""
    length = 0.6
    whine = tone(np.linspace(440, 90, int(length * RATE)), length, "saw") * decay(0.25, length, attack=0.005)
    buzz = tone(np.linspace(120, 60, int(length * RATE)), length, "square") * decay(0.3, length)
    crackle = highpass(noise(0.08, 8), 2500) * decay(0.02, 0.08)
    return lowpass(whine * 0.7 + buzz * 0.4, 2500) + at(0.0, crackle, length)


def fixed():
    """A repair: three ratchet clicks, then a rising two-note chime."""
    length = 0.55
    out = np.zeros(int(length * RATE))
    for i in range(3):
        out += at(i * 0.06, highpass(noise(0.03, 9 + i), 1500) * decay(0.008, 0.03), length)
    for i, n in enumerate(["C6", "G6"]):
        out += 0.8 * at(0.2 + i * 0.1, tone(note(n), 0.25) * decay(0.08, 0.25), length)
    return out


def honk():
    """A traffic jam: two cars honking, slightly out of tune with each other."""
    length = 0.5
    out = np.zeros(int(length * RATE))
    for start, (f1, f2) in ((0.0, (392, 494)), (0.22, (370, 466))):
        horn = (tone(f1, 0.16, "square") + tone(f2, 0.16, "square")) * decay(0.3, 0.16, attack=0.01)
        out += at(start, horn, length)
    return lowpass(out, 2200)


def cleared():
    """A jam cleared: an engine revving up and away."""
    length = 0.45
    rev = tone(np.linspace(70, 220, int(length * RATE)), length, "saw") * decay(0.22, length, attack=0.02)
    whoosh = highpass(lowpass(noise(length, 10), np.linspace(800, 4000, int(length * RATE))), 400) * decay(0.15, length, attack=0.05)
    return lowpass(rev, 1500) + 0.5 * whoosh


# id -> (recipe, peak in dBFS). Quieter peaks for sounds that repeat a lot.
SOUNDS = {
    "pop": (pop, -9),
    "place": (place, -10),
    "road": (road, -11),
    "bulldoze": (bulldoze, -8),
    "error": (error, -15),
    "click": (click, -16),
    "combo_up": (combo_up, -12),
    "combo_lost": (combo_lost, -10),
    "fire": (fire, -13),
    "fire_out": (fire_out, -7),
    "burned": (burned, -6),
    "tick": (tick, -14),
    "win": (win, -4),
    "lose": (lose, -6),
    "star": (star, -8),
    "turn": (turn, -13),
    "power_down": (power_down, -10),
    "fixed": (fixed, -9),
    "honk": (honk, -12),
    "cleared": (cleared, -11),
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
