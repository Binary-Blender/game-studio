"""Procedural music and sound effects for Return to Sender.

    python3 audio/src/make_audio.py            # writes audio/sfx/*.wav, audio/music/*.wav, audio/manifest.json

numpy only. Music is built *circularly*: every note tail, reverb tail and tape
wobble wraps around the loop length, so each track loops seamlessly by
construction. Mood: dusty, melancholy, warm (music box, vibraphone, soft pads,
brushed kit, tape); battle and boss with drive.
"""
import json
import wave
from pathlib import Path

import numpy as np

SR = 22050
ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(7)


# --- basics ----------------------------------------------------------------------

def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(n, attack, decay_rate):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t * decay_rate)


def env_adsr(n, a, d, s, r, hold):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-4), 1.0)
    e = np.where((t >= a) & (t < a + d), 1 - (1 - s) * (t - a) / max(d, 1e-4), e)
    e = np.where((t >= a + d) & (t < hold), s, e)
    e = np.where(t >= hold, s * np.exp(-(t - hold) / max(r, 1e-4) * 3), e)
    return e


def spectral(x, fn):
    """Zero-phase filter: multiply the spectrum by fn(freqs). Circular."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X * fn(f), len(x))


def lowpass(x, fc, order=2):
    return spectral(x, lambda f: 1 / (1 + (f / fc) ** (2 * order)) ** 0.5)


def highpass(x, fc, order=2):
    return spectral(x, lambda f: 1 - 1 / (1 + (np.maximum(f, 1e-3) / fc) ** (2 * order)) ** 0.5)


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def noise(n):
    return rng.standard_normal(n)


def pad_zeros(x, sec):
    return np.concatenate([x, np.zeros(int(sec * SR))])


def reverb_ir(seconds, damp=3000, decay=None):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = noise(n) * np.exp(-t * (decay or 6.9 / seconds))
    ir = lowpass(ir, damp)
    ir[0] = 0
    return ir / np.sqrt(np.sum(ir ** 2))


def convolve(x, ir, circular=False):
    n = len(x) if circular else len(x) + len(ir)
    X = np.fft.rfft(x, n)
    H = np.fft.rfft(ir, n)
    y = np.fft.irfft(X * H, n)
    return y[:len(x)] if circular else y


# --- instruments (return mono arrays) --------------------------------------------------

def music_box(f, vel=1.0, dur=2.4):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = (np.sin(2 * np.pi * f * t) * np.exp(-t * 2.2)
         + 0.35 * np.sin(2 * np.pi * f * 3.01 * t) * np.exp(-t * 6)
         + 0.18 * np.sin(2 * np.pi * f * 5.93 * t) * np.exp(-t * 11))
    click = highpass(noise(n), 3000) * np.exp(-t * 400) * 0.25
    return vel * (y + click) * np.clip(t / 0.002, 0, 1)


def vibes(f, vel=1.0, dur=3.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t * 5)
    trem = 1 + 0.22 * np.sin(2 * np.pi * 5.2 * t)
    return vel * y * trem * env_ad(n, 0.004, 1.3)


def pad_voice(f, dur, vel=1.0, bright=1.6, attack=0.9, release=1.6):
    n = int((dur + release) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det in (-0.0035, 0.0035, 0.0):
        ph = rng.uniform(0, 2 * np.pi, 9)
        for k in range(1, 9):
            fk = f * k * (1 + det)
            if fk > SR / 2.4:
                break
            y += np.sin(2 * np.pi * fk * t + ph[k]) / k ** bright
    e = env_adsr(n, attack, 0.6, 0.85, release, dur)
    return vel * y * e / 3


def bass(f, dur, vel=1.0, drive=1.5):
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t)
    y = np.tanh(drive * y) / np.tanh(drive)
    return vel * y * env_adsr(n, 0.008, 0.25, 0.6, 0.08, dur)


def pluck(f, vel=1.0, dur=0.6, bright=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, 14):
        if f * k > SR / 2.3:
            break
        y += np.sin(2 * np.pi * f * k * t) / k * np.exp(-t * (3 + k * 2.2 / bright))
    return vel * y * np.clip(t / 0.002, 0, 1)


def lead(f, dur, vel=1.0):
    n = int((dur + 0.1) * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) / 0.2, 0, 1)
    phase = 2 * np.pi * f * np.cumsum(vib) / SR
    y = sum(np.sin(k * phase) / k for k in (1, 3, 5, 7)) + 0.3 * np.sin(2 * phase)
    return vel * lowpass(y, 2600) * env_adsr(n, 0.02, 0.1, 0.8, 0.08, dur) * 0.6


def kick(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 45 + 80 * np.exp(-t * 30)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    y += 0.3 * lowpass(noise(n), 2000) * np.exp(-t * 120)
    return vel * y


def snare(vel=1.0):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    y = 0.7 * bandpass(noise(n), 1200, 7000) * np.exp(-t * 16) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return vel * y


def brush(vel=1.0, swish=0.18):
    n = int((swish + 0.05) * SR)
    t = np.arange(n) / SR
    e = np.clip(t / 0.02, 0, 1) * np.exp(-t * (5 / swish))
    return vel * bandpass(noise(n), 2000, 8000) * e * 0.6


def hat(vel=1.0, open_=False):
    n = int((0.25 if open_ else 0.05) * SR)
    t = np.arange(n) / SR
    return vel * highpass(noise(n), 6500) * np.exp(-t * (14 if open_ else 80)) * 0.5


def tom(f0=150, vel=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = f0 * (0.6 + 0.4 * np.exp(-t * 12))
    return vel * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)


def epiano(f, vel=1.0, dur=1.5, detune=0.0):
    """A soft electric piano (two-operator FM with a tine click and tremolo)."""
    n = int((dur + 0.7) * SR)
    t = np.arange(n) / SR
    f = f * (1 + detune)
    mod = np.sin(2 * np.pi * f * t) * (1.1 * np.exp(-t * 6) + 0.2)
    y = np.sin(2 * np.pi * f * t + mod) + 0.12 * np.sin(2 * np.pi * f * 14 * t) * np.exp(-t * 45)
    e = env_ad(n, 0.003, 1.4) * np.where(t > dur, np.exp(-(t - dur) * 7), 1.0)
    return vel * 0.6 * y * e * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * t))


def drip(f0, vel=1.0):
    """A water drop: a short sine that bends upward."""
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    f = f0 * (1 + 0.9 * (1 - np.exp(-t * 45)))
    return vel * np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.001, 28)


def soft_kick(vel, fc):
    """A kick through a low-pass: a distant thump. Padded so the filter can't wrap its tail round."""
    return lowpass(pad_zeros(kick(vel), 0.25), fc)


def echo(x, delay, fb=0.45, taps=5, lp=3000):
    """Tape echo that wraps round the loop (np.roll), so loops stay seamless."""
    d = int(round(delay * SR))
    y = x.copy()
    tap = x
    for _ in range(taps):
        tap = lowpass(np.roll(tap, d), lp, 1) * fb
        y += tap
    return y


# --- music engine ------------------------------------------------------------------------

SCALES = {"minor": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10], "major": [0, 2, 4, 5, 7, 9, 11],
          "phrygian": [0, 1, 3, 5, 7, 8, 10], "lydian": [0, 2, 4, 6, 7, 9, 11]}


class Track:
    def __init__(self, bpm, bars, beats=4):
        self.spb = 60.0 / bpm
        self.beats = beats
        self.bars = bars
        self.n = int(round(bars * beats * self.spb * SR))
        self.buses = {}

    def add(self, bus, beat, sig, gain=1.0):
        buf = self.buses.setdefault(bus, np.zeros(self.n))
        start = int(round(beat * self.spb * SR)) % self.n
        pos = 0
        while pos < len(sig):
            take = min(len(sig) - pos, self.n - start)
            buf[start:start + take] += sig[pos:pos + take] * gain
            pos += take
            start = 0

    def sec(self, beats):
        return beats * self.spb

    def mix(self, sends, master_lp=7000, wobble=0.0010, hiss=0.004, target_rms=0.13):
        dry = np.zeros(self.n)
        wet = np.zeros(self.n)
        for name, buf in self.buses.items():
            g, rv = sends.get(name, (1.0, 0.2))
            dry += buf * g
            wet += buf * g * rv
        ir = reverb_ir(min(2.6, self.n / SR / 2), damp=3200)
        out = dry + convolve(wet, ir, circular=True) * 0.9
        # tape: hiss, wow and flutter with whole cycles per loop so the seam stays clean
        out += lowpass(noise(self.n), 5000) * hiss * np.std(out)
        L = self.n / SR
        w1, w2 = max(1, round(0.4 * L)) / L, max(1, round(6.0 * L)) / L
        tt = np.arange(self.n) / SR
        shift = (wobble * np.sin(2 * np.pi * w1 * tt) + wobble * 0.15 * np.sin(2 * np.pi * w2 * tt)) * SR
        idx = (np.arange(self.n) + shift) % self.n
        out = np.interp(idx, np.arange(self.n + 1), np.concatenate([out, out[:1]]))
        out = lowpass(out, master_lp, order=1)
        out = highpass(out, 35)
        out = out / (np.sqrt(np.mean(out ** 2)) + 1e-9) * target_rms
        return np.tanh(out * 1.6) / 1.6 * 1.05


