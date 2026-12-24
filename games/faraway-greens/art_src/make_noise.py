#!/usr/bin/env python3
"""Bakes the one noise map every shader shares: data/noise.bin (gzip, 512 x 512 RGBA8).

Red and green are two cloudy patterns; blue and alpha are the slopes of a finer one, for
bumps and ripples. It tiles without a seam.

    python3 games/faraway-greens/art_src/make_noise.py
"""
import gzip
import os

import numpy as np

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "noise.bin")


def layer(rng, cells):
    grid = rng.random((cells, cells))
    at = np.arange(SIZE) * cells / SIZE
    i = at.astype(int)
    f = at - i
    f = f * f * f * (f * (f * 6 - 15) + 10)
    j = (i + 1) % cells
    fx, fz = f[None, :], f[:, None]
    a, b = grid[np.ix_(i, i)], grid[np.ix_(i, j)]
    c, d = grid[np.ix_(j, i)], grid[np.ix_(j, j)]
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


def cloudy(seed, first, octaves=6, gain=0.55):
    rng = np.random.default_rng(seed)
    total, amp = 0.0, 1.0
    for o in range(octaves):
        total = total + amp * layer(rng, first * 2**o)
        amp *= gain
    total = total - total.min()
    # Even out the spread, so a threshold of 0.6 always means the top 40%.
    order = np.argsort(np.argsort(total.ravel())).reshape(total.shape) / total.size
    return 0.5 * total / total.max() + 0.5 * order


r, g, fine = cloudy(1, 4), cloudy(2, 5), cloudy(3, 8, 6, 0.65)
dx = (np.roll(fine, -1, 1) - np.roll(fine, 1, 1)) * 9
dz = (np.roll(fine, -1, 0) - np.roll(fine, 1, 0)) * 9
img = np.stack([r, g, 0.5 - dx * 0.5, 0.5 - dz * 0.5], axis=-1)
raw = np.round(np.clip(img, 0, 1) * 255).astype(np.uint8).tobytes()
with open(OUT, "wb") as f:
    f.write(gzip.compress(raw, 9, mtime=0))
print(f"noise.bin: {os.path.getsize(OUT) / 1e3:.0f} KB")
