"""What a realistic course looks like, worked out ahead of time so it costs nothing to play:
a mountain range raised and worn down by water, and painted maps of the land. It reads the
course that make_courses.py bakes and never changes it: heights the ball rolls on, lies and
trees it can hit are the same.

  python3 art_src/make_scenery.py <land> [--preview=<folder>]     (a land is a file in data/courses)

  data/courses/<id>.scenery        backdrop heights (10 m), and where its trees stand
  assets/scenery/<id>_far.webp     the backdrop's colour, 2.5 m a pixel
  assets/scenery/<id>_far_lie.webp ...its slope (x, z), hollows, and sun
  assets/scenery/<id>_near.webp    the playing square, half a metre a pixel: lushness, bare
                                   earth, rock, and shade under trees
  assets/scenery/<id>_near_lie.webp  ...its slope with small gullies, hollows, and sun
  assets/scenery/<id>_beds.webp    a canyon's layers of rock, bottom to top (desert only)
"""
import gzip
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

import make_courses as mc
from erode import erode, finer
from make_textures import to_srgb

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data", "courses")
OUT = os.path.join(HERE, "..", "assets", "scenery")
smooth, fbm = mc.smooth, mc.fbm


def grid(half, step):
    a = np.arange(-half, half + 0.01, step, dtype=np.float32)
    return np.meshgrid(a, a)


def blur(a, cells):
    for _ in range(2):
        a = mc.box_blur(a, max(1, int(cells)))
    return a


