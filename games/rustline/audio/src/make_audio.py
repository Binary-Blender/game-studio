#!/usr/bin/env python3
"""Synthesises Rustline's sound effects into audio/sfx/*.wav (stack/04-art-and-audio.md).

Every sound is a small recipe of oscillators, filtered noise and envelopes, with fixed
random seeds, so running this again writes byte-identical files: if git shows a sound
changed, someone changed its recipe on purpose. Music isn't made here; it comes from
the owner's Suno tracks (docs/music-brief.md).

    python3 games/rustline/audio/src/make_audio.py            # every sound
    python3 games/rustline/audio/src/make_audio.py hit wreck  # just these

Prints each sound's length, peak and loudness (RMS) so new sounds can be matched to
the old ones (and to Iron East's). Somebody still has to listen.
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


# --- building blocks (Iron East's, plus a few for metal) ---------------------------------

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


def metal(freq, length, ring, seed=0):
    """Struck scrap: inharmonic partials (a plate, not a bell) and a scrape of noise."""
    ratios = [(1.0, 1.0), (2.32, 0.6), (4.25, 0.4), (6.63, 0.25)]
    body = sum(w * tone(freq * r, length) for r, w in ratios) * decay(ring, length, attack=0.0008)
    scrape = highpass(noise(min(length, 0.03), seed), 2500) * decay(0.006, min(length, 0.03), attack=0.0005)
    return body / 2.25 + 0.6 * at(0, scrape, length)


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

def click():
    """A button press: a tiny, bright tick."""
    length = 0.05
    return tone(1900, length) * decay(0.008, length, attack=0.001)


def error():
    """A click that can't happen (not enough scrap, out of reach): two dull low blips."""
    length = 0.2
    a = tone(190, 0.08, "square") * decay(0.025, 0.08)
    b = tone(150, 0.1, "square") * decay(0.03, 0.1)
    return lowpass(at(0, a, length) + at(0.09, b, length), 1200)


def select():
    """A unit is picked: a small servo chirp that jumps up, with a relay tick."""
    length = 0.16
    tt = t(0.12)
    glide = 520 + 900 * (1 - np.exp(-tt / 0.03))
    chirp = tone(glide, 0.12, "square") * swell(0.12, 0.006, 0.05, 0.02)
    tick = highpass(noise(0.015, 101), 3000) * decay(0.003, 0.015, attack=0.0005)
    return lowpass(at(0.01, chirp, length), 3500) + 0.7 * at(0, tick, length)


def move_foot():
    """A walker moves: a light servo whir under three metal footfalls."""
    length = 0.6
    tt = t(length)
    whir_pitch = 340 + 60 * np.sin(2 * np.pi * 5 * tt) + 80 * tt
    whir = lowpass(tone(whir_pitch, length, "saw"), 1600) * swell(length, 0.05, 0.6, 0.08) * 0.35
    out = whir
    for i, when in enumerate([0.08, 0.27, 0.46]):
        step = thump(0.12, 160, 70, 0.03, seed=110 + i) * 0.8 + 0.35 * metal(900 + 70 * i, 0.12, 0.025, seed=120 + i)
        out = out + at(when, step, length)
    return out


def move_wheels():
    """A buggy moves: a little engine putters up and away, tyres hissing on grit."""
    length = 0.7
    tt = t(length)
    rpm = 62 + 40 * np.minimum(tt / 0.35, 1)
    putter = np.sin(np.pi * np.cumsum(rpm * 0.5) / RATE) ** 2   # a firing stroke every other turn
    engine = tone(rpm, length, "saw") * (0.6 + 0.4 * putter)
    engine = lowpass(engine, 900)
    whine = tone(rpm * 7, length) * 0.12
    grit = band(noise(length, 130), 1200, 4000) * 0.25
    env = swell(length, 0.05, 0.9, 0.12)
    return (engine + whine + grit) * env


def move_treads():
    """A tank moves: a low grinding rumble and the clatter of track links."""
    length = 0.85
    tt = t(length)
    rumble = lowpass(tone(48 + 6 * np.minimum(tt / 0.3, 1), length, "saw"), 400) * 0.9
    grind = band(noise(length, 140), 300, 1800) * (0.5 + 0.5 * np.sin(2 * np.pi * 9 * tt) ** 2) * 0.6
    out = rumble + grind
    for i in range(int(length * 11)):
        link = metal(620 + 45 * (i % 3), 0.05, 0.012, seed=150 + i)
        out = out + 0.45 * at(0.03 + i / 11, link, length)
    return out * swell(length, 0.06, 1.2, 0.12)


def move_air():
    """A gun drone flies: four rotors buzzing a little out of step, swelling as it passes."""
    length = 0.7
    tt = t(length)
    doppler = 1 + 0.035 * np.tanh((tt - 0.35) / 0.12) * -1   # a touch higher coming in, lower going away
    out = np.zeros(len(tt))
    for i, (f, phase) in enumerate([(176, 0.0), (181, 0.3), (186, 0.55), (191, 0.8)]):
        rotor = tone(f * doppler, length, "saw")
        chop = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(f * doppler / 6) / RATE + phase * 2 * np.pi) ** 2
        out += rotor * chop
    out = lowpass(out, 1800) * 0.4
    hum = tone(88 * doppler, length) * 0.5
    wash = band(noise(length, 260), 600, 3500) * 0.18
    env = swell(length, 0.18, 1.0, 0.15) * (0.55 + 0.45 * np.exp(-((tt - 0.33) / 0.17) ** 2))
    return (out + hum + wash) * env