def chord_notes(root, scale, degree, kind="7", octave=4):
    sc = SCALES[scale]
    steps = {"triad": [0, 2, 4], "7": [0, 2, 4, 6], "9": [0, 2, 4, 6, 8], "sus": [0, 3, 4], "add9": [0, 2, 4, 8]}[kind]
    notes = []
    for s in steps:
        i = degree + s
        notes.append(root + 12 * (octave - 4) + sc[i % 7] + 12 * (i // 7))
    return notes


def voice(notes, low=50, high=67):
    out = []
    for m in notes:
        while m < low:
            m += 12
        while m > high:
            m -= 12
        out.append(m)
    return sorted(set(out))


def melody(track, inst, root, scale, prog, lo, hi, seed, density=0.5, vel=0.5, bus="mel", phrase_bars=2,
           rests_last=True, dur_scale=1.0):
    """Motif-based melody: one rhythm/contour motif per phrase, re-fitted to each chord."""
    r = np.random.default_rng(seed)
    beats = track.beats
    grid = [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5][: int(beats * 2)]
    motif = []
    for bar in range(phrase_bars):
        for g in grid:
            p = density * (1.6 if g == 0 else 1.0 if g == int(g) else 0.6)
            if r.random() < p:
                motif.append((bar * beats + g, r.integers(-3, 4)))
    if not motif:
        motif = [(0, 0)]
    sc = SCALES[scale]
    pool = [m for m in range(lo, hi + 1) if (m - root) % 12 in sc]
    centre = (lo + hi) // 2
    total = track.bars * beats
    phrase_len = phrase_bars * beats
    for p_i, start in enumerate(np.arange(0, total, phrase_len)):
        bar_i = int(start // beats)
        tones = set(n % 12 for n in prog[bar_i % len(prog)])
        last_phrase = start + phrase_len >= total
        cur = centre + r.integers(-3, 4)
        for k, (off, step) in enumerate(motif):
            if rests_last and last_phrase and off > phrase_len * 0.6:
                break
            target = cur + step * 2
            cands = sorted(pool, key=lambda m: abs(m - target) - (2 if m % 12 in tones and (off % 1 == 0) else 0))
            m = cands[0] if r.random() > 0.15 else cands[min(1, len(cands) - 1)]
            cur = m
            nxt = motif[k + 1][0] if k + 1 < len(motif) else phrase_len
            length = track.sec(max(0.5, nxt - off)) * dur_scale
            track.add(bus, start + off, inst(hz(m), vel * (0.85 + 0.3 * r.random()), length))


def build_track(name):
    if name == "title":
        T = Track(68, 16)
        root, sc = 50, "minor"  # D minor
        degs = [(0, "9"), (5, "7"), (2, "7"), (6, "add9")]   # Dm9 Bbmaj7 Fmaj7 C(add9)
        prog = [chord_notes(root, sc, d, k) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[(bar // 2) % 4]
            if bar % 2 == 0:
                for m in voice(ch, 50, 66):
                    T.add("pad", bar * 4, pad_voice(hz(m), T.sec(8) - 0.3, 0.18, attack=1.4))
                T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(7.5), 0.5, 1.1))
            for i, b in enumerate([0, 1.5, 3]):
                m = voice(ch, 62, 76)[(bar + i) % len(voice(ch, 62, 76))]
                T.add("box", bar * 4 + b, music_box(hz(m), 0.16))
            T.add("kit", bar * 4 + 1, brush(0.12, 0.3))
            T.add("kit", bar * 4 + 3, brush(0.15, 0.3))
        prog_b = [p for p in prog for _ in range(2)]
        melody(T, lambda f, v, d: vibes(f, v, max(d, 1.5)), root, sc, prog_b, 69, 81, 11, 0.32, 0.32, "mel")
        return T.mix({"pad": (1, .5), "bass": (.8, .1), "box": (1, .6), "kit": (.4, .3), "mel": (1, .55)}, target_rms=0.11)
    if name == "depot":
        T = Track(76, 16)
        root, sc = 57, "minor"  # A minor: Am7 Fmaj7 Cmaj7 G6
        degs = [(0, "7"), (5, "7"), (2, "7"), (6, "triad")]
        prog = [chord_notes(root, sc, d, k, 3) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for m in voice(ch, 48, 62):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.2, 0.11, bright=2.0))
            T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(1.5), 0.45, 1.2))
            T.add("bass", bar * 4 + 2.5, bass(hz(ch[0] - 12 + 7), T.sec(1), 0.3, 1.2))
            arp = voice(ch, 64, 79)
            for i in range(8):
                if i % 4 == 3 and bar % 2:
                    continue
                T.add("box", bar * 4 + i * 0.5, music_box(hz(arp[(i * 2 + bar) % len(arp)]), 0.11 + 0.04 * (i % 2 == 0)))
            T.add("kit", bar * 4 + 1, brush(0.1))
            T.add("kit", bar * 4 + 3, brush(0.12))
            T.add("kit", bar * 4, kick(0.12))
        melody(T, lambda f, v, d: vibes(f, v, max(d, 1.2)), root, sc, prog, 67, 79, 23, 0.38, 0.26, "mel", 4)
        return T.mix({"pad": (1, .4), "bass": (.9, .1), "box": (1, .5), "kit": (.5, .25), "mel": (1, .5)}, target_rms=0.11)
    if name == "road":
        T = Track(92, 16)
        root, sc = 52, "dorian"  # E dorian: Em7 A7 Cmaj7 D
        degs = [(0, "7"), (3, "7"), (5, "7"), (6, "triad")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for b, m in zip([0, 1, 2, 3], [ch[0], ch[0] + 7, ch[0] + 12, ch[0] + 10]):
                T.add("bass", bar * 4 + b, bass(hz(m - 24), T.sec(0.9), 0.42, 1.4))
            for m in voice(ch, 52, 67):
                T.add("keys", bar * 4 + 0.5, pluck(hz(m), 0.12, 1.2, 1.4))
                T.add("keys", bar * 4 + 2.5, pluck(hz(m), 0.09, 1.0, 1.4))
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.2, 0.05))
            for b in range(4):
                T.add("kit", bar * 4 + b, brush(0.12, 0.12))
                T.add("kit", bar * 4 + b + 2 / 3, hat(0.1))
            T.add("kit", bar * 4, kick(0.3))
            T.add("kit", bar * 4 + 2.5, kick(0.18))
            T.add("kit", bar * 4 + 1, snare(0.1))
            T.add("kit", bar * 4 + 3, snare(0.12))
        melody(T, lambda f, v, d: vibes(f, v, max(d, 1.0)), root, sc, prog, 64, 79, 31, 0.5, 0.3, "mel", 2)
        return T.mix({"bass": (1, .1), "keys": (1, .35), "pad": (1, .5), "kit": (.8, .2), "mel": (1, .45)}, target_rms=0.12)
    if name == "tower":
        T = Track(64, 12)
        root, sc = 48, "minor"  # C minor, unresolved
        degs = [(0, "add9"), (5, "7"), (3, "9"), (4, "triad")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[(bar // 3) % 4]
            if bar % 3 == 0:
                for m in voice(ch, 48, 64):
                    T.add("pad", bar * 4, pad_voice(hz(m), T.sec(12) - 0.4, 0.13, bright=1.4, attack=2.0, release=2.5))
                T.add("bass", bar * 4, pad_voice(hz(ch[0] - 24), T.sec(12) - 0.4, 0.3, bright=3.0, attack=1.5))
            for b in [0, 2]:
                T.add("pulse", bar * 4 + b, pluck(hz(ch[0] + 24), 0.07, 0.4, 0.6))
            if bar % 2:
                T.add("bell", bar * 4 + 1.5, music_box(hz(voice(ch, 72, 86)[-1]), 0.12, 3.0))
            T.add("kit", bar * 4 + 3.5, brush(0.06, 0.4))
        return T.mix({"pad": (1, .7), "bass": (.8, .2), "pulse": (1, .6), "bell": (1, .8), "kit": (1, .5)}, target_rms=0.10)
    if name == "suburb":
        T = Track(100, 16)
        root, sc = 53, "lydian"  # F lydian: bright but empty
        degs = [(0, "7"), (6, "7"), (5, "7"), (4, "7")]   # Fmaj7 Em7 Dm7 Cmaj7
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            T.add("bass", bar * 4, bass(hz(ch[0] - 24), T.sec(1.8), 0.4, 1.1))
            T.add("bass", bar * 4 + 2, bass(hz(ch[0] - 17), T.sec(1.8), 0.3, 1.1))
            for i, m in enumerate(voice(ch, 60, 76) * 2):
                T.add("box", bar * 4 + i * 0.5, music_box(hz(m), 0.1 + 0.03 * (i % 3 == 0)))
            for m in voice(ch, 50, 64):
                T.add("pad", bar * 4, pad_voice(hz(m) * 1.003, T.sec(4) - 0.2, 0.06, bright=2.2))
            for b in range(4):
                T.add("kit", bar * 4 + b + 0.5, hat(0.08))
            T.add("kit", bar * 4, kick(0.22))
            T.add("kit", bar * 4 + 2, brush(0.16, 0.15))
        melody(T, lambda f, v, d: vibes(f, v, max(d, 0.9)), root, sc, prog, 65, 81, 47, 0.45, 0.26, "mel", 2)
        return T.mix({"bass": (1, .1), "box": (1, .45), "pad": (1, .5), "kit": (.8, .25), "mel": (1, .45)}, target_rms=0.11)
    if name == "battle":
        T = Track(132, 16)
        root, sc = 45, "minor"  # A minor: Am F G Em
        degs = [(0, "triad"), (5, "triad"), (6, "triad"), (4, "triad")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for i in range(8):
                m = ch[0] - 12 + (12 if i in (3, 6) else 0)
                T.add("bass", bar * 4 + i * 0.5, bass(hz(m), T.sec(0.42), 0.5, 2.5))
            arp = voice(ch, 64, 79)
            for i in range(16):
                T.add("arp", bar * 4 + i * 0.25, pluck(hz(arp[i % len(arp)] + (12 if i % 8 == 7 else 0)), 0.1, 0.3, 1.8))
            for m in voice(ch, 52, 64):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.1, 0.06, attack=0.2, release=0.4))
            for b in range(4):
                T.add("kit", bar * 4 + b, kick(0.55 if b in (0, 2) else 0.3))
                T.add("kit", bar * 4 + b + 0.5, hat(0.18))
            T.add("kit", bar * 4 + 1, snare(0.45))
            T.add("kit", bar * 4 + 3, snare(0.5))
            if bar % 4 == 3:
                for k, b in enumerate([3, 3.25, 3.5, 3.75]):
                    T.add("kit", bar * 4 + b, tom(180 - k * 25, 0.4))
        melody(T, lead, root, sc, prog, 64, 81, 5, 0.55, 0.24, "mel", 2, dur_scale=0.9)
        return T.mix({"bass": (1, .05), "arp": (.9, .25), "pad": (1, .3), "kit": (.9, .12), "mel": (1, .3)},
                     master_lp=8500, wobble=0.0004, target_rms=0.15)
    if name == "boss":
        T = Track(144, 16)
        root, sc = 50, "phrygian"  # D phrygian: Dm Eb Dm C#dim-ish
        prog = [[50, 53, 57], [51, 55, 58], [50, 53, 57], [49, 52, 55]]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for i in range(16):
                if i in (0, 3, 6, 8, 10, 11, 14) or bar % 2:
                    T.add("bass", bar * 4 + i * 0.25, bass(hz(ch[0] - 24), T.sec(0.22), 0.5, 3.0))
            for m in ch:
                T.add("stab", bar * 4, pluck(hz(m + 12), 0.2, 0.5, 2.5))
                T.add("stab", bar * 4 + 1.5, pluck(hz(m + 12), 0.15, 0.4, 2.5))
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.1, 0.06, bright=1.2, attack=0.1, release=0.3))
            for b in range(4):
                T.add("kit", bar * 4 + b, kick(0.6))
                T.add("kit", bar * 4 + b + 0.5, hat(0.2, open_=(b == 3)))
                T.add("kit", bar * 4 + b + 0.75, hat(0.1))
            T.add("kit", bar * 4 + 1, snare(0.55))
            T.add("kit", bar * 4 + 3, snare(0.55))
            if bar % 2 == 1:
                for k in range(4):
                    T.add("kit", bar * 4 + 2 + k * 0.5, tom(140 - 15 * k, 0.45))
        melody(T, lead, root, sc, prog, 62, 77, 13, 0.5, 0.22, "mel", 2, dur_scale=0.8)
        return T.mix({"bass": (1, .05), "stab": (.9, .3), "pad": (1, .3), "kit": (.9, .1), "mel": (1, .3)},
                     master_lp=9000, wobble=0.0003, target_rms=0.16)
    if name == "victory":
        T = Track(112, 8)
        root, sc = 48, "major"
        degs = [(0, "triad"), (4, "triad"), (5, "7"), (3, "triad"), (0, "triad"), (1, "7"), (4, "triad"), (0, "add9")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        fanfare = [(0, 72), (0.5, 76), (1, 79), (2, 84), (3, 83), (3.5, 79)]
        for bar in range(T.bars):
            ch = prog[bar]
            for m in voice(ch, 55, 70):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.2, 0.08, attack=0.1))
            T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(1.8), 0.4))
            T.add("bass", bar * 4 + 2, bass(hz(ch[0] - 5), T.sec(1.8), 0.3))
            for i, m in enumerate(voice(ch, 67, 84)):
                T.add("box", bar * 4 + 0.5 * i, music_box(hz(m), 0.12))
            T.add("kit", bar * 4 + 1, brush(0.15, 0.15))
            T.add("kit", bar * 4 + 3, brush(0.15, 0.15))
            T.add("kit", bar * 4, kick(0.25))
        for b, m in fanfare:
            T.add("mel", b, vibes(hz(m), 0.35, 1.5))
        for b, m in fanfare:
            T.add("mel", 16 + b, vibes(hz(m - 3 if m == 76 else m), 0.3, 1.5))
        return T.mix({"pad": (1, .4), "bass": (.9, .1), "box": (1, .5), "kit": (.8, .3), "mel": (1, .45)}, target_rms=0.12)
    if name == "depot_dark":
        T = Track(58, 12)
        root, sc = 45, "minor"
        degs = [(0, "add9"), (5, "7"), (3, "add9"), (4, "sus")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        r = np.random.default_rng(91)
        for bar in range(T.bars):
            ch = prog[(bar // 3) % 4]
            if bar % 3 == 0:
                for m in voice(ch, 45, 60):
                    T.add("pad", bar * 4, pad_voice(hz(m), T.sec(12) - 0.5, 0.1, bright=2.4, attack=3.0, release=3.0))
                T.add("drone", bar * 4, pad_voice(hz(ch[0] - 24), T.sec(12) - 0.5, 0.25, bright=3.5, attack=2.0, release=3.0))
            if bar % 2 == 0:
                tones = voice(ch, 69, 84)
                T.add("box", bar * 4 + r.choice([0.5, 1.5, 2.5]), music_box(hz(tones[r.integers(len(tones))]), 0.09, 3.0))
            if bar % 4 == 1:
                T.add("creak", bar * 4 + 2.2, metal([(r.uniform(140, 260), .5, 2.5), (r.uniform(400, 700), .25, 4)], 1.5) * 0.12)
        return T.mix({"pad": (1, .8), "drone": (.9, .3), "box": (1, .9), "creak": (1, .9)}, master_lp=5000, hiss=0.008, target_rms=0.075)
    if name == "school":
        T = Track(84, 16)
        root, sc = 48, "major"   # C major, slightly out of tune: an empty playground
        degs = [(0, "7"), (3, "7"), (5, "7"), (4, "sus")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(1.6), 0.38, 1.1))
            T.add("bass", bar * 4 + 2, bass(hz(ch[0] - 5), T.sec(1.6), 0.28, 1.1))
            arp = voice(ch, 64, 79)
            for i in range(6):
                T.add("box", bar * 4 + i * (2 / 3), music_box(hz(arp[i % len(arp)]) * 1.004, 0.1))
            for m in voice(ch, 52, 64):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.2, 0.05, bright=2.2))
            T.add("kit", bar * 4 + 1, brush(0.1, 0.2))
            T.add("kit", bar * 4 + 3, brush(0.12, 0.2))
        melody(T, lambda f, v, d: music_box(f * 0.998, v, max(d, 1.2)), root, sc, prog, 72, 86, 61, 0.42, 0.22, "mel", 2)
        return T.mix({"bass": (1, .1), "box": (1, .5), "pad": (1, .5), "kit": (.5, .3), "mel": (1, .55)}, target_rms=0.105)
    if name == "clinic":
        T = Track(72, 16)
        root, sc = 53, "major"   # F major, warm and hopeful
        degs = [(0, "9"), (3, "7"), (5, "7"), (4, "sus")]
        prog = [chord_notes(root, sc, d, k, 4) for d, k in degs]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for m in voice(ch, 50, 67):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.2, 0.1, bright=1.9, attack=1.0))
            T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(3.5), 0.35, 1.0))
            for i, b in enumerate([0, 1, 2, 3]):
                T.add("keys", bar * 4 + b + 0.5, pluck(hz(voice(ch, 60, 74)[i % len(voice(ch, 60, 74))]), 0.07, 1.0, 0.9))
            T.add("kit", bar * 4 + 2, brush(0.07, 0.3))
        melody(T, lambda f, v, d: vibes(f, v, max(d, 1.6)), root, sc, prog, 65, 79, 77, 0.35, 0.3, "mel", 2)
        return T.mix({"pad": (1, .55), "bass": (.9, .1), "keys": (1, .4), "kit": (.6, .3), "mel": (1, .55)}, target_rms=0.105)
    if name == "hoa":
        T = Track(108, 16)
        root = 55   # G: lounge-bright maj7s with a sour iv-minor turn
        prog = [[55, 59, 62, 66], [52, 55, 59, 62], [60, 64, 67, 71], [60, 63, 67, 70]]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for b, m in [(0, ch[0] - 12), (1.5, ch[0] - 5), (2, ch[0] - 12), (3.5, ch[0] - 5)]:
                T.add("bass", bar * 4 + b, bass(hz(m), T.sec(0.45), 0.4, 1.3))
            for b in (0.5, 1.5, 2.75, 3.5):
                for m in voice(ch, 55, 70):
                    T.add("keys", bar * 4 + b, pluck(hz(m) * 1.006, 0.06, 0.35, 1.2))
            for b in range(8):
                T.add("kit", bar * 4 + b * 0.5, hat(0.07))
            for b in (0, 1.5, 3):
                T.add("kit", bar * 4 + b, metal([(1700, .4, 60), (3100, .2, 80)], .08))
            T.add("kit", bar * 4, kick(0.2))
            T.add("pad", bar * 4, pad_voice(hz(ch[-1] + 12) * 1.008, T.sec(4) - 0.2, 0.05, bright=1.2))
        melody(T, lambda f, v, d: vibes(f, v, max(d, 0.8)), root, "major", prog, 67, 83, 103, 0.5, 0.3, "mel", 2)
        return T.mix({"bass": (1, .1), "keys": (1, .3), "kit": (.7, .2), "pad": (.8, .5), "mel": (1, .4)}, target_rms=0.11)
    if name == "mall":
        # Muzak gone wrong: Db major smooth-jazz chords, slowed, detuned, echoing
        # down an empty atrium, with the PA chime's shape (5 - 3 - 8) as a hook.
        T = Track(70, 16)
        root = 49
        prog = [[49, 53, 56, 60, 63], [48, 51, 55, 58], [53, 56, 60, 63, 67], [46, 49, 53, 56, 60]]
        bars = [prog[(b // 2) % 4] for b in range(T.bars)]
        for bar in range(T.bars):
            ch = bars[bar]
            if bar % 2 == 0:
                for m in voice(ch, 50, 67):
                    T.add("pad", bar * 4, pad_voice(hz(m) * 0.996, T.sec(8) - 0.3, 0.07, bright=2.2, attack=1.5))
            for b, length, v in [(0, 1.8, 0.15), (2.5, 0.9, 0.1)]:
                for m in voice(ch, 55, 70):
                    T.add("keys", bar * 4 + b, epiano(hz(m), v, T.sec(length), detune=-0.004))
                    T.add("keys", bar * 4 + b + 0.02, epiano(hz(m), v * 0.6, T.sec(length), detune=0.005))
            T.add("bass", bar * 4, bass(hz(ch[0] - 12), T.sec(1.7), 0.42, 1.0))
            T.add("bass", bar * 4 + 2, bass(hz(ch[0] - 5), T.sec(1.4), 0.3, 1.0))
            T.add("kit", bar * 4, kick(0.14))
            T.add("kit", bar * 4 + 2.5, kick(0.08))
            for b in range(8):
                T.add("kit", bar * 4 + b * 0.5, hat(0.05 if b % 2 else 0.035))
            T.add("kit", bar * 4 + 1, brush(0.1, 0.2))
            T.add("kit", bar * 4 + 3, brush(0.12, 0.2))
        for bar in (0, 8):
            for k, m in enumerate((80, 77, 85)):   # the PA chime, far away
                T.add("chime", bar * 4 + k * 0.75, vibes(hz(m) * 0.994, 0.22, 3.0))
        melody(T, lambda f, v, d: vibes(f * 0.993, v, max(d, 1.4)), root, "major", bars, 68, 82, 211, 0.34, 0.24, "mel", 2)
        T.buses["mel"] = echo(T.buses["mel"], T.sec(1.5), 0.42, 5, 2400)
        T.buses["chime"] = echo(T.buses["chime"], T.sec(0.75), 0.5, 6, 2000)
        return T.mix({"pad": (1, .7), "keys": (1, .55), "bass": (.85, .15), "kit": (.55, .3), "mel": (.9, .75), "chime": (.8, .9)},
                     master_lp=4200, wobble=0.0022, hiss=0.01, target_rms=0.105)
    if name == "mall_tunnels":
        # Service tunnels under the flood: low drones, a pump, drips that echo.
        T = Track(54, 12)
        r = np.random.default_rng(307)
        prog = [[38, 45, 52, 53], [34, 41, 50, 53], [31, 38, 46, 50], [33, 40, 45, 52]]
        for bar in range(T.bars):
            ch = prog[(bar // 3) % 4]
            if bar % 3 == 0:
                for m in voice(ch, 41, 57):
                    T.add("pad", bar * 4, pad_voice(hz(m), T.sec(12) - 0.5, 0.09, bright=2.8, attack=3.0, release=3.0))
                T.add("drone", bar * 4, pad_voice(hz(ch[0] - 12), T.sec(12) - 0.5, 0.3, bright=4.0, attack=2.5, release=3.0))
            if bar % 2 == 0:
                T.add("pump", bar * 4 + 0.25, soft_kick(0.7, 300))
                T.add("pump", bar * 4 + 0.85, soft_kick(0.4, 250))
            for _ in range(r.integers(2, 5)):
                T.add("drip", bar * 4 + r.uniform(0, 4), drip(r.uniform(650, 1500), r.uniform(0.08, 0.2)))
            if bar % 4 == 2:
                T.add("creak", bar * 4 + r.uniform(0.5, 3), metal([(r.uniform(90, 160), .5, 2.0), (r.uniform(300, 520), .3, 3.5)], 1.8) * 0.1)
        n = T.n
        L = n / SR
        swell = 0.6 + 0.4 * np.sin(2 * np.pi * round(L / 9) / L * np.arange(n) / SR)
        T.buses["water"] = lowpass(noise(n), 500) * swell * 0.05
        T.buses["drip"] = echo(T.buses["drip"], T.sec(0.75), 0.5, 6, 2500)
        return T.mix({"pad": (1, .8), "drone": (.9, .3), "pump": (.8, .6), "drip": (1, .9), "creak": (1, .9), "water": (1, .5)},
                     master_lp=3600, hiss=0.008, target_rms=0.075)
    if name == "customer_boss":
        # The Valued Customer jingle, in minor, at full tilt.
        T = Track(152, 16)
        root = 48
        prog = [[48, 51, 55], [44, 48, 51], [49, 53, 56], [43, 47, 50, 53]]   # Cm Ab Db G7: phrygian push
        jingle = [(0, 7), (0.5, 12), (1, 15), (1.5, 19), (2.5, 15), (3, 12), (3.5, 13), (4, 12), (6, 7), (6.5, 11)]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for i in range(8):
                m = ch[0] - 12 + (12 if i in (3, 7) else 0)
                T.add("bass", bar * 4 + i * 0.5, bass(hz(m), T.sec(0.4), 0.5, 3.0))
            for b in (0.5, 1.5, 2.5, 3.5):
                for m in voice(ch, 60, 72):
                    T.add("stab", bar * 4 + b, pluck(hz(m), 0.12, 0.25, 2.2))
            for m in voice(ch, 52, 64):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(4) - 0.1, 0.05, bright=1.2, attack=0.1, release=0.3))
            for b in range(4):
                T.add("kit", bar * 4 + b, kick(0.6))
            for i in range(16):
                T.add("kit", bar * 4 + i * 0.25, hat(0.14 if i % 2 else 0.07, open_=(i == 14)))
            T.add("kit", bar * 4 + 1, snare(0.5))
            T.add("kit", bar * 4 + 3, snare(0.55))
            if bar % 4 == 3:
                for k in range(4):
                    T.add("kit", bar * 4 + 2 + k * 0.5, tom(170 - 20 * k, 0.45))
            if bar % 4 == 0:
                T.add("ding", bar * 4, metal([(2217, .6, 4), (3322, .3, 6), (4430, .15, 9)], 1.2))
        for bar in range(0, T.bars, 2):
            second_half = bar >= 8
            for b, d in jingle:
                m = root + 24 + d
                if second_half:
                    T.add("mel", bar * 4 + b, lead(hz(m), T.sec(0.45), 0.3))
                    T.add("mel", bar * 4 + b, lead(hz(m) * 1.008, T.sec(0.45), 0.16))
                else:
                    T.add("box", bar * 4 + b, music_box(hz(m), 0.26, 0.8))
                    T.add("box", bar * 4 + b, pluck(hz(m - 12), 0.12, 0.3, 2.0))
        T.buses["ding"] = echo(T.buses["ding"], T.sec(0.75), 0.4, 3, 4000)
        return T.mix({"bass": (1, .05), "stab": (.8, .25), "pad": (1, .3), "kit": (.9, .1), "mel": (1, .3), "box": (1, .35), "ding": (.5, .5)},
                     master_lp=9000, wobble=0.0004, target_rms=0.155)
    if name == "shop":
        # A bright little counter loop: bossa bass, offbeat keys, the jingle in major.
        T = Track(116, 16)
        root = 53
        prog = [[53, 57, 60, 64], [50, 53, 57, 60], [55, 58, 62, 65], [48, 52, 55, 58]]   # Fmaj7 Dm7 Gm7 C7
        jingle = [(0, 7), (0.5, 12), (1, 16), (1.5, 19), (2.5, 16), (3, 12), (3.5, 14), (4, 12)]
        for bar in range(T.bars):
            ch = prog[bar % 4]
            for b, m in [(0, ch[0] - 12), (1.5, ch[0] - 5), (2, ch[0] - 12), (3.5, ch[0] - 5)]:
                T.add("bass", bar * 4 + b, bass(hz(m), T.sec(0.45), 0.38, 1.1))
            for b in (0.5, 1.5, 2.5, 3.25):
                for m in voice(ch, 57, 72):
                    T.add("keys", bar * 4 + b, epiano(hz(m), 0.07, T.sec(0.3)))
            for i in range(16):
                T.add("kit", bar * 4 + i * 0.25, hat(0.06 if i % 4 == 2 else 0.03))
            T.add("kit", bar * 4, kick(0.2))
            T.add("kit", bar * 4 + 2, kick(0.14))
            for b in (1.5, 3):
                T.add("kit", bar * 4 + b, metal([(1900, .4, 70), (3300, .2, 90)], .06))
            if bar % 8 in (2, 3, 6, 7):
                arp = voice(ch, 72, 86)
                for i in range(4):
                    T.add("box", bar * 4 + i + 0.5, music_box(hz(arp[(i + bar) % len(arp)]), 0.1))
        for bar in (0, 8):
            for b, d in jingle:
                T.add("mel", bar * 4 + b, vibes(hz(root + 12 + d), 0.32, 1.0))
        for bar in (4, 12):
            for b, d in jingle[:6]:
                T.add("mel", bar * 4 + b, vibes(hz(root + 9 + d), 0.28, 1.0))
        return T.mix({"bass": (1, .1), "keys": (1, .3), "kit": (.7, .15), "box": (1, .45), "mel": (1, .4)}, target_rms=0.11)
    raise KeyError(name)


# --- sound effects --------------------------------------------------------------------------

def metal(freqs_amps_decays, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * d) for f, a, d in freqs_amps_decays)


def sweep_tone(f0, f1, dur, shape="sine"):
    n = int(dur * SR)
    f = np.geomspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return sum(np.sin(k * ph) / k for k in (1, 3, 5, 7))
    if shape == "tri":
        return sum(((-1) ** ((k - 1) // 2)) * np.sin(k * ph) / k ** 2 for k in (1, 3, 5, 7))
    return np.sin(ph)


def seq(notes, step, inst):
    parts = []
    total = int((step * len(notes) + 1.5) * SR)
    out = np.zeros(total)
    for i, m in enumerate(notes):
        s = inst(hz(m))
        st = int(i * step * SR)
        out[st:st + len(s)] += s[: total - st]
    return out


def swept_noise(dur, f_lo0, f_hi0, f_lo1, f_hi1, env):
    """Noise through a band that moves; overlap-add of filtered chunks."""
    n = int(dur * SR)
    out = np.zeros(n + 1024)
    src = noise(n + 1024)
    hop = 256
    win = np.hanning(1024)
    for s in range(0, n, hop):
        k = s / max(1, n - 1)
        lo = f_lo0 + (f_lo1 - f_lo0) * k
        hi = f_hi0 + (f_hi1 - f_hi0) * k
        out[s:s + 1024] += bandpass(src[s:s + 1024] * win, lo, hi) * win
    return out[:n] * env(np.arange(n) / SR) / 3


def small_room(x, amount=0.18, sec=0.35):
    y = convolve(pad_zeros(x, 0), reverb_ir(sec, 4000))
    x2 = pad_zeros(x, sec)
    return x2 + amount * y[: len(x2)]


def layer(dur, *parts):
    """Mix (start_seconds, signal) pairs into a buffer dur seconds long."""
    out = np.zeros(int(dur * SR))
    for t0, sig in parts:
        st = int(t0 * SR)
        if st >= len(out):
            continue
        sig = np.asarray(sig)[: len(out) - st]
        out[st:st + len(sig)] += sig
    return out


def noise_burst(dur, lo, hi, decay):
    return bandpass(noise(int(dur * SR)), lo, hi) * np.exp(-t_axis(dur) * decay)


def _victory():
    notes = [72, 72, 72, 76, 79, 84]
    parts = [(i * 0.11, pluck(hz(m), 0.7, 0.9, 1.4)) for i, m in enumerate(notes)]
    parts += [(0.55, pad_voice(hz(m), 0.9, 0.15, attack=0.05, release=1.2)) for m in (60, 64, 67, 72)]
    return small_room(layer(2.7, *parts), 0.3, 0.8)


def _defeat():
    parts = [(0, pad_voice(hz(m), 1.0, 0.2, attack=0.05, release=1.0)) for m in (57, 60, 64)]
    parts.append((0.1, sweep_tone(400, 60, 1.2, "tri") * np.exp(-t_axis(1.2) * 2.5) * 0.5))
    return small_room(layer(2.1, *parts), 0.3, 0.8)


SFX = {
    "confirm": lambda: small_room(seq([84, 91], 0.06, lambda f: music_box(f, 0.8, 0.35))),
    "cancel": lambda: small_room(seq([79, 72], 0.07, lambda f: music_box(f, 0.6, 0.3))),
    "cursor": lambda: music_box(hz(96), 0.4, 0.07),
    "hit": lambda: small_room(layer(0.25, (0, kick(0.7)), (0, 0.6 * noise_burst(.2, 800, 6000, 30)),
                                    (0, 0.4 * metal([(610, 1, 18), (1683, .6, 25), (3290, .4, 35)], .25)))),
    "hit_heavy": lambda: small_room(layer(0.6, (0, 1.2 * kick(1.0)), (0, 0.9 * lowpass(noise(int(.5 * SR)), 3500) * np.exp(-t_axis(.5) * 14)),
                                          (0, 0.5 * metal([(220, 1, 6), (607, .8, 9), (1190, .6, 12), (1967, .4, 16)], .6))), 0.25, 0.5),
    "sync_good": lambda: small_room(metal([(1318, 1, 7), (2637, .3, 12), (3950, .15, 18)], .5)),
    "sync_perfect": lambda: small_room(layer(0.9, (0, seq([88, 92, 95, 100], 0.045, lambda f: music_box(f, 0.7, 0.6))),
                                             (0, metal([(2093, .6, 5), (2637, .4, 6)], .8))), 0.3, 0.6),
    "miss": lambda: swept_noise(0.3, 300, 1200, 1500, 5000, lambda t: np.sin(np.pi * t / 0.3) ** 2),
    "heal": lambda: small_room(seq([67, 71, 74, 79, 83], 0.07, lambda f: vibes(f, 0.6, 0.9)), 0.35, 0.6),
    "overheat": lambda: (0.5 * sweep_tone(300, 1400, 0.8, "tri") * np.linspace(0.3, 1, int(.8 * SR))
                         + 0.4 * highpass(noise(int(.8 * SR)), 3000) * np.linspace(0, 1, int(.8 * SR)) ** 2
                         + 0.35 * (np.sin(2 * np.pi * 7 * t_axis(.8)) > 0) * np.sin(2 * np.pi * 1760 * t_axis(.8))),
    "vent": lambda: swept_noise(0.9, 2500, 9000, 1200, 6000, lambda t: np.clip(t / 0.03, 0, 1) * np.exp(-t * 3.5)),
    "levelup": lambda: small_room(seq([72, 76, 79, 84, 88, 91, 96], 0.075, lambda f: vibes(f, 0.6, 1.2)), 0.35, 0.8),
    "victory": _victory,
    "defeat": _defeat,
    "item": lambda: small_room(layer(0.5, (0, sweep_tone(500, 1400, 0.06) * np.exp(-t_axis(.06) * 20) * 0.6),
                                     (0.06, seq([91, 96], 0.05, lambda f: music_box(f, 0.5, 0.3))))),
    "scrap": lambda: small_room(layer(0.45, *[(d, metal([(f, 1, 25), (f * 2.71, .5, 35)], .2)) for f, d in
                                              [(2400, 0), (3100, .06), (2750, .13), (3600, .2)]])),
    "chip": lambda: small_room(seq([84, 88, 91, 96, 103], 0.035,
                                   lambda f: sweep_tone(f, f, 0.05, "square") * np.exp(-t_axis(.05) * 30) * 0.4)),
    "guard": lambda: small_room(layer(0.5, (0, metal([(330, 1, 8), (902, .7, 11), (1771, .5, 15), (2925, .3, 20)], .5)),
                                      (0, 0.5 * kick(0.5))), 0.25, 0.4),
    "step": lambda: lowpass(noise(int(.09 * SR)), 1200) * np.exp(-t_axis(.09) * 60) * 0.8,
    "door": lambda: small_room(layer(1.0, *[(i * 0.045, 0.8 * noise_burst(.03, 300, 3000, 80)) for i in range(12)],
                                     (0.56, kick(0.8)), (0.56, 0.4 * metal([(180, 1, 9), (497, .5, 12)], .4)))),
    "talk_blip": lambda: (sweep_tone(880, 990, 0.045, "tri") * env_ad(int(.045 * SR), 0.003, 60)) * 0.5,
    "smash": lambda: small_room(layer(1.0, (0, 1.2 * kick(1.0)), (0, 0.9 * lowpass(noise(int(.9 * SR)), 5000) * np.exp(-t_axis(.9) * 6)),
                                      *[(rng.uniform(.05, .6), metal([(rng.uniform(900, 3500), .4, 30)], .15)) for _ in range(9)]), 0.25, 0.5),
    "flatpack": lambda: swept_noise(0.5, 500, 2500, 2000, 7000,
                                    lambda t: (np.sin(np.pi * t / 0.5) ** 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * t))),
    "scan": lambda: small_room(layer(0.8, (0, sweep_tone(600, 2400, 0.55) * env_ad(int(.55 * SR), 0.01, 4) * 0.6),
                                     (0.12, sweep_tone(600, 2400, 0.55) * env_ad(int(.55 * SR), 0.01, 4) * 0.25)), 0.4, 0.6),
    "save": lambda: small_room(layer(1.6, *[(i * 0.04, vibes(hz(m), 0.4, 1.4)) for i, m in enumerate((72, 76, 79, 84))]), 0.35, 0.7),
    "thunder": lambda: small_room(layer(3.0, (0, 0.8 * highpass(noise(int(.25 * SR)), 1500) * np.exp(-t_axis(.25) * 25)),
                                        (0.05, lowpass(noise(int(2.9 * SR)), 180) * np.exp(-t_axis(2.9) * 1.4)
                                         * (1 + 0.6 * np.sin(2 * np.pi * 3.1 * t_axis(2.9))) * 2.5)), 0.4, 1.2),
    "power_on": lambda: small_room(layer(1.4, (0, 0.6 * kick(0.6)),
                                         (0.05, (sweep_tone(50, 220, 1.2) + 0.4 * sweep_tone(100, 440, 1.2) + 0.2 * sweep_tone(150, 660, 1.2))
                                          * np.clip(t_axis(1.2) / 0.3, 0, 1) * np.exp(-np.clip(t_axis(1.2) - 0.8, 0, None) * 6) * 0.5),
                                         (0.9, music_box(hz(91), 0.5, 0.5))), 0.25, 0.5),
    "pickup": lambda: small_room(layer(0.7, (0, swept_noise(0.15, 1500, 5000, 2500, 8000, lambda t: np.sin(np.pi * t / 0.15)) * 0.6),
                                       (0.08, seq([84, 88, 96], 0.05, lambda f: music_box(f, 0.6, 0.4))))),
    "beep": lambda: sweep_tone(1200, 1200, 0.12, "square") * env_adsr(int(.12 * SR), 0.003, 0.02, 0.8, 0.02, 0.1) * 0.4,
    "clank": lambda: small_room(layer(0.6, (0, metal([(412, 1, 9), (1093, .7, 13), (2290, .4, 20), (3610, .2, 30)], .6)),
                                      (0, 0.4 * noise_burst(.05, 1000, 6000, 80))), 0.2, 0.4),
    "skitter": lambda: layer(0.7, *[(i * 0.045 + rng.uniform(0, .015), metal([(rng.uniform(2500, 4500), .5, 120)], .02)
                                     + 0.3 * noise_burst(.02, 3000, 9000, 200)) for i in range(14)]),
    "engine": lambda: (lambda t: (sum(np.sin(2 * np.pi * 42 * k * t) / k for k in range(1, 9))
                                  * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t) ** 2) * np.clip(t / 0.3, 0, 1) * np.clip((1.6 - t) / 0.3, 0, 1)
                                  + 0.15 * lowpass(noise(len(t)), 800)))(t_axis(1.6)),
    "engine_far": lambda: small_room(lowpass((lambda t: sum(np.sin(2 * np.pi * 38 * k * t) / k for k in range(1, 6))
                                             * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t) ** 2) * np.sin(np.pi * t / 2.0))(t_axis(2.0)), 500) * 0.5, 0.6, 1.0),
    "static": lambda: (bandpass(noise(int(1.2 * SR)), 900, 4500) * 0.5 * (0.7 + 0.3 * np.sin(2 * np.pi * 13 * t_axis(1.2)))
                       + layer(1.2, *[(rng.uniform(0, 1.15), noise_burst(.01, 2000, 9000, 400) * 2) for _ in range(25)]))
                      * np.clip(t_axis(1.2) / 0.05, 0, 1) * np.clip((1.2 - t_axis(1.2)) / 0.1, 0, 1),
    "alarm": lambda: small_room(np.concatenate([sweep_tone(f, f, 0.36, "tri") * env_adsr(int(.36 * SR), .01, .05, .9, .03, .33)
                                                for f in (880, 660, 880, 660)]) * 0.6, 0.3, 0.5),
    "crash": lambda: small_room(layer(2.0, (0, 1.3 * kick(1.0)), (0, lowpass(noise(int(1.8 * SR)), 6000) * np.exp(-t_axis(1.8) * 3.5)),
                                      *[(rng.uniform(.03, 1.2), metal([(rng.uniform(600, 4000), .5, 25), (rng.uniform(300, 900), .3, 15)], .25))
                                        for _ in range(16)], (0.3, 0.6 * kick(0.7))), 0.3, 0.7),
}