def normals(h, step):
    gz, gx = np.gradient(h, step)
    n = np.stack([-gx, np.ones_like(h), -gz], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def rim(a):
    a[0] = a[-1] = 0
    a[:, 0] = a[:, -1] = 0
    return a


def lin(*c):
    return np.array(c, np.float32)


def raise_range(course):
    """The backdrop at 5 m: the ground lifts in a ring round the valley while streams cut
    it, first coarsely, then finer and finer."""
    half, seed = mc.FAR_HALF, course.seed
    if hasattr(course.form, "backdrop"):
        return course.form.backdrop(*grid(half, 5))
    if course.theme == "tropic":                           # islands: only rain on them
        X, Z = grid(half, 5)
        away = np.maximum(np.abs(X), np.abs(Z))
        h = finer(course.far.astype(np.float32), 2)
        land = rim(smooth(322, 360, away) * smooth(0.5, 9, h)).astype(np.float32)
        h = h + land * (9 * fbm(X / 60, Z / 60, seed + 2, 5) + 3 * fbm(X / 18, Z / 18, seed + 4, 3))
        cut, area, scree = erode(h, 5, land, 110, 0.05, talus=1.3, wander=0.8, spill=30)
        return cut.astype(np.float32), area, scree
    X, Z = grid(half, 20)
    old = course.far[::2, ::2].astype(np.float32)
    away = np.maximum(np.abs(X), np.abs(Z))
    mask = rim((away > 322).astype(np.float32))
    lift = (smooth(300, 1000, np.hypot(X, Z)) * np.clip(0.75 + 1.1 * fbm(X / 700 + 3, Z / 700, seed - 6, 3), 0.15, 2) + 0.08).astype(np.float32)
    h = np.where(away <= 322, old, 20 + 20 * np.random.default_rng(1).random(X.shape)).astype(np.float32)
    h[0] = h[-1] = 120
    h[:, 0] = h[:, -1] = 120
    h, area, _ = erode(h, 20, mask, 700, 0.03, talus=1.2, lift=lift * 1.5, wander=2.0, spill=10)
    for step, rounds, jostle in ((10, 160, 0.5), (5, 70, 0.25)):
        h, area = finer(h, 2), np.maximum(finer(area, 2), step * step)
        X, Z = grid(half, step)
        mask = rim((np.maximum(np.abs(X), np.abs(Z)) > 322).astype(np.float32))
        h = h + mask * fbm(X / (step * 7), Z / (step * 7), 40 + step, 3) * step * 0.5
        h, area, scree = erode(h, step, mask, rounds, 0.03, talus=1.2, area=area, lift=finer(lift, 20 // step) * 1.5 * (step / 20) ** 0.55, wander=jostle, spill=30)
    # Down to size, and handed over gently to the land the golf is on.
    base = np.median(old[np.maximum(np.abs(grid(half, 20)[0]), np.abs(grid(half, 20)[1])) <= 322])
    h = base + ((h - base) * getattr(course.form, "alpine", {}).get("high", 0.56) if course.theme == "alpine" else canyons(X, Z, h - base, course.seed))
    away = np.maximum(np.abs(X), np.abs(Z))
    w = smooth(324, 540, away)
    h = finer(course.far.astype(np.float32), 2) * (1 - w) + h * w
    return h.astype(np.float32), area * w + 25 * (1 - w), scree


def terrace(h):
    """Canyon country: hard beds stand up as cliffs, soft ones lie back as slopes, and the
    top is flat, because the hardest bed of all is what's left."""
    h = np.where(h > 175, 175 + (h - 175) * 0.12, h)
    k, f = np.floor(h / 58), (h / 58) % 1
    return (k + np.clip(f / 0.6, 0, 1) * 0.3 + smooth(0.6, 0.84, f) * 0.62 + np.clip((f - 0.84) / 0.16, 0, 1) * 0.08) * 58


def canyons(X, Z, h, seed):
    """Mesas from the eroded range: its broad shape sets the plateaus, bays and headlands of
    every size break their edges, and the streams only notch them."""
    broad = 0.62 * blur(h, 16) + 0.26 * blur(h, 4) + 0.12 * h
    return terrace(broad * 0.46 + 20 * fbm(X / 210, Z / 210, seed + 61, 5) + 6 * fbm(X / 34, Z / 34, seed + 62, 3))


BEDS_REPEAT = 96.0      # metres of cliff in the painted beds; land_real.gdshader reads the same


def beds(seed):
    """The colours of a canyon wall from bottom to top: thick and thin beds, 256 to a repeat."""
    rng = np.random.default_rng(seed)
    kinds = np.array([(0.34, 0.1, 0.045), (0.46, 0.17, 0.075), (0.5, 0.235, 0.125), (0.56, 0.36, 0.22), (0.21, 0.065, 0.035), (0.4, 0.13, 0.055)])
    out = []
    while len(out) < 256:
        c = kinds[rng.choice(6, p=(0.24, 0.24, 0.16, 0.1, 0.1, 0.16))] * rng.uniform(0.85, 1.12)
        out += [c * rng.uniform(0.94, 1.05) for _ in range(int(rng.choice((2, 4, 9, 18, 30))))]
    out = np.array(out[:256])
    return (np.roll(out, 1, 0) + 2 * out + np.roll(out, -1, 0)) / 4


def bed_colour(table, y):
    return table[(np.floor(y / BEDS_REPEAT * 256).astype(int)) % 256].astype(np.float32)


def shine(course, h, step, half, reach, blend=None):
    """Hollows and sun, for any grid: the same sums as make_courses.shade."""
    sun = np.array(course.s["sun"], dtype=float)
    sun /= np.linalg.norm(sun)
    hollow = np.zeros(h.shape, np.float32)
    for r in (1, 3, 8, 20):
        hollow += np.clip((blur(h, r) - h) / (r * step * 1.1), -0.25, 1.0).astype(np.float32)
    lit = np.ones(h.shape, np.float32)
    flat = np.hypot(sun[0], sun[2])
    X, Z = grid(half, step)
    dist = stride = step * 1.5
    f = course.scenery
    n = f.shape[0]
    while dist < reach:
        x = np.clip((X + sun[0] / flat * dist + mc.FAR_HALF) / 5, 0, n - 1.001)
        z = np.clip((Z + sun[2] / flat * dist + mc.FAR_HALF) / 5, 0, n - 1.001)
        ix, iz = x.astype(int), z.astype(int)
        fx, fz = x - ix, z - iz
        there = (f[iz, ix] * (1 - fx) + f[iz, ix + 1] * fx) * (1 - fz) + (f[iz + 1, ix] * (1 - fx) + f[iz + 1, ix + 1] * fx) * fz
        if blend is not None:
            px, pz = X + sun[0] / flat * dist, Z + sun[2] / flat * dist
            there = np.where((np.abs(px) < half - 1) & (np.abs(pz) < half - 1), course.height(px, pz), there)
        lit = np.minimum(lit, np.clip(0.5 + (h + 0.2 + dist * sun[1] / flat - there) / (0.05 * dist + 0.3), 0, 1))
        stride *= 1.08
        dist += stride
    return hollow, lit


def paint_far(course, h5, area, scree):
    """The backdrop at 2.5 m a pixel, coloured the way height, slope and water would."""
    h, seed = finer(h5, 2), course.seed
    X, Z = grid(mc.FAR_HALF, 2.5)
    water = np.log(np.maximum(finer(area, 2), 6.0) / 25)
    n0 = normals(h, 2.5)
    steep = 1 - n0[..., 1]
    # Crags: rock splits along beds and cracks, which only shows where it's steep.
    beds = h * 0.16 + 3.2 * fbm(X / 90, Z / 90, seed + 3, 3)
    crag = (np.abs((beds % 1) - 0.5) * 2 - 0.5) * 1.5 + 3.4 * fbm(X / 26, Z / 26, seed + 4, 5) + 1.5 * fbm(X / 8, Z / 8, seed + 6, 3)
    rough = smooth(0.16, 0.36, steep)
    h = h + crag * rough + 0.7 * fbm(X / 14, Z / 14, seed + 7, 4) * (1 - rough)
    n = normals(h, 2.5)
    hollow, lit = shine(course, h, 2.5, mc.FAR_HALF, 1400)
    ways = getattr(course.form, "alpine", {})
    base = ways.get("base", 40.0)
    y = h - base
    slope = np.degrees(np.arccos(np.clip(blur(n[..., 1], 1), 0, 1)))
    v1, v2, v3 = fbm(X / 260, Z / 260, seed + 11, 4), fbm(X / 50, Z / 50, seed + 12, 4), fbm(X / 11, Z / 11, seed + 13, 3)
    lin = lambda *c: np.array(c, np.float32)
    mixin = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
    meadow = mixin(lin(0.085, 0.13, 0.03), lin(0.17, 0.19, 0.06), 0.5 + v2 + 0.5 * v3)
    tundra = mixin(lin(0.15, 0.125, 0.06), lin(0.1, 0.105, 0.05), 0.5 + v2 * 1.4)
    if "meadow" in ways:
        meadow = mixin(ways["meadow"][0], ways["meadow"][1], 0.5 + v2 + 0.5 * v3)
    if hasattr(course.form, "paint"):
        col, grown = course.form.paint(h, n, hollow, lit, slope, X, Z, (v1, v2, v3))
        lie = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, np.clip(1 - hollow * 0.7, 0.3, 1), lit], -1)
        return to_srgb(np.clip(col, 0, 1)), lie, grown, h
    if course.theme == "tropic":
        return paint_island(course, h, water, n, hollow, lit, slope, crag, (v1, v2, v3))
    if course.theme == "desert":
        return paint_canyon(course, h, water, n, hollow, lit, slope, crag, (v1, v2, v3))
    col = mixin(meadow, tundra, smooth(110, 230, y + 50 * v1 + 20 * v2))
    # Woods stop at a ragged line, and avalanche chutes run down through them.
    wood = smooth(-0.12, 0.1, v1 + 0.6 * v2 + 0.25 * v3 + 0.12) * smooth(190, 110, y + 45 * v2 + 25 * v3) * smooth(44, 34, slope) * smooth(5.2, 3.6, water)
    trees = mixin(lin(0.018, 0.032, 0.013), lin(0.035, 0.055, 0.02), 0.5 + 1.6 * v3)
    if "trees" in ways:
        trees = mixin(ways["trees"][0], ways["trees"][1], ways["gold"] + 0.9 * v2 + 1.5 * v3)
    col = mixin(col, trees, wood * 0.93)
    # Stone where nothing holds: pale on the ribs, dark in the cracks, rusty in bands.
    stone = mixin(lin(0.105, 0.1, 0.098), lin(0.27, 0.255, 0.235), 0.45 + 0.9 * v2 + 0.3 * crag / 3)
    stone = mixin(stone, lin(0.22, 0.165, 0.115), smooth(0.15, 0.5, fbm(X / 170, h / 22, seed + 21, 3)) * 0.55)
    stone = stone * (1 - 0.5 * np.clip(hollow * 1.3, 0, 1))[..., None]
    bare = smooth(35, 45, slope + 7 * v3 + 5 * v2 + 0.012 * y)
    # Scree fans out grey below the cliffs.
    fan = blur(np.clip(slope - 38, 0, 12) / 12, 14) * smooth(37, 27, slope) * smooth(60, 160, y)
    col = mixin(col, mixin(lin(0.2, 0.19, 0.175), lin(0.3, 0.285, 0.26), 0.5 + v3), smooth(0.1, 0.4, fan + 0.12 * v3))
    col = mixin(col, stone, bare)
    # Snow lies where it can: high, not too steep, and long after spring in the gullies.
    line = ways.get("snow", 205) + 60 * v1 + 45 * v2 + 15 * v3 - 55 * n[..., 2] * -1 - 16 * np.clip(water - 1.5, 0, 3) * (slope < 48)
    snow = smooth(-12, 26, y - line) * smooth(57, 45, blur(slope, 2) + 5 * v3 - 9 * np.clip(hollow, -0.3, 0.8) - 0.02 * np.clip(y - 260, 0, 300))
    col = mixin(col, lin(0.78, 0.82, 0.88) * (1 + 0.06 * v2[..., None]), snow)
    col = col * (1 - 0.4 * smooth(3.5, 7, water) * (1 - snow) * (1 - wood))[..., None]      # a stream's dark bed
    if hasattr(course.form, "touch"):
        col, gone = course.form.touch(col, h, slope, hollow, X, Z, (v1, v2, v3))
        wood = wood * (1 - gone)
    hollow = np.clip(1 - hollow * 0.7, 0.3, 1)
    lie = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, hollow, lit], -1)
    return to_srgb(np.clip(col, 0, 1)), lie, wood * (1 - snow) * (1 - bare), h