def hit():
    """A shot lands: a cannon thump and the clang of metal struck."""
    length = 0.6
    boom = thump(length, 150, 40, 0.11, seed=160)
    clang = metal(410, 0.5, 0.12, seed=161)
    return boom + 0.75 * at(0.012, clang, length)


def artillery():
    """Artillery fires: a launch thump, a short falling whistle, a distant boom."""
    length = 1.2
    launch = thump(0.3, 180, 55, 0.07, seed=170)
    wl = 0.55
    tw = t(wl)
    fall = 2300 - 1400 * (tw / wl) ** 1.3
    whistle = tone(fall * (1 + 0.006 * np.sin(2 * np.pi * 18 * tw)), wl) * swell(wl, 0.08, 1.0, 0.04) * 0.22
    far = lowpass(thump(0.5, 90, 35, 0.16, seed=171), 500) + 0.5 * lowpass(noise(0.5, 172), 700) * decay(0.12, 0.5)
    return at(0, launch, length) + at(0.18, whistle, length) + 0.8 * at(0.7, far, length)


def wreck():
    """A machine is destroyed: an explosion, then scrap rattling down."""
    length = 1.3
    tt = t(0.9)
    blast = lowpass(noise(0.9, 180), 3500 * np.exp(-tt / 0.15) + 150) * decay(0.22, 0.9, attack=0.002)
    out = at(0, blast * 1.1, length) + at(0, thump(0.7, 110, 32, 0.2, seed=181), length)
    rng = np.random.default_rng(182)
    for i in range(11):
        when = 0.15 + 0.85 * (i / 11) ** 1.3 + rng.uniform(0, 0.04)
        freq = rng.uniform(700, 2400)
        out += (0.5 - 0.035 * i) * at(when, metal(freq, 0.12, 0.02, seed=190 + i), length)
    return out


def capture_tick():
    """Capturing: a ratchet, four quick clicks that climb a little."""
    length = 0.22
    out = np.zeros(int(length * RATE))
    for i in range(4):
        tick = highpass(noise(0.025, 200 + i), 1800) * decay(0.005, 0.025, attack=0.0005)
        ping = tone(2000 + 150 * i, 0.025) * decay(0.006, 0.025, attack=0.0005)
        out += at(i * 0.045, tick + 0.5 * ping, length)
    return out


def captured():
    """A building is taken: a bright rising two-note chime."""
    length = 0.75
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["E6", "B6"]):
        f = note(n)
        ring = 0.5 - 0.1 * i
        chime = (tone(f, ring) + 0.35 * tone(f * 2.76, ring) + 0.15 * tone(f * 5.4, ring)) * decay(0.14, ring, attack=0.002)
        out += at(i * 0.12, chime, length)
    return out


def income():
    """Scrap comes in: a few scrap clinks landing on the pile."""
    length = 0.45
    out = np.zeros(int(length * RATE))
    for i, (when, freq) in enumerate([(0.0, 1650), (0.07, 2100), (0.15, 1800), (0.22, 2500)]):
        out += (1 - 0.15 * i) * at(when, metal(freq, 0.15, 0.03, seed=210 + i), length)
    return out


def build():
    """A factory builds: two heavy clanks, then a hum powering up."""
    length = 1.0
    out = np.zeros(int(length * RATE))
    for i, when in enumerate([0.0, 0.16]):
        clank = metal(230 - 30 * i, 0.3, 0.07, seed=220 + i) + 0.6 * thump(0.3, 140, 60, 0.05, seed=222 + i)
        out += at(when, clank, length)
    hl = 0.62
    th = t(hl)
    hum_f = 110 * 2 ** (th / hl)
    hum = lowpass(tone(hum_f, hl, "saw"), 400 + 2000 * th / hl) * (np.minimum(th / 0.2, 1) * fade_out(len(th), 0.12))
    return out + 0.5 * at(0.36, hum, length)


def ability():
    """Overclock: a power-up that rises faster and faster, with a spark at the top."""
    length = 0.95
    rl = 0.75
    tr = t(rl)
    rise = 140 * 7 ** ((tr / rl) ** 1.6)
    flutter = 1 + 0.5 * np.sin(2 * np.pi * np.cumsum(8 + 40 * tr / rl) / RATE) ** 2
    charge = lowpass(tone(rise, rl, "saw"), 600 + 4000 * tr / rl) * flutter * np.minimum(tr / 0.05, 1) * fade_out(len(tr), 0.03)
    spark = (tone(note("E6"), 0.25) + 0.5 * tone(note("B6"), 0.25)) * decay(0.07, 0.25, attack=0.001)
    zap = highpass(noise(0.08, 230), 3000) * decay(0.02, 0.08, attack=0.001)
    return at(0, charge * 0.7, length) + 0.6 * at(0.7, spark, length) + 0.5 * at(0.7, zap, length)