# Chapter 3 (the Drowned Mall). Generated after everything above, so adding
# them left every earlier sound bit-for-bit the same.
def _pa_static():
    """A mall PA keying up: mic thump, mains hum, crackle, through a phone-band speaker."""
    dur = 1.0
    t = t_axis(dur)
    n = len(t)
    hum = sum(np.sin(2 * np.pi * 120 * k * t) / k for k in range(1, 7))
    hiss = noise(n) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 7 * t)))
    crackle = layer(dur, *[(rng.uniform(0, dur - .02), noise_burst(.012, 500, 4000, 300) * 2.5) for _ in range(20)])
    thump = layer(dur, (0, soft_kick(0.9, 300)))
    x = bandpass(0.55 * hiss + 0.35 * hum + crackle + 0.8 * thump, 300, 3400)
    return x * np.clip(t / 0.01, 0, 1) * np.clip((dur - t) / 0.12, 0, 1)


SFX_CH3 = {
    "chime": lambda: small_room(layer(2.6, *[(k * 0.36, vibes(hz(m), 0.6, 1.8) + 0.25 * metal([(hz(m) * 2.76, .5, 6)], 1.8))
                                             for k, m in enumerate((84, 81, 89))]), 0.55, 1.4),
    "splash": lambda: small_room(layer(1.0, (0, 1.0 * noise_burst(.7, 250, 5000, 7) * np.clip(t_axis(.7) / 0.008, 0, 1)),
                                       (0, 0.5 * soft_kick(0.6, 400)),
                                       *[(rng.uniform(.08, .55), drip(rng.uniform(500, 1400), rng.uniform(.2, .45))) for _ in range(9)]), 0.2, 0.4),
    "wade": lambda: layer(0.7, (0, swept_noise(0.55, 150, 900, 300, 1800, lambda t: np.sin(np.pi * t / 0.55) ** 2) * 1.4),
                          *[(rng.uniform(.15, .5), drip(rng.uniform(350, 800), rng.uniform(.1, .25))) for _ in range(4)]),
    "dig": lambda: small_room(layer(1.0, *[(d + rng.uniform(0, .02), lowpass(noise_burst(.12, 200, 4000, 30), 2500)
                                            + 0.4 * layer(.12, *[(rng.uniform(0, .08), noise_burst(.006, 1500, 7000, 600)) for _ in range(6)]))
                                           for d in (0, .26, .5)],
                                        (0.72, 0.9 * soft_kick(0.7, 600)), (0.74, 0.5 * noise_burst(.2, 150, 1500, 20))), 0.15, 0.3),
    "register": lambda: small_room(layer(1.3, *[(i * 0.045, 0.5 * noise_burst(.03, 1500, 6000, 150) + 0.3 * metal([(rng.uniform(1800, 2600), .4, 90)], .03))
                                                for i in range(3)],
                                         (0.16, metal([(2093, 1, 3.5), (4186, .35, 6), (6280, .15, 10)], 1.1)),
                                         (0.30, 0.6 * swept_noise(0.25, 800, 3000, 300, 1500, lambda t: np.clip(t / 0.02, 0, 1) * np.exp(-t * 6))),
                                         (0.52, 0.8 * kick(0.6)), (0.52, 0.4 * metal([(260, 1, 14), (710, .5, 20)], .3)),
                                         *[(0.56 + rng.uniform(0, .25), metal([(rng.uniform(3000, 5200), .3, 60)], .06)) for _ in range(7)]), 0.25, 0.5),
    "pa_static": lambda: _pa_static(),
    "coin": lambda: small_room(layer(0.6, (0, metal([(2793, 1, 22), (4434, .6, 30), (6203, .35, 40)], .4)),
                                     (0.11, 0.45 * metal([(2793, 1, 30), (4434, .6, 40)], .25)),
                                     (0.17, 0.2 * metal([(2793, 1, 40)], .15))), 0.2, 0.3),
}