def paint_island(course, h, water, n, hollow, lit, slope, crag, v):
    """Jungle down to the beach, with bare rock only on the headlands."""
    v1, v2, v3 = v
    lin = lambda *c: np.array(c, np.float32)
    mixin = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
    jungle = mixin(lin(0.022, 0.045, 0.014), lin(0.06, 0.095, 0.026), 0.5 + 0.9 * v2 + 0.9 * v3)
    ridge = mixin(lin(0.09, 0.125, 0.035), lin(0.15, 0.16, 0.06), 0.5 + v3)
    open_ = np.clip(smooth(0.1, -0.35, hollow) * 0.7 + smooth(0.12, 0.4, v1 + 0.5 * v2), 0, 1) * smooth(5.5, 3, water)
    col = mixin(jungle, ridge, open_ * 0.8)
    dark, pale = getattr(course.form, "stone", (lin(0.06, 0.05, 0.042), lin(0.21, 0.175, 0.135)))
    stone = mixin(dark, pale, 0.45 + 0.8 * v2 + 0.12 * crag)
    if course.s.get("form") == "karst":                       # rain has streaked it, top to bottom
        X, Z = grid(mc.FAR_HALF, 2.5)
        streak = fbm(X / 7, Z / 7, course.seed + 52, 3)
        stone = mixin(stone, lin(0.075, 0.07, 0.06), smooth(0.05, 0.5, streak + 0.3 * v2) * 0.75)
        stone = mixin(stone, lin(0.42, 0.27, 0.14), smooth(0.2, 0.5, v1 - 0.4 * streak) * 0.45)
    lean = getattr(course.form, "steep", (52, 60))
    bare = smooth(lean[0], lean[1], slope + 6 * v3 + 6 * v2)
    col = mixin(col, stone, bare)
    beach = smooth(3.6, 1.8, h + 1.6 * v2 + 0.5 * v3) * smooth(26, 15, slope)
    col = mixin(col, mixin(*getattr(course.form, "sandy", (lin(0.5, 0.41, 0.27), lin(0.64, 0.55, 0.39))), 0.5 + v2), beach)
    gone = 0.0
    if hasattr(course.form, "touch"):
        X, Z = grid(mc.FAR_HALF, 2.5)
        col, gone = course.form.touch(col, h, slope, hollow, X, Z, v)
    col = col * (0.55 + 0.45 * smooth(-0.3, 0.8, h))[..., None]
    lie = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, np.clip(1 - hollow * 0.7, 0.3, 1), lit], -1)
    return to_srgb(np.clip(col, 0, 1)), lie, (1 - bare) * (1 - beach) * (1 - 0.7 * open_) * (h > 2.5) * (1 - gone), h


