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


def main():
    manifest = {"music": {}, "sfx": {}}
    stats = []
    for name, make in SFX.items():
        x = np.asarray(make(), dtype=np.float64)
        x = highpass(pad_zeros(x, 0.05), 40)
        x = x / (np.max(np.abs(x)) + 1e-9) * 0.7               # -3 dBFS peaks
        loud = np.nonzero(np.abs(x) > 0.002)[0]                # trim the silent tail
        x = fade_edges(x[: min(len(x), loud[-1] + int(0.03 * SR))] if len(loud) else x)
        if name in ("cursor", "talk_blip", "step", "beep", "alarm"):
            x *= 0.6
        write_wav(ROOT / "sfx" / f"{name}.wav", x)
        manifest["sfx"][name] = f"res://audio/sfx/{name}.wav"
        stats.append((name, len(x) / SR, np.max(np.abs(x)), np.sqrt(np.mean(x ** 2)), 0.0))
    for name in ("title", "depot", "road", "tower", "suburb", "battle", "boss", "victory",
                 "depot_dark", "school", "clinic", "hoa"):
        x = build_track(name)
        write_wav(ROOT / "music" / f"{name}.wav", x)
        manifest["music"][name] = f"res://audio/music/{name}.wav"
        seam = abs(x[0] - x[-1]) / (np.mean(np.abs(np.diff(x))) + 1e-9)   # seam jump vs a typical step
        stats.append((name, len(x) / SR, np.max(np.abs(x)), np.sqrt(np.mean(x ** 2)), seam))
    (ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    for s in stats:
        print("%-13s %6.2fs  peak %.2f  rms %.3f  seam %.2f" % s)


if __name__ == "__main__":
    main()