# --- Chapter 4 (No-Man's Orchard) ----------------------------------------------------------------
# Generated after everything above, so every earlier sound stays bit-for-bit the same.

def harmonica(f, dur, vel=1.0, scoop=True):
    """A free reed: a narrow pulse wave, a breathy edge, a scoop up into the note,
    a hand tremolo and a vibrato that blooms on long notes."""
    n = int((dur + 0.14) * SR)
    t = np.arange(n) / SR
    bend = 2 ** (-0.35 / 12 * np.exp(-t * 28)) if scoop else 1.0
    vib = 1 + 0.0045 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.3) / 0.4, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(bend * vib) / SR
    y = np.zeros(n)
    for k in range(1, 16):
        if f * k > SR / 2.3:
            break
        y += np.sin(np.pi * k * 0.32) / k * np.sin(k * ph)
    y += 0.05 * bandpass(noise(n), 1200, 4800)
    y = spectral(y, lambda fr: (1 + 1.4 * np.exp(-((fr - 1400) / 700) ** 2)) / (1 + (fr / 3400) ** 4))
    trem = 1 + 0.1 * np.sin(2 * np.pi * 4.6 * t) * np.clip((t - 0.35) / 0.5, 0, 1)
    return vel * 0.45 * y * trem * env_adsr(n, 0.045, 0.2, 0.82, 0.12, dur)