def paint_canyon(course, h, water, n, hollow, lit, slope, crag, v):
    v1, v2, v3 = v
    lin = lambda *c: np.array(c, np.float32)
    mixin = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
    wall = bed_colour(course.beds, h + 2.5 * v2 + 0.8 * v3)
    wall = wall * (0.86 + 0.5 * v2 + 0.1 * crag)[..., None]
    streak = smooth(0.1, 0.6, fbm(grid(mc.FAR_HALF, 2.5)[0] / 9, grid(mc.FAR_HALF, 2.5)[1] / 9, course.seed + 51, 3))    # dark varnish
    wall = wall * (1 - 0.35 * streak - 0.4 * np.clip(hollow * 1.2, 0, 1))[..., None]
    sand = mixin(lin(0.36, 0.15, 0.075), lin(0.46, 0.25, 0.14), 0.5 + v2 + 0.4 * v3)
    # Sage and juniper speckle the flats, thickest on the mesa tops and along the washes.
    grown = smooth(24, 12, slope) * np.clip(0.42 + 0.9 * v1 + 0.5 * v2 + 0.1 * (water - 3), 0, 1)
    dots = smooth(0.05, 0.3, v3 + 0.5 * v2 + grown * 0.35 - 0.12)
    floor = mixin(sand, lin(0.13, 0.14, 0.06), grown * 0.4)
    floor = mixin(floor, lin(0.045, 0.06, 0.025), grown * dots * 0.9)
    col = mixin(floor, wall, smooth(24, 33, slope + 5 * v3))
    col = col * (1 - 0.25 * smooth(4, 7, water))[..., None]
    lie = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, np.clip(1 - hollow * 0.7, 0.3, 1), lit], -1)
    return to_srgb(np.clip(col, 0, 1)), lie, grown, h