def repair():
    """A repair drone mends a unit: a crackling weld sizzle, a zap, then a soft rising tone."""
    length = 0.6
    sl = 0.34
    ts = t(sl)
    rng = np.random.default_rng(271)
    crackle = np.repeat(rng.uniform(0.2, 1.0, int(sl * 200) + 1) ** 3, RATE // 200 + 1)[: len(ts)]
    sizzle = band(noise(sl, 270), 2500, 7000) * crackle * swell(sl, 0.01, 0.4, 0.05)
    zap_f = 900 + 1600 * np.exp(-t(0.06) / 0.015)
    zap = tone(zap_f, 0.06, "square") * decay(0.02, 0.06, attack=0.0008) * 0.5
    zl = 0.3
    tz = t(zl)
    rise = note("C6") * 2 ** (7 / 12 * np.minimum(tz / 0.12, 1))   # C6 sliding up to G6
    confirm = (tone(rise, zl) + 0.25 * tone(rise * 2, zl)) * swell(zl, 0.03, 0.25, 0.08) * 0.45
    out = at(0, sizzle, length) + at(0.02, zap, length) + at(0.16, zap * 0.7, length)
    return lowpass(out, 6000) + at(0.28, confirm, length)


def your_turn():
    """Your turn: a short, friendly two-tone horn that rises."""
    length = 0.75
    out = np.zeros(int(length * RATE))
    for when, n, nl in [(0.0, "A4", 0.2), (0.22, "D5", 0.5)]:
        f = note(n)
        horn = tone(f, nl, "saw") + 0.6 * tone(f * 1.5, nl, "saw")
        out += at(when, horn * swell(nl, 0.02, 0.5, 0.06), length)
    return lowpass(out, 2600)


def enemy_turn():
    """The enemy's turn: the same horn, lower, falling and rough."""
    length = 0.9
    out = np.zeros(int(length * RATE))
    for when, n, nl in [(0.0, "D3", 0.25), (0.28, "C#3", 0.6)]:
        f = note(n)
        tn = t(nl)
        growl = 1 + 0.01 * np.sin(2 * np.pi * 7 * tn)
        horn = tone(f * growl, nl, "saw") + tone(f * 1.006, nl, "saw") + 0.5 * tone(f * 1.5, nl, "saw")
        out += at(when, horn * swell(nl, 0.03, 0.6, 0.08), length)
    return lowpass(out, 1100)


def win():
    """Victory: a brassy rising call over hammer blows, landing on a held major chord."""
    length = 2.6
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["D4", "F#4", "A4"]):
        out += at(i * 0.16, tone(note(n), 0.22, "saw") * decay(0.14, 0.22, attack=0.01), length)
        out += 0.35 * at(i * 0.16, metal(700 + 120 * i, 0.15, 0.03, seed=240 + i), length)
    chord_len = 2.0
    chord = sum(tone(note(n), chord_len, "saw") for n in ["D4", "A4", "D5", "F#5"]) / 3
    out += at(0.5, chord * swell(chord_len, 0.05, 1.0, 0.3), length)
    out += 0.8 * at(0.5, thump(0.5, 130, 45, 0.12, seed=245), length)
    return lowpass(out, 4000)


def lose():
    """Defeat: a falling minor phrase, then the machine winds down and clunks."""
    length = 2.4
    out = np.zeros(int(length * RATE))
    for i, n in enumerate(["A3", "G3", "F3"]):
        out += at(i * 0.26, tone(note(n), 0.24, "saw") * decay(0.14, 0.24, attack=0.01), length)
    dl = 1.3
    td = t(dl)
    wind_down = note("D3") * (1 - 0.55 * (td / dl) ** 1.5)
    out += at(0.8, tone(wind_down, dl, "saw") * swell(dl, 0.04, 0.8, 0.2), length)
    out += 0.9 * at(2.0, thump(0.4, 90, 40, 0.1, seed=250) + 0.4 * metal(260, 0.4, 0.06, seed=251), length)
    return lowpass(out, 2200)


# name: (recipe, peak dBFS). Peaks and RMS sit in Iron East's range: interface sounds
# quiet, battle sounds in the middle, the stingers loudest.
SOUNDS = {
    "click": (click, -16),
    "error": (error, -15),
    "select": (select, -15),
    "move_foot": (move_foot, -12),
    "move_wheels": (move_wheels, -14),
    "move_treads": (move_treads, -14),
    "move_air": (move_air, -14),
    "hit": (hit, -6),
    "artillery": (artillery, -7),
    "wreck": (wreck, -5),
    "capture_tick": (capture_tick, -12),
    "captured": (captured, -9),
    "income": (income, -11),
    "build": (build, -9),
    "ability": (ability, -8),
    "repair": (repair, -13),
    "your_turn": (your_turn, -12),
    "enemy_turn": (enemy_turn, -11),
    "win": (win, -4),
    "lose": (lose, -6),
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