def nylon(f, vel=1.0, dur=2.6, pos=0.17):
    """A fingerpicked nylon string: harmonics shaped by where it's plucked, the
    high ones dying first, a soft nail click, and a wooden body."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, 18):
        fk = f * k * (1 + 0.00012 * k * k)
        if fk > SR / 2.3:
            break
        y += np.sin(np.pi * k * pos) / k ** 1.15 * np.sin(2 * np.pi * fk * t) * np.exp(-t * (1.1 + 0.75 * k ** 1.3))
    y += 0.06 * highpass(noise(n), 2500) * np.exp(-t * 260)
    y = spectral(y, lambda fr: (1 + 0.6 * np.exp(-((fr - 220) / 90) ** 2)) / (1 + (fr / 4200) ** 2))
    return vel * y * np.clip(t / 0.003, 0, 1)


def upright(f, vel=1.0, dur=1.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = sum(np.sin(2 * np.pi * f * k * t) / k ** 1.4 * np.exp(-t * (2.4 + 1.6 * k)) for k in range(1, 7))
    y += 0.25 * lowpass(noise(n), 900) * np.exp(-t * 90)
    return vel * y * np.clip(t / 0.006, 0, 1)


def mandolin(f, beats_len, spb, vel=1.0):
    """Tremolo mandolin: a paired-string pluck repeated in fast strokes."""
    step = spb / 4
    count = max(1, int(round(beats_len / 0.25)))
    out = np.zeros(int((count * step + 0.8) * SR))
    for i in range(count):
        swell = np.sin(np.pi * (i + 0.5) / count) ** 0.6
        s = nylon(f * (1.0015 if i % 2 else 0.9985), vel * (0.75 + 0.25 * (i % 2 == 0)) * swell, 0.7, 0.09)
        st = int(i * step * SR)
        out[st:st + len(s)] += s[: len(out) - st]
    return out


def wind(n, depth=0.5, seconds_per_gust=7.0):
    """Lowpassed noise with whole gust cycles per loop, so it wraps cleanly."""
    L = n / SR
    k = max(1, round(L / seconds_per_gust))
    tt = np.arange(n) / SR
    g = 1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * k / L * tt) * np.sin(2 * np.pi * (k + 1) / L * tt + 1.3))
    return lowpass(noise(n), 700) * g


D_MAJOR = [62, 64, 66, 67, 69, 71, 73]


def third_below(m):
    """The diatonic third under a note of D major (for a second harmonica)."""
    pcs = [p % 12 for p in D_MAJOR]
    i = pcs.index(m % 12)
    below = D_MAJOR[(i - 2) % 7] % 12
    return m - ((m % 12 - below) % 12)


# The orchard tune, 3/4. (bar, beat, midi, beats). A, B, then A again with a
# new last line that leans back into the first bar.
ORCHARD_A = [(0, 0, 78, 2), (0, 2, 76, 1), (1, 0, 74, 2), (1, 2, 71, 1),
             (2, 0, 74, 1.5), (2, 1.5, 76, 0.5), (2, 2, 74, 1), (3, 0, 69, 3),
             (4, 0, 67, 1), (4, 1, 71, 1), (4, 2, 74, 1), (5, 0, 78, 2), (5, 2, 76, 1),
             (6, 0, 76, 2), (6, 2, 74, 1), (7, 0, 73, 3)]
ORCHARD_B = [(0, 0, 81, 2), (0, 2, 78, 1), (1, 0, 73, 2), (1, 2, 69, 1),
             (2, 0, 71, 1), (2, 1, 74, 1), (2, 2, 79, 1), (3, 0, 78, 3),
             (4, 0, 79, 1.5), (4, 1.5, 78, 0.5), (4, 2, 76, 1), (5, 0, 74, 1), (5, 1, 70, 2),
             (6, 0, 78, 2), (6, 2, 76, 1), (7, 0, 73, 1), (7, 1, 76, 1), (7, 2, 79, 1)]
ORCHARD_END = [(6, 0, 74, 1), (6, 1, 71, 1), (6, 2, 67, 1), (7, 0, 69, 2), (7, 2, 76, 1)]
# (bass root, picked tones) per bar
CH_D, CH_BM, CH_G, CH_DA = (38, [57, 62, 66]), (47, [54, 59, 62]), (43, [55, 59, 62]), (45, [57, 62, 66])
CH_EM7, CH_GMAJ7, CH_ASUS, CH_A = (40, [55, 59, 62]), (43, [55, 59, 66]), (45, [57, 62, 64]), (45, [57, 61, 64])
CH_FSM7, CH_DFS, CH_G6, CH_GM, CH_A7 = (42, [57, 61, 64]), (42, [57, 62, 66]), (43, [55, 59, 64]), (43, [55, 58, 62]), (45, [55, 61, 64])
ORCHARD_CHORDS_A = [CH_D, CH_BM, CH_G, CH_DA, CH_EM7, CH_GMAJ7, CH_ASUS, CH_A]
ORCHARD_CHORDS_B = [CH_BM, CH_FSM7, CH_G, CH_DFS, CH_G6, CH_GM, CH_DA, CH_A7]
ORCHARD_CHORDS_END = ORCHARD_CHORDS_A[:6] + [CH_EM7, CH_A7]


def tune(T, bus, notes, bar0, inst, r, swing=0.025):
    for bar, beat, m, length in notes:
        T.add(bus, (bar0 + bar) * 3 + beat + r.uniform(-swing, swing), inst(m, length))


def fingerpick(T, chords, bar0, vel=1.0, bass_vel=0.27):
    """Six quavers a bar: low tone, up, up, top, down, down; the bass on one and a soft fifth on three."""
    for i, (root, tones) in enumerate(chords):
        bar = bar0 + i
        order = [tones[0], tones[1], tones[2], tones[2] + 12 if tones[2] + 12 < 76 else tones[1], tones[2], tones[1]]
        for k, m in enumerate(order):
            T.add("guitar", bar * 3 + k * 0.5, nylon(hz(m), vel * (0.17 if k == 0 else 0.11 + 0.02 * (k == 3))))
        T.add("bass", bar * 3, upright(hz(root), bass_vel, 1.8))
        T.add("bass", bar * 3 + 2, upright(hz(root + 7), bass_vel * 0.45, 1.0))


def build_track_ch4(name):
    if name == "orchard":
        # Late gold light on trees nobody planted in rows: a harmonica over a
        # fingerpicked guitar in D, a waltz that keeps turning to B minor and once
        # to G minor (the war in it), and a second harmonica joining for the return.
        T = Track(76, 24, beats=3)
        r = np.random.default_rng(404)
        fingerpick(T, ORCHARD_CHORDS_A, 0, 0.9)
        fingerpick(T, ORCHARD_CHORDS_B, 8, 1.0)
        fingerpick(T, ORCHARD_CHORDS_END, 16, 1.0)
        harp = lambda m, d: harmonica(hz(m), T.sec(d) * 0.97, 0.3)
        tune(T, "harp", ORCHARD_A, 0, harp, r)
        tune(T, "harp", ORCHARD_B, 8, harp, r)
        tune(T, "harp", ORCHARD_A[:12] + ORCHARD_END, 16, harp, r)
        tune(T, "harp2", [(b, bt, third_below(m), d) for b, bt, m, d in ORCHARD_A[:12] + ORCHARD_END], 16,
             lambda m, d: harmonica(hz(m), T.sec(d) * 0.95, 0.17, scoop=False), r)
        # B: a tremolo mandolin shimmers above, and a low string pad warms the floor.
        for i, (root, tones) in enumerate(ORCHARD_CHORDS_B):
            T.add("mando", (8 + i) * 3, mandolin(hz(tones[-1] + 12), 3, T.spb, 0.08))
        for i, (root, tones) in enumerate(ORCHARD_CHORDS_B + ORCHARD_CHORDS_END):
            for m in tones:
                T.add("pad", (8 + i) * 3, pad_voice(hz(m), T.sec(3) - 0.1, 0.045, bright=2.4, attack=1.0, release=1.4))
        T.buses["air"] = wind(T.n, 0.6) * 0.018
        T.buses["harp"] = echo(T.buses["harp"], T.sec(1.5), 0.22, 3, 2400)
        return T.mix({"guitar": (1, .35), "bass": (.9, .15), "harp": (1, .55), "harp2": (1, .55), "mando": (1, .6),
                      "pad": (1, .6), "air": (1, .2)}, master_lp=6500, wobble=0.0012, target_rms=0.105)
    if name == "ceasefire":
        # The orchard tune once more, warm and unhurried, for the picnic: the
        # mandolin sings the first verse, then both harmonicas, and the minor turn
        # is gone (G major where there was G minor). Brushes keep a soft waltz.
        T = Track(72, 16, beats=3)
        r = np.random.default_rng(405)
        chords_a = ORCHARD_CHORDS_A
        chords_b = ORCHARD_CHORDS_A[:6] + [CH_G, CH_A7]
        fingerpick(T, chords_a, 0, 0.95)
        fingerpick(T, chords_b, 8, 1.0)
        tune(T, "mando", ORCHARD_A, 0, lambda m, d: mandolin(hz(m), d, T.spb, 0.3), r, 0.0)
        last = ORCHARD_A[:12] + [(6, 0, 74, 1), (6, 1, 71, 1), (6, 2, 74, 1), (7, 0, 73, 2), (7, 2, 76, 1)]
        harp = lambda m, d: harmonica(hz(m), T.sec(d) * 0.97, 0.3)
        tune(T, "harp", last, 8, harp, r)
        tune(T, "harp2", [(b, bt, third_below(m), d) for b, bt, m, d in last], 8,
             lambda m, d: harmonica(hz(m), T.sec(d) * 0.95, 0.17, scoop=False), r)
        for i, (root, tones) in enumerate(chords_a + chords_b):
            for m in tones:
                T.add("pad", i * 3, pad_voice(hz(m), T.sec(3) - 0.1, 0.05, bright=2.2, attack=0.8, release=1.2))
            T.add("kit", i * 3 + 1, brush(0.07, 0.22))
            T.add("kit", i * 3 + 2, brush(0.06, 0.22))
            T.add("kit", i * 3, soft_kick(0.25, 400))
        for i, m in enumerate((86, 85, 81, 78)):   # a music-box answer at the very end
            T.add("box", 15 * 3 + i * 0.75, music_box(hz(m), 0.08, 2.0))
        T.buses["air"] = wind(T.n, 0.5) * 0.012
        return T.mix({"guitar": (1, .35), "bass": (.9, .15), "harp": (1, .5), "harp2": (1, .5), "mando": (1, .5),
                      "pad": (1, .6), "kit": (.6, .3), "box": (1, .6), "air": (1, .2)},
                     master_lp=6800, wobble=0.0011, target_rms=0.105)
    if name == "trenches":
        # B minor, the orchard's shadow. A drum far down the line, guns beyond the
        # hill, a cold string pad, and the orchard tune played by someone a long
        # way off, half lost in the wind.
        T = Track(58, 12)
        r = np.random.default_rng(406)
        prog = [(47, [54, 59, 62, 66]), (43, [55, 59, 62, 66]), (40, [55, 59, 62, 67]), (42, [54, 58, 61, 64])]
        for bar in range(T.bars):
            root, tones = prog[(bar // 3) % 4]
            if bar % 3 == 0:
                for m in tones:
                    T.add("pad", bar * 4, pad_voice(hz(m), T.sec(12) - 0.5, 0.08, bright=2.7, attack=2.5, release=2.5))
                T.add("drone", bar * 4, pad_voice(hz(root - 12), T.sec(12) - 0.5, 0.28, bright=3.6, attack=2.0, release=2.5))
            T.add("drum", bar * 4, soft_kick(0.6, 180))
            T.add("drum", bar * 4 + 2, soft_kick(0.4, 160))
            for b, v in [(0, .22), (0.03, .12), (1.5, .08), (1.75, .1), (2, .16), (3, .1), (3.5, .07)]:
                T.add("drum", bar * 4 + b, lowpass(pad_zeros(snare(v), 0.2), 1800))
            if bar % 3 == 1:   # the guns beyond the hill
                at = bar * 4 + r.uniform(0.5, 3.0)
                T.add("guns", at, soft_kick(0.9, 110))
                T.add("guns", at + 0.02, lowpass(noise(int(1.8 * SR)), 160) * np.exp(-t_axis(1.8) * 2.2) * 0.6)
            if bar % 6 == 5:   # tension: a high string on the dominant
                T.add("high", bar * 4, pad_voice(hz(78), T.sec(4), 0.04, bright=1.6, attack=1.5, release=1.5))
        far = lambda m, d: lowpass(harmonica(hz(m), T.sec(d) * 0.95, 0.2), 1800)
        for bar, beat, m, d in ORCHARD_A[:8]:   # 3/4 bars stretched over 4/4: slow and far
            T.add("far", 4 * 4 + (bar * 3 + beat) * 1.0, far(m, d))
        T.buses["far"] = echo(T.buses["far"], T.sec(1.0), 0.4, 5, 1600)
        T.buses["air"] = wind(T.n, 0.7, 9.0) * 0.04
        return T.mix({"pad": (1, .7), "drone": (.9, .3), "drum": (.85, .6), "guns": (1, .7), "high": (1, .8),
                      "far": (.75, .8), "air": (1, .3)}, master_lp=4500, hiss=0.008, target_rms=0.09)
    if name == "fire_control_boss":
        # A parade march played by a machine that has forgotten what for: tuba and
        # snare in C minor, a bugle call that goes flat on itself, relays ticking,
        # plotter chatter, and a stutter where the tape catches.
        T = Track(132, 16)
        r = np.random.default_rng(407)
        prog = [(48, [60, 63, 67]), (48, [60, 63, 67]), (44, [60, 63, 68]), (43, [59, 62, 67]),
                (48, [60, 63, 67]), (48, [60, 63, 67]), (49, [61, 65, 68]), (43, [59, 62, 65])]
        for bar in range(T.bars):
            root, tones = prog[bar % 8]
            T.add("tuba", bar * 4, bass(hz(root - 12), T.sec(0.8), 0.45, 2.2))
            T.add("tuba", bar * 4 + 2, bass(hz(root - 5), T.sec(0.8), 0.36, 2.2))
            for b in (1, 3):
                for m in tones:
                    T.add("brass", bar * 4 + b, lead(hz(m), T.sec(0.35), 0.17))
            T.add("kit", bar * 4, kick(0.6))
            T.add("kit", bar * 4 + 2, kick(0.5))
            for b, v in [(0, .5), (0.75, .2), (1, .35), (1.5, .2), (2, .45), (2.5, .2), (2.75, .2),
                         (3, .35), (3.25, .22), (3.5, .28), (3.75, .3)]:
                T.add("kit", bar * 4 + b, snare(v))
            if bar % 4 == 0:
                T.add("kit", bar * 4, 0.25 * metal([(3150, .5, 4), (4720, .4, 5), (6100, .3, 6), (5230, .3, 5)], 1.5)
                      + 0.3 * highpass(noise(int(1.5 * SR)), 4000) * np.exp(-t_axis(1.5) * 3))   # cymbal
            for i in range(16):
                if r.random() < 0.85:
                    T.add("tick", bar * 4 + i * 0.25, metal([(r.uniform(5000, 6500), .5, 260)], .02) * (1.4 if i % 4 == 0 else 0.8))
            if bar % 2 == 0:
                T.add("tick", bar * 4 + 0.02, metal([(190, .6, 30), (520, .3, 40)], .15))   # a relay clunk
            for i in range(r.integers(2, 5)):
                f = r.choice([880, 1175, 1320, 1760, 2093])
                T.add("chatter", bar * 4 + r.integers(0, 16) * 0.25,
                      sweep_tone(f, f, 0.06, "square") * env_ad(int(.06 * SR), 0.002, 40) * 0.12)
        bugle = [(0, 67, .75), (0.75, 67, .25), (1, 72, 1), (2, 75, .75), (2.75, 72, .25), (3, 79, 1),
                 (4, 80, 1.5), (5.5, 79, .5), (6, 75, 1), (7, 72, 1),
                 (8, 74, .75), (8.75, 75, .25), (9, 74, 1), (10, 71, 1), (11, 67, 1),
                 (12, 72, 2), (14, 67, .5), (14.5, 67, .5), (15, 73, 1)]
        for start in (0, 32):
            for b, m, d in bugle:
                T.add("bugle", start + b, lead(hz(m), T.sec(d) * 0.9, 0.3))
        for start in (16, 48):   # the call again, a quarter-tone flat against a straight copy: wrong
            for b, m, d in bugle:
                T.add("bugle", start + b, lead(hz(m + 12), T.sec(d) * 0.9, 0.2))
                T.add("bugle", start + b, lead(hz(m + 11.5), T.sec(d) * 0.9, 0.14))
        for bus in list(T.buses):   # the tape catches on the last beat of bars 4 and 12
            buf = T.buses[bus]
            for bar in (3, 11):
                s = int(round((bar * 4 + 3) * T.spb * SR))
                g = int(round(T.spb / 4 * SR))
                seg = buf[s:s + g].copy()
                for k in range(4):
                    buf[s + k * g:s + (k + 1) * g] = seg * np.linspace(1, 0.85, g)
        return T.mix({"tuba": (1, .08), "brass": (.9, .25), "kit": (.9, .15), "tick": (.7, .2), "chatter": (1, .3),
                      "bugle": (1, .3)}, master_lp=8500, wobble=0.0005, target_rms=0.155)
    if name == "widow":
        # Something fast, and very quiet about it: a ticking pulse like a clock with
        # eight legs, a low throb, one cold high note for the red eye, and sudden
        # skittering runs.
        T = Track(156, 16)
        r = np.random.default_rng(408)
        roots = [40, 40, 36, 35]
        for bar in range(T.bars):
            root = roots[(bar // 4) % 4]
            for i in range(16):
                accent = 1.0 if i % 4 == 0 else 0.55 if i % 2 == 0 else 0.35
                T.add("tick", bar * 4 + i * 0.25, metal([(4800, .5, 260), (7200, .4, 300), (9400, .2, 380)], .03) * accent * 1.6)
            for b in (0, 0.75, 1.5, 2.5, 3.25):
                T.add("bass", bar * 4 + b, bass(hz(root - 12), T.sec(0.3), 0.38, 3.0))
            T.add("kit", bar * 4, kick(0.6))
            T.add("kit", bar * 4 + 1.5, kick(0.45))
            T.add("kit", bar * 4 + 2.5, kick(0.35))
            T.add("kit", bar * 4 + 3, 0.6 * snare(0.4) + 0.4 * pad_zeros(metal([(1650, .5, 60)], .1), 0.2)[: int(.3 * SR)])
            if bar % 2 == 1:
                for k, m in enumerate((88, 83, 77)):   # a glassy fall with a tritone in it
                    T.add("glass", bar * 4 + 2 + k / 3, pluck(hz(m), 0.12, 0.5, 2.5))
            if bar % 4 == 3:
                for k in range(10):
                    T.add("skitter", bar * 4 + 3 + k * 0.1 + r.uniform(0, .03),
                          metal([(r.uniform(2500, 4500), .5, 120)], .02) + 0.3 * noise_burst(.02, 3000, 9000, 200))
        for bar in (0, 8):
            T.add("eye", bar * 4, pad_voice(hz(83), T.sec(14), 0.09, bright=2.8, attack=0.6, release=1.0))
        for bar in range(0, T.bars, 4):
            root = roots[(bar // 4) % 4]
            for m in (root + 12, root + 13, root + 19):
                T.add("pad", bar * 4, pad_voice(hz(m), T.sec(16) - 0.2, 0.04, bright=1.8, attack=0.3, release=0.6))
        T.buses["glass"] = echo(T.buses["glass"], T.sec(0.75), 0.4, 4, 5000)
        return T.mix({"tick": (1, .15), "bass": (1, .05), "kit": (.9, .12), "glass": (1, .4), "skitter": (.8, .3),
                      "eye": (1, .5), "pad": (1, .4)}, master_lp=9000, wobble=0.0003, target_rms=0.145)
    raise KeyError(name)


def _mine_blast():
    """A crack, a deep thump, a rumble rolling off, and dirt pattering back down."""
    dur = 2.6
    parts = [(0, 1.0 * highpass(noise(int(.06 * SR)), 1200) * np.exp(-t_axis(.06) * 60)),
             (0, 1.5 * kick(1.0)), (0, 1.0 * lowpass(pad_zeros(kick(1.0), 0.3), 160)),
             (0.01, lowpass(noise(int(2.4 * SR)), 1800) * np.exp(-t_axis(2.4) * 3.2) * 1.1),
             (0.03, lowpass(noise(int(2.4 * SR)), 140) * np.exp(-t_axis(2.4) * 1.6) * 2.0)]
    for _ in range(26):   # clods and grit falling back
        at = 0.35 + rng.uniform(0, 1.6) ** 1.3 * 0.9
        parts.append((at, noise_burst(.03, 400, 5000, 120) * rng.uniform(.08, .3) * np.exp(-(at - 0.35) * 0.8)))
    return small_room(layer(dur, *parts), 0.3, 0.9)


def _shell_whistle():
    """An incoming shell: a thin whistle falling in pitch and growing louder (1.5 s)."""
    dur = 1.5
    t = t_axis(dur)
    f = 1900 * (420 / 1900) ** (t / dur) ** 1.4
    ph = 2 * np.pi * np.cumsum(f * (1 + 0.004 * np.sin(2 * np.pi * 9 * t))) / SR
    tone = np.sin(ph) + 0.12 * np.sin(2 * ph)
    air = bandpass(noise(len(t)), 900, 5000) * 0.25
    swell = (0.08 + 0.92 * (t / dur) ** 2.2) * np.clip((dur - t) / 0.04, 0, 1)
    return (tone + air) * swell


def _crow():
    """Two harsh caws and a short one: a nasal buzz that falls, with a rasp in it."""
    parts = []
    for at, length, f0 in [(0, .32, 720), (0.42, .36, 680), (0.9, .22, 760)]:
        t = t_axis(length)
        f = f0 * (1.08 - 0.25 * t / length)
        ph = 2 * np.pi * np.cumsum(f) / SR
        buzz = sum(np.sin(k * ph) / k ** 0.7 for k in range(1, 12) if f0 * k < SR / 2.3)
        rasp = 1 + 0.6 * np.sin(2 * np.pi * 63 * t) * np.sin(2 * np.pi * 41 * t)
        x = spectral(buzz * rasp, lambda fr: np.exp(-((fr - 1500) / 900) ** 2) + 0.5 * np.exp(-((fr - 3100) / 700) ** 2))
        x += 0.15 * bandpass(noise(len(t)), 1500, 4000)
        parts.append((at, x * np.sin(np.pi * np.clip(t / length, 0, 1)) ** 0.6))
    return small_room(layer(1.4, *parts), 0.35, 0.8)


SFX_CH4 = {
    "mine_blast": _mine_blast,
    "shell_whistle": _shell_whistle,
    "apple": lambda: small_room(layer(0.55, (0, 0.9 * noise_burst(.09, 1500, 9000, 35)),
                                      *[(rng.uniform(0, .1), noise_burst(.008, 3000, 10000, 500) * rng.uniform(.6, 1.4)) for _ in range(18)],
                                      (0.005, 0.5 * soft_kick(0.5, 700)),
                                      (0.2, 0.35 * noise_burst(.15, 800, 5000, 25)),
                                      *[(0.2 + rng.uniform(0, .12), noise_burst(.006, 2500, 9000, 600) * rng.uniform(.2, .6)) for _ in range(8)]), 0.12, 0.25),
    "radio": lambda: layer(0.9, (0, metal([(2400, 1, 220), (900, .6, 150)], .03)), (0, 0.5 * noise_burst(.01, 1000, 8000, 400)),
                           (0.02, bandpass(noise(int(.7 * SR)), 600, 3200) * 0.28 * (0.75 + 0.25 * np.sin(2 * np.pi * 11 * t_axis(.7)))
                            * np.clip(t_axis(.7) / 0.01, 0, 1) * np.clip((0.7 - t_axis(.7)) / 0.03, 0, 1)),
                           (0.02, 0.06 * np.sin(2 * np.pi * 1000 * t_axis(.12)) * np.exp(-t_axis(.12) * 20)),
                           (0.74, 0.8 * metal([(2000, 1, 260), (700, .5, 160)], .03)), (0.74, 0.4 * noise_burst(.01, 1000, 8000, 400))),
    "crow": _crow,
    "whistle": lambda: small_room(layer(1.9, *[(at, (np.sin(2 * np.pi * np.cumsum(2900 * (1 + 0.035 * np.sin(2 * np.pi * 34 * t_axis(d)))) / SR)
                                                     + 0.25 * bandpass(noise(int(d * SR)), 2000, 6000))
                                                    * env_adsr(int(d * SR), 0.015, 0.05, 0.85, 0.03, d - 0.04))
                                               for at, d in ((0, 0.22), (0.38, 1.1))]), 0.35, 1.2),
}


# --- output --------------------------------------------------------------------------------------

def write_wav(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def fade_edges(x, ms=4):
    n = int(ms / 1000 * SR)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


QUIET = ("cursor", "talk_blip", "step", "beep", "alarm", "wade", "coin", "whistle")
OLD_MUSIC = ("title", "depot", "road", "tower", "suburb", "battle", "boss", "victory",
             "depot_dark", "school", "clinic", "hoa")
CH3_MUSIC = ("mall", "mall_tunnels", "customer_boss", "shop")
CH4_MUSIC = ("orchard", "trenches", "fire_control_boss", "widow", "ceasefire")


def make_sfx(name, make, manifest, stats):
    x = np.asarray(make(), dtype=np.float64)
    x = highpass(pad_zeros(x, 0.05), 40)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.7               # -3 dBFS peaks
    loud = np.nonzero(np.abs(x) > 0.002)[0]                # trim the silent tail
    x = fade_edges(x[: min(len(x), loud[-1] + int(0.03 * SR))] if len(loud) else x)
    if name in QUIET:
        x *= 0.6
    write_wav(ROOT / "sfx" / f"{name}.wav", x)
    manifest["sfx"][name] = f"res://audio/sfx/{name}.wav"
    stats.append((name, len(x) / SR, np.max(np.abs(x)), np.sqrt(np.mean(x ** 2)), 0.0))


def make_music(name, manifest, stats, build=None):
    x = (build or build_track)(name)
    write_wav(ROOT / "music" / f"{name}.wav", x)
    manifest["music"][name] = f"res://audio/music/{name}.wav"
    seam = abs(x[0] - x[-1]) / (np.mean(np.abs(np.diff(x))) + 1e-9)   # seam jump vs a typical step
    stats.append((name, len(x) / SR, np.max(np.abs(x)), np.sqrt(np.mean(x ** 2)), seam))


def main():
    manifest = {"music": {}, "sfx": {}}
    stats = []
    # Order matters: everything shares one random stream, so new sounds go last.
    for name, make in SFX.items():
        make_sfx(name, make, manifest, stats)
    for name in OLD_MUSIC:
        make_music(name, manifest, stats)
    for name, make in SFX_CH3.items():
        make_sfx(name, make, manifest, stats)
    for name in CH3_MUSIC:
        make_music(name, manifest, stats)
    for name, make in SFX_CH4.items():
        make_sfx(name, make, manifest, stats)
    for name in CH4_MUSIC:
        make_music(name, manifest, stats, build_track_ch4)
    (ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    for s in stats:
        print("%-17s %6.2fs  peak %.2f  rms %.3f  seam %.2f" % s)


if __name__ == "__main__":
    main()