def paint_near(course):
    """The playing square at half a metre: what grows where, and small gullies to look at."""
    seed = course.seed
    y = finer(course.y.astype(np.float32), 2)
    X, Z = grid(mc.HALF, 0.5)
    golf = finer(np.minimum(np.minimum(course.fair, course.green), course.sand).astype(np.float32), 2)
    wild = smooth(1.5, 14, golf).astype(np.float32)
    worn = y + wild * fbm(X / 7, Z / 7, seed + 31, 4) * 0.55
    n0 = normals(y, 0.5)[..., 1]
    cliff = smooth(0.84, 0.68, blur(n0, 2))
    beds = y * 0.45 + 2.2 * fbm(X / 30, Z / 30, seed + 32, 3)
    worn = worn + wild * cliff * ((np.abs((beds % 1) - 0.5) * 2 - 0.5) * 0.5 + 1.3 * fbm(X / 9, Z / 9, seed + 33, 5))
    cut, area, _ = erode(worn, 0.5, rim(wild.copy()) * 0.9, 70, 0.012, talus=1.6, wander=0.25, spill=35)
    # Rills on the steep ground; meadows only hint at them, or the hills look combed.
    much = 0.12 + 0.5 * smooth(0.93, 0.8, blur(n0, 4))
    worn = worn + (blur(cut, 1) - worn) * much
    n = normals(worn, 0.5)
    hollow, lit = shine(course, worn, 0.5, mc.HALF, 500, blend=True)
    water = np.log(np.maximum(area, 0.25) / 0.25)
    v1, v2, v3 = fbm(X / 70, Z / 70, seed + 41, 4), fbm(X / 17, Z / 17, seed + 42, 4), fbm(X / 4, Z / 4, seed + 43, 3)
    shade = np.zeros(y.shape, np.float32)
    for x, _, z, trunk, crown, top in course.solids:          # what falls from a tree, and its shade
        if crown > 0:
            r = crown * 2.0
            i0, i1 = max(0, int((x - r + mc.HALF) * 2)), int((x + r + mc.HALF) * 2) + 2
            j0, j1 = max(0, int((z - r + mc.HALF) * 2)), int((z + r + mc.HALF) * 2) + 2
            d = np.hypot(X[j0:j1, i0:i1] - x, Z[j0:j1, i0:i1] - z) / r
            shade[j0:j1, i0:i1] = np.maximum(shade[j0:j1, i0:i1], np.clip(1.15 - d, 0, 1))
    shade = shade * wild
    lush = np.clip(0.5 + 0.7 * v1 + 0.55 * v2 + 0.06 * (water - 3) + 0.35 * np.clip(hollow, -0.4, 0.6) - 0.004 * (y - 30), 0, 1)
    if course.theme == "desert":
        # Bare red earth, with grass only by the water and where the course is watered.
        lush = np.clip(smooth(11, 3, y) + 0.75 * smooth(9, 1, golf) + 0.3 * v2, 0, 1)
    rock = smooth(0.80, 0.70, blur(n0, 1) + 0.13 * v2 + 0.09 * v3)
    earth = smooth(0.42, 0.75, 0.75 * shade + 0.35 * v3 + 0.25 * v2) + smooth(5.5, 7.5, water + v3) * 0.7 + smooth(0.86, 0.78, blur(n0, 2) + 0.12 * v2) * 0.7
    if course.theme == "desert":
        green = smooth(9, 3, y) + smooth(11, 2, golf + 5 * v2) + 0.8 * smooth(0.2, 0.5, v1 + 0.4 * v2)
        earth = np.clip(1.05 - green + 0.3 * v3, 0, 1)
    if course.theme == "tropic":
        lush = np.clip(lush * 0.7 + 0.3 * smooth(2, 9, y), 0, 1)
        beach = smooth(3.1, 1.7, y + 1.1 * v2 + 0.4 * v3)
        earth = np.maximum(beach, 0.5 * earth * smooth(30, 4, y))
    if course.form:
        lush, earth, rock = near_ground(course, X, Z, y, golf, water, hollow, (v1, v2, v3), lush, earth, rock, blur(n0, 2), shade)
    earth = np.clip(earth, 0, 1) * (wild if course.theme == "alpine" and not course.form else smooth(0.4, 5, golf))  * (1 - rock)
    tone = np.stack([lush, earth, rock * np.clip(wild + 0.2, 0, 1), 1 - 0.5 * shade], -1)
    lie = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, np.clip(1 - hollow * 0.45, 0.4, 1), lit], -1)
    return tone, lie


def near_ground(course, X, Z, y, golf, water, hollow, v, lush, earth, rock, up, shade):
    """What the later places have underfoot. earth is snow by the lake and on the crags, black
    sand and clinker on the volcano, and dune in the desert."""
    v1, v2, v3 = v
    form = course.s["form"]
    flow = finer(course.from_flow, 2)
    if form == "lake":
        cold = smooth(26, 95, y + 26 * v1 + 16 * v2)
        earth = smooth(0.52, 0.72, 0.36 * cold + 0.45 * np.clip(hollow, -0.2, 0.7) + 0.55 * v2 + 0.35 * v3 + 0.28 * smooth(0.78, 0.95, up)) * smooth(2, 9, golf)
        lush = np.clip(0.42 + 0.6 * v1 + 0.5 * v2, 0, 1)
        ice = smooth(8, -6, mc.path_field(X[::4, ::4], Z[::4, ::4], mc.curve(course.s["glacier"], 12.0))[0] + 10 * v2[::4, ::4])
        earth = np.maximum(earth, finer(ice.astype(np.float32), 4)[:y.shape[0], :y.shape[1]] * smooth(21, 24, y))
    elif form == "sky":
        earth = smooth(0.5, 0.75, 0.3 + 0.35 * smooth(20, 70, y) + 0.6 * np.clip(hollow, -0.2, 0.7) + 0.6 * v2 + 0.35 * v3) * smooth(3, 10, golf) * smooth(0.6, 0.8, up)
        rock = np.maximum(rock, smooth(0.86, 0.76, up + 0.1 * v2) * smooth(1, 4, golf))
        lush = np.clip(0.35 + 0.6 * v1 + 0.5 * v2, 0, 1)
    elif form == "karst":
        rock = smooth(0.62, 0.42, up + 0.16 * v2 + 0.1 * v3)
        lush = np.clip(0.75 + 0.4 * v1 + 0.3 * v2, 0, 1)
    elif form == "fire":
        grown = smooth(0.05, 0.4, v1 + 0.6 * v2 + 0.12) * smooth(14, 40, flow) * smooth(46, 16, y) + 0.8 * smooth(9, 2, golf + 5 * v2)
        earth = np.clip(1.05 - grown + 0.2 * v3, 0, 1)
        rock = smooth(0.84, 0.72, up + 0.13 * v2 + 0.09 * v3) * smooth(0.5, 3, golf)
        lush = np.clip(0.6 + 0.5 * v2, 0, 1)
    elif form == "falls":
        damp = smooth(30, 6, flow + 9 * v2)
        lush = np.clip(damp + 0.75 * smooth(9, 1, golf) + 0.3 * v2, 0, 1)
        earth = np.clip(1.05 - damp * 1.1 - smooth(11, 2, golf + 5 * v2) - 0.6 * smooth(0.25, 0.5, v1 + 0.4 * v2) + 0.3 * v3, 0, 1)
    elif form == "dunes":
        grown = smooth(9, 1, golf + 4 * v2)
        earth = np.clip(1.02 - grown, 0, 1)
        lush = np.clip(0.35 + 0.4 * v2, 0, 1)
        rock = rock * 0
    return lush, earth, rock


def far_trees(course, wood, h):
    """More trees beyond the square, thick in the woods and thinning out: x, y, z, size."""
    want, low, high = {"alpine": (7000, 0.8, 1.7), "tropic": (7000, 1.0, 1.9), "desert": (6000, 1.2, 2.6)}[course.theme]
    if course.form:
        want, low, high = course.form.far_kinds
    rng = np.random.default_rng(course.seed + 5)
    X, Z = grid(mc.FAR_HALF, 2.5)
    away = np.maximum(np.abs(X), np.abs(Z))
    chance = (np.clip(wood, 0, 1) + 0.03 * (h < 230)) * (away > 322) * smooth(1050 if course.theme != "tropic" or course.s.get("form") == "fire" else 1900, 420, away) * (h > (-99 if course.water is None else course.water) + 2)
    if hasattr(course.form, "treeless"):
        from erode import finer
        chance = chance * (1 - np.clip(finer(course.form.treeless.astype(np.float32), 2), 0, 1))
    pick = rng.choice(chance.size, want, replace=False, p=(chance / chance.sum()).ravel())
    x = X.ravel()[pick] + rng.uniform(-1.2, 1.2, want)
    z = Z.ravel()[pick] + rng.uniform(-1.2, 1.2, want)
    return x, z, rng.uniform(low, high, want)


def save(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".webp"), quality=91, method=5, exact=True)


def main(name, preview):
    with open(os.path.join(DATA, name + ".json"), encoding="utf-8") as f:
        course = mc.Course(json.load(f))
    course.bake()
    course.beds = beds(course.seed)
    h5, area, scree = raise_range(course)
    for c in course.s.get("carve", []):                       # the river leaves through the range
        X, Z = grid(mc.FAR_HALF, 5)
        d, y = mc.path_field(X, Z, mc.curve(c["path"]))
        away = np.maximum(np.abs(X), np.abs(Z))
        wide = c["blend"] + 30 * smooth(320, 420, away)       # the gorge opens out as it goes
        h5 = np.where(away > 320, h5 + (np.minimum(y, h5) - h5) * (1 - smooth(0, 1, d / wide)), h5).astype(np.float32)
    if hasattr(course.form, "reshape"):
        h5 = course.form.reshape(h5, *grid(mc.FAR_HALF, 5))
    middle, reach = h5.shape[0] // 2, mc.HALF // 5
    h5[middle - reach:middle + reach + 1, middle - reach:middle + reach + 1] = course.y[::5, ::5]     # no gap at the seam
    course.scenery = h5
    colour, lie, wood, h = paint_far(course, h5, area, scree)
    tone, near_lie = paint_near(course)
    os.makedirs(OUT, exist_ok=True)
    save(colour, name + "_far")
    if course.theme == "desert":
        save(np.repeat(to_srgb(course.beds)[:, None], 8, 1), name + "_beds")
    save(lie, name + "_far_lie")
    save(tone, name + "_near")
    save(near_lie, name + "_near_lie")
    far = h5[::2, ::2]
    x, z, size = far_trees(course, wood, h)
    y = course_height(far, x, z)
    trees = np.stack([x, y, z, size], -1).astype("<f4")
    order = np.lexsort((np.floor(x / 320), np.floor(z / 320)))
    raw = struct.pack("<II", far.shape[0], len(trees)) + far.astype("<f4").tobytes() + trees[order].tobytes()
    with open(os.path.join(DATA, name + ".scenery"), "wb") as f:
        f.write(gzip.compress(raw, 9, mtime=0))
    print(name, "peaks at %d m;" % h5.max(), len(trees), "far trees")
    if preview:
        sun = np.array(course.s["sun"]) / np.linalg.norm(course.s["sun"])
        for key, c, l in (("far", colour, lie), ("near", tone[..., :3], near_lie)):
            nx, nz = l[..., 0] * 2 - 1, l[..., 1] * 2 - 1
            dot = np.clip(nx * sun[0] + np.sqrt(np.clip(1 - nx * nx - nz * nz, 0, 1)) * sun[1] + nz * sun[2], 0, 1) * l[..., 3]
            Image.fromarray((np.clip(c * (0.35 + 0.9 * dot)[..., None], 0, 1) * 255).astype(np.uint8)).save(os.path.join(preview, f"{name}_{key}.png"))


def course_height(field, x, z):
    """Where the backdrop's own triangles (10 m) put the ground."""
    n = field.shape[0]
    x, z = np.clip((x + mc.FAR_HALF) / 10, 0, n - 1.001), np.clip((z + mc.FAR_HALF) / 10, 0, n - 1.001)
    ix, iz = x.astype(int), z.astype(int)
    fx, fz = x - ix, z - iz
    return (field[iz, ix] * (1 - fx) + field[iz, ix + 1] * fx) * (1 - fz) + (field[iz + 1, ix] * (1 - fx) + field[iz + 1, ix + 1] * fx) * fz


if __name__ == "__main__":
    main(sys.argv[1], next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--preview=")), None))
