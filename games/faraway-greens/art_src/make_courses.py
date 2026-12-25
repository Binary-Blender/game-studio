#!/usr/bin/env python3
"""Bakes each course's land from data/courses/<id>.json into data/courses/<id>.terrain.

    python3 games/faraway-greens/art_src/make_courses.py              # every course
    python3 games/faraway-greens/art_src/make_courses.py coral        # just one
    python3 games/faraway-greens/art_src/make_courses.py --preview=DIR  # + a shaded map

The land is worked out here, once, so the game (and an integrated graphics chip) only
has to draw it: heights, normals, ambient occlusion, sun shadow, the outline of every
kind of turf, the rails, and where each tree, rock and tuft of grass stands. Fixed
seeds: the same course file always bakes the same land.

The .terrain file is gzip over: a uint32 header length, a JSON header, then raw arrays
(the header's "sections" says where each starts). sim/course.gd reads it.
Angles are degrees, measured from +x towards +z (Godot's ground plane).
"""

import gzip
import json
import os
import struct
import sys
import zlib

import numpy as np

PINNED_NUMPY = "2.1.3"   # requirements.txt
if np.__version__ != PINNED_NUMPY:
    sys.exit(f"make_courses.py needs numpy {PINNED_NUMPY} (requirements.txt), not {np.__version__}")

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "courses")
HALF = 320          # the playing square runs from -320 to 320 m, one sample a metre
N = HALF * 2 + 1
FAR_HALF = 1920     # the backdrop, one sample every 10 m, so the square's edge falls on one
FAR_STEP = 10
FAR_N = FAR_HALF * 2 // FAR_STEP + 1
CHUNK = 64          # scatter is grouped in squares this big, so the game can cull it
SDF_RANGE = 12.0    # metres either side of a turf edge that the outline map can hold


# --- noise --------------------------------------------------------------------------------

def _hash(ix, iz, seed):
    with np.errstate(over="ignore"):   # wrapping round is the point
        h = ix * np.uint32(374761393) + iz * np.uint32(668265263) + np.uint32(seed * 2147483647 & 0xFFFFFFFF)
        h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
        return ((h ^ (h >> np.uint32(16))) & np.uint32(0xFFFF)).astype(np.float32) / np.float32(65535)


def vnoise(x, z, seed):
    """Smooth value noise in 0..1 with its two slopes."""
    ix, iz = np.floor(x), np.floor(z)
    fx, fz = x - ix, z - iz
    u, v = fx**3 * (fx * (fx * 6 - 15) + 10), fz**3 * (fz * (fz * 6 - 15) + 10)
    du, dv = 30 * fx**2 * (fx * (fx - 2) + 1), 30 * fz**2 * (fz * (fz - 2) + 1)
    kx, kz = ix.astype(np.int32).view(np.uint32), iz.astype(np.int32).view(np.uint32)
    one = np.uint32(1)
    a, b = _hash(kx, kz, seed), _hash(kx + one, kz, seed)
    c, d = _hash(kx, kz + one, seed), _hash(kx + one, kz + one, seed)
    k = a - b - c + d
    return a + (b - a) * u + (c - a) * v + k * u * v, du * (b - a + k * v), dv * (c - a + k * u)


def fbm(x, z, seed, octaves=5, gain=0.5):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + amp * (vnoise(x, z, seed + o * 17)[0] * 2 - 1)
        norm += amp
        amp *= gain
        x, z = 1.62 * x + 1.18 * z + 5.3, -1.18 * x + 1.62 * z + 9.1
    return total / norm


def mountain(x, z, seed, octaves=9):
    """Eroded-looking ridges: detail dies away where the slope is already steep."""
    total, amp, sx, sz = 0.0, 0.5, 0.0, 0.0
    for o in range(octaves):
        n, dx, dz = vnoise(x, z, seed + o * 31)
        ridge = 1 - np.abs(n * 2 - 1) if o < 3 else n
        sx, sz = sx + dx * amp, sz + dz * amp
        total = total + amp * ridge / (1 + 1.6 * (sx * sx + sz * sz))
        amp *= 0.5
        x, z = 1.6 * x + 1.2 * z, -1.2 * x + 1.6 * z
    return total


def smooth(lo, hi, x):
    s = np.clip((x - lo) / (hi - lo), 0, 1)
    return s * s * (3 - 2 * s)


# --- shapes ---------------------------------------------------------------------------------

def curve(nodes, step=2.0):
    """A smooth line through [x, z, y, width] nodes, a point every couple of metres."""
    pts = np.array(nodes, dtype=float)
    if len(pts) == 1:
        return pts
    ext = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        n = max(2, int(np.hypot(*(p2 - p1)[:2]) / step))
        for s in np.arange(n) / n:
            q = 0.5 * (2 * p1 + (p2 - p0) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s**2 + (3 * p1 - p0 - 3 * p2 + p3) * s**3)
            out.append(q)
    out.append(pts[-1])
    return np.array(out)


def path_field(X, Z, line):
    """For every sample: signed distance to the path's edge, and the path's height there."""
    if len(line) == 1:
        x, z, h, w = line[0]
        return np.hypot(X - x, Z - z) - w / 2, np.full(X.shape, h)
    line = line.astype(np.float32)
    # Far samples only need to know they're far: work out the line's own neighbourhood.
    reach = 70 + line[:, 3].max()
    lo, hi = line[:, :2].min(0) - reach, line[:, :2].max(0) + reach
    cols, rows = np.nonzero((X[0] >= lo[0]) & (X[0] <= hi[0]))[0], np.nonzero((Z[:, 0] >= lo[1]) & (Z[:, 0] <= hi[1]))[0]
    if len(cols) == 0 or len(rows) == 0:
        return np.full(X.shape, 999.0, np.float32), np.zeros(X.shape, np.float32)
    box = np.s_[rows[0]:rows[-1] + 1, cols[0]:cols[-1] + 1]
    full_d, full_y = np.full(X.shape, 999.0, np.float32), np.zeros(X.shape, np.float32)
    X, Z = X[box], Z[box]
    best, y = np.full(X.shape, 999.0, np.float32), np.zeros(X.shape, np.float32)
    for a, b in zip(line[:-1], line[1:]):
        d = b[:2] - a[:2]
        s = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / max(1e-6, d @ d), 0, 1)
        dist = np.hypot(X - a[0] - s * d[0], Z - a[1] - s * d[1]) - (a[3] + (b[3] - a[3]) * s) / 2
        near = dist < best
        best = np.where(near, dist, best)
        y = np.where(near, a[2] + (b[2] - a[2]) * s, y)
    full_d[box], full_y[box] = best, y
    return full_d, full_y


def green_field(X, Z, g, seed):
    """The green: a soft, slightly wobbly disc, tilted, with its mounds."""
    dx, dz = X - g["at"][0], Z - g["at"][1]
    ang = np.arctan2(dz, dx)
    phase = seed * 1.7
    r = g["r"] * (1 + 0.07 * np.sin(2 * ang + phase) + 0.05 * np.sin(3 * ang + phase * 2))
    y = g["at"][2] + np.clip(dx, -g["r"], g["r"]) * g["tilt"][0] + np.clip(dz, -g["r"], g["r"]) * g["tilt"][1]
    for bx, bz, br, bh in g.get("bumps", []):
        q = np.clip(1 - ((dx - bx)**2 + (dz - bz)**2) / br**2, 0, 1)
        y = y + bh * q * q * 0.6
    return np.hypot(dx, dz) - r, y


# --- the bake -------------------------------------------------------------------------------

class Course:
    def __init__(self, spec):
        self.s = spec
        self.seed = spec["seed"]
        self.theme = spec["theme"]
        axis = np.arange(-HALF, HALF + 1, dtype=np.float32)
        self.X, self.Z = np.meshgrid(axis, axis)
        far = np.arange(-FAR_HALF, FAR_HALF + 1, FAR_STEP, dtype=np.float32)
        self.FX, self.FZ = np.meshgrid(far, far)
        self.water = spec.get("water")
        self.rng = np.random.default_rng(self.seed)
        self.rails = []
        self.ribbons = []
        self.flow = None
        self.form = None
        if "form" in spec:              # one of the later places, which has its own ways
            import lands
            self.form = lands.FORMS[spec["form"]](self)

    # The wild land, before any golf: works at any scale, so the backdrop and the
    # playing square agree where they meet.
    def wild(self, X, Z):
        if self.form:
            return self.form.wild(X, Z)
        R = np.hypot(X, Z)
        seed = self.seed
        if self.theme == "alpine":
            y = self.guide(X, Z)
            y = y + 9.0 * fbm(X / 80, Z / 80, seed, 5)
            rise = smooth(215, 850, R)
            peaks = mountain(X / 520 + 3.7, Z / 520 + 1.2, seed + 5)
            y = y + rise * (peaks * 700 - 60) + smooth(230, 420, R) * 24 * fbm(X / 120, Z / 120, seed + 3)
            return y
        if self.theme == "tropic":
            y = np.full(X.shape, -13.0) + 5 * fbm(X / 90, Z / 90, seed, 4)
            for x, z, h, r in self.s["isles"]:
                d = np.hypot(X - x, Z - z) + 13 * fbm(X / 30, Z / 30, seed + 9, 4)
                y = np.maximum(y, self.isle(d - r, h))
            # Far off: a dead volcano and its smaller neighbours, for the horizon.
            for x, z, h, r in [(-1150, -760, 330, 460), (820, -1240, 150, 300), (1420, 300, 190, 330), (-900, 1000, 120, 260), (300, 1500, 170, 340), (-1500, 250, 90, 200)]:
                d = np.hypot(X - x, Z - z) / r + 0.16 * fbm(X / 230, Z / 230, seed + 31, 4)
                gully = 0.35 + 1.3 * mountain(X / 210, Z / 210, seed + 5)
                cone = np.clip(1 - d, 0, 1)**1.6 * h * gully * 1.15
                cone = np.where(cone > h * 0.8, h * 1.6 - cone, cone) + smooth(1.12, 0.9, d) * 16 - 14   # a crater on top
                y = np.maximum(y, np.where(d < 1.12, cone, -99))
            return y
        # desert: a dry valley floor, with flat-topped mesas wherever there's no golf
        y = self.guide(X, Z) + 4.0 * fbm(X / 80, Z / 80, seed, 5)
        golf = np.full(X.shape, 999.0, np.float32)
        for h in self.s["holes"]:
            line = [h["tee"]] + [n[:3] for p in h["pads"] for n in p["path"]] + [h["green"]["at"]]
            golf = np.minimum(golf, path_field(X, Z, np.array([list(n) + [0.0] for n in line]))[0])
        away = smooth(40, 70, golf + 12 * fbm(X / 40, Z / 40, seed + 14, 3))
        f = fbm(X / 170, Z / 170, seed + 12, 5) + 0.05 * fbm(X / 18, Z / 18, seed + 13, 3) + 0.02 + 0.5 * smooth(215, 330, R)
        rise = 12 * smooth(-0.1, 0.14, f) + 30 * smooth(0.14, 0.2, f) + 8 * smooth(0.2, 0.4, f) + 30 * smooth(0.4, 0.45, f)
        return y + away * rise

    def guide(self, X, Z):
        """A gentle surface through every height the course file mentions, so fairways
        lie in the land instead of on top of it."""
        pts = [list(a) for a in self.s["anchors"]]
        for h in self.s["holes"]:
            pts.append(h["tee"])
            pts.append(h["green"]["at"])
            for p in h["pads"]:
                pts += [n[:3] for n in p["path"]]
        pts = np.array(pts, dtype=float)
        total, weight = np.zeros(X.shape), np.zeros(X.shape)
        for x, z, y in pts:
            w = 1 / ((X - x)**2 + (Z - z)**2 + 30.0**2)**1.6
            total += w * y
            weight += w
        return total / weight

    @staticmethod
    def isle(d, h):
        """An island's side: a rise of h, a beach, then down into the lagoon."""
        beach = 1.6 * smooth(20, 5, d) - 0.2
        return beach + (h - 1.4) * smooth(7, -9, d) - np.clip(d - 14, 0, 60) * 0.42

    def bake(self):
        X, Z, s = self.X, self.Z, self.s
        y = self.wild(X, Z)
        far = self.wild(self.FX, self.FZ)
        fair = np.full(X.shape, 99.0)
        green = np.full(X.shape, 99.0)
        sand = np.full(X.shape, 99.0)
        edge = smooth(300, 250, np.maximum(np.abs(X), np.abs(Z)))   # golf shapes fade out by the seam
        for c in s.get("carve", []):
            d, h = path_field(X, Z, curve(c["path"]))
            d = d + s.get("ragged", 1.4 if self.theme == "tropic" else 3.0) * fbm(X / 14, Z / 14, self.seed + 21, 3)
            w = 1 - smooth(0, c["blend"], d)
            y = np.where(d < c["blend"], y + (np.minimum(h, y) - y) * w, y)
            if self.theme != "tropic" and (not self.form or self.form.far_carve):   # the same river in the backdrop, where it leaves the square
                fd, fh = path_field(self.FX, self.FZ, curve(c["path"]))
                fw = 1 - smooth(0, c["blend"] + 8, fd)
                far = far + (np.minimum(fh, far) - far) * fw
        y = self.pour(y)
        roll = fbm(X / 22, Z / 22, self.seed + 40, 3)
        shore = self.form.shore if hasattr(self.form, "shore") else self.isle
        islands = self.theme == "tropic" and s.get("form") != "fire" or s.get("form") == "sky"
        for i, hole in enumerate(s["holes"]):
            g = hole["green"]
            tx, tz, ty = hole["tee"]
            shapes = [(p["path"], p.get("blend", 20), p.get("dish", 0.7)) for p in hole["pads"]]
            gd, gy = green_field(X, Z, g, self.seed + i)
            td = np.maximum(np.abs(X - tx), np.abs(Z - tz)) - 5.0
            if islands:
                # An island is whatever ground the golf needs, plus a wobbly beach.
                wob = 11 * fbm(X / 30, Z / 30, self.seed + 50 + i, 4)
                for bar in hole.get("bars", []):
                    bd, by = path_field(X, Z, curve(bar))
                    y = np.maximum(y, np.where(bd < 30, by + 0.3 * wob * 0.3 - np.clip(bd + wob * 0.5, 0, 60) * 0.16, -99))
                y = np.maximum(y, shore(np.hypot(X - tx, Z - tz) - 11 + wob, ty))
                for p in hole["pads"]:
                    d, h = path_field(X, Z, curve(p["path"]))
                    y = np.maximum(y, self.form.tower(d - 7 + wob * 0.6, h, X, Z, -2.5) if p.get("tower") else shore(d - 5 + wob, h))
                y = np.maximum(y, shore(gd - 6 + wob, g["at"][2]))
            for path, blend, lip in shapes:
                d, h = path_field(X, Z, curve(path))
                dish = lip * smooth(-7, 1, d)   # edges turn up a little: the ball stays in play
                w = (1 - smooth(1.0, blend, d)) * edge
                y = y + (h + dish + 0.28 * roll - y) * w
                fair = np.minimum(fair, d)
            blend = g.get("blend", 15)
            w = 1 - smooth(1.5, blend, gd)
            y = y + (gy + 0.5 * smooth(-1.5, 3.5, gd) - y) * w
            green = np.minimum(green, gd)
            w = 1 - smooth(1.0, 13, td)
            y = y + (ty - y) * w
            fair = np.minimum(fair, td)
            for bx, bz, br in hole["sand"]:
                d = np.hypot((X - bx), (Z - bz) * 1.25) - br * (1 + 0.35 * fbm(X / 9, Z / 9, self.seed + 60, 2))
                sand = np.minimum(sand, d)
                y = y - 1.1 * smooth(0.6, -3.0, d) + 0.35 * np.exp(-((d - 1.2) / 1.0)**2)
        y = self.sink(y)
        sand = np.maximum(sand, -green + 1.0)
        fair = np.maximum(fair, -sand)
        self.y, self.far = y, far
        self.fair, self.green, self.sand = fair, green, sand
        for i, hole in enumerate(s["holes"]):
            self.rails.append(self.make_rails(hole, i))
        self.shade()
        self.scatter()

    def sink(self, y):
        """No beach at the foot of a high tower: a ball that came to rest there could never get
        back up. The shores of the golf that's meant to be low stay as they are."""
        X, Z, s = self.X, self.Z, self.s
        tall = np.full(X.shape, 999.0)
        low = np.full(X.shape, 999.0)
        for hole in s["holes"]:
            for p in hole["pads"]:
                d = path_field(X, Z, curve(p["path"]))[0]
                if p.get("tower"):
                    tall = np.minimum(tall, d)
                else:
                    low = np.minimum(low, d)
            low = np.minimum(low, np.hypot(X - hole["tee"][0], Z - hole["tee"][1]) - 5)
            low = np.minimum(low, np.hypot(X - hole["green"]["at"][0], Z - hole["green"]["at"][1]) - hole["green"]["r"])
        return y - 7 * smooth(8, 4, y) * smooth(62, 42, tall) * smooth(14, 26, low)

    def pour(self, y):
        """Pools, streams and lava at heights of their own: a bed cut for each, banks that hold
        it in, and a map of how high it stands for the ball to ask about."""
        X, Z, s = self.X, self.Z, self.s
        self.from_flow = np.full(X.shape, 999.0, np.float32)
        if not s.get("flows"):
            return y
        level = np.full(X.shape, -999.0)
        for f in s["flows"]:
            line = curve(f["path"])
            d, top = path_field(X, Z, line)
            d = d + f.get("wobble", 1.6) * fbm(X / 11, Z / 11, self.seed + 27, 3)
            deep = f.get("deep", 1.8)
            bank = f.get("bank", 0.5)
            inside = top - 0.25 - deep * smooth(0.5, -5.0, d)
            low = top + bank - np.clip(d - 3, 0, 60) * 0.9
            high = top + bank + np.clip(d - 1, 0, 60) * f.get("rise", 1.3)
            free = self.from_flow > 6                         # a pool never cuts away the river above it
            y = np.where(d < 0, np.minimum(y, inside), np.where((d < 30) & free, np.clip(y, low, high), y))
            if f.get("spill"):                               # no bank across the end: it goes over the edge
                (x0, z0), (x1, z1), half = line[-2][:2], line[-1][:2], line[-1][3] * 0.42
                ux, uz = np.array([x1 - x0, z1 - z0]) / np.hypot(x1 - x0, z1 - z0)
                on, across = (X - x1) * ux + (Z - z1) * uz, np.abs((X - x1) * uz - (Z - z1) * ux)
                y = np.where((on > 0) & (across < half) & (d < 9), np.minimum(y, top - 1.0), y)
            nearer = d < np.minimum(self.from_flow, 3.0)
            level = np.where(nearer, top, level)
            self.from_flow = np.minimum(self.from_flow, d)
            self.ribbons.append([[round(float(v), 2) for v in (x, h, z, w + 7)] for x, z, h, w in line])
        self.flow = np.where(level > -900, np.round(level / 0.02), -32768).astype("<i4")
        return y

    # --- rails: low bumpers round the greens and the narrow bits ---

    def make_rails(self, hole, i):
        out = []
        for p in hole["pads"]:
            for start, end, side in p.get("rails", []):
                line = curve(p["path"], 2.5)
                along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line[:, :2], axis=0).T))])
                along /= along[-1]
                tangent = np.gradient(line[:, :2], axis=0)
                tangent /= np.linalg.norm(tangent, axis=1)[:, None]
                normal = np.stack([-tangent[:, 1], tangent[:, 0]], axis=1)
                keep = (along >= start) & (along <= end)
                for sign in ([1, -1] if side == "both" else [1] if side == "right" else [-1]):
                    pts = line[:, :2] + normal * (sign * (line[:, 3:4] / 2 + 0.4))
                    out.append(self.rail(pts[keep]))
        g = hole["green"]
        if "ring" in g:
            a = np.radians(np.arange(g["ring"][0], g["ring"][1] + 1, 8.0))
            phase = (self.seed + i) * 1.7
            r = g["r"] * (1 + 0.07 * np.sin(2 * a + phase) + 0.05 * np.sin(3 * a + phase * 2)) + 0.5
            out.append(self.rail(np.stack([g["at"][0] + np.cos(a) * r, g["at"][1] + np.sin(a) * r], axis=1)))
        return out

    def rail(self, pts):
        return [[round(float(x), 2), round(float(self.height(x, z)) + 0.45, 2), round(float(z), 2)] for x, z in pts]

    def height(self, x, z, field=None):
        f = self.y if field is None else field
        x, z = np.clip(x + HALF, 0, N - 1.001), np.clip(z + HALF, 0, N - 1.001)
        ix, iz = np.floor(x).astype(int), np.floor(z).astype(int)
        fx, fz = x - ix, z - iz
        return (f[iz, ix] * (1 - fx) + f[iz, ix + 1] * fx) * (1 - fz) + (f[iz + 1, ix] * (1 - fx) + f[iz + 1, ix + 1] * fx) * fz

    # --- light worked out ahead of time ---

    def shade(self):
        self.maps = {}
        sun = np.array(self.s["sun"], dtype=float)
        sun /= np.linalg.norm(sun)
        # The backdrop shades the square too, so march the sun through a joined-up land.
        for key, h, step, half in (("near", self.y, 1.0, HALF), ("far", self.far, float(FAR_STEP), FAR_HALF)):
            gz, gx = np.gradient(h, step)
            n = np.stack([-gx, np.ones_like(h), -gz], axis=-1)
            n /= np.linalg.norm(n, axis=-1, keepdims=True)
            ao = np.zeros(h.shape)
            for radius in (2, 6, 16, 40):
                r = max(1, int(radius / step)) if key == "near" else max(1, radius // 8)
                ao += np.clip((box_blur(h, r) - h) / (radius * (0.5 if key == "near" else 3.0)), -0.2, 1.0)
            ao = np.clip(1 - ao * 0.55, 0.25, 1.0)
            lit = np.ones(h.shape)
            flat = np.hypot(sun[0], sun[2])
            axis = np.arange(h.shape[0]) * step - half
            GX, GZ = np.meshgrid(axis, axis)
            dist, stride = step * 1.5, step * 1.5
            while dist < (520 if key == "near" else 1500):
                px, pz = GX + sun[0] / flat * dist, GZ + sun[2] / flat * dist
                inside = (np.abs(px) < HALF - 1) & (np.abs(pz) < HALF - 1)
                there = self.sample_far(px, pz)
                if key == "near":
                    there = np.where(inside, self.height(px, pz), there)
                ray = h + 0.2 + dist * sun[1] / flat
                lit = np.minimum(lit, np.clip(0.5 + (ray - there) / (0.05 * dist + 0.3), 0, 1))
                stride *= 1.07
                dist += stride
            self.maps[key] = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, ao, lit], axis=-1)
            if key == "near":
                self.normal_y = n[..., 1]

    def sample_far(self, x, z):
        x, z = np.clip((x + FAR_HALF) / FAR_STEP, 0, FAR_N - 1.001), np.clip((z + FAR_HALF) / FAR_STEP, 0, FAR_N - 1.001)
        ix, iz = np.floor(x).astype(int), np.floor(z).astype(int)
        fx, fz = x - ix, z - iz
        f = self.far
        return (f[iz, ix] * (1 - fx) + f[iz, ix + 1] * fx) * (1 - fz) + (f[iz + 1, ix] * (1 - fx) + f[iz + 1, ix + 1] * fx) * fz

    # --- what grows (or lies about) ---

    def scatter(self):
        """Every kind of prop as ready-made MultiMesh buffers, grouped by chunk, and a
        list of the ones a ball can hit."""
        self.kinds = {}
        self.solids = []
        turf = np.minimum(self.fair, self.green)
        near_turf = np.minimum(turf, self.sand)
        above = self.y - (self.water if self.water is not None else -999)
        wood = fbm(self.X / 45, self.Z / 45, self.seed + 90, 3)
        self.near_turf, self.above = near_turf, above
        if self.form:
            dry = self.from_flow > 3.5
            self.form.plants(lambda kind, tries, density, min_up, room, over, scale, **more:
                             self.place(kind, tries, density, min_up, near_turf > room, (above > over) & dry, scale, **more))
        elif self.theme == "alpine":
            line = smooth(120, 80, self.y)
            self.place("pine_a", 1500, (wood * 1.6 + 0.35) * line, 0.74, near_turf > 7, above > 1.2, (0.8, 1.5), solid=(0.45, 1.7, 6.2))
            self.place("pine_b", 900, (wood * 1.6 + 0.3) * line, 0.74, near_turf > 6, above > 1.0, (0.7, 1.3), solid=(0.4, 1.5, 5.0))
            self.place("birch", 260, (0.4 - wood), 0.85, near_turf > 6, above > 1.0, (0.8, 1.2), solid=(0.35, 1.9, 5.6))
            self.place("rock_a", 420, np.full(self.X.shape, 0.6), 0.0, near_turf > 5, above > -1.0, (0.5, 2.2), solid=(1.0, 0, 0), tilt=0.3)
            self.place("flowers", 5200, smooth(26, 2, near_turf) * (0.55 + fbm(self.X / 16, self.Z / 16, self.seed + 8, 2)), 0.86, near_turf > 0.8, above > 0.6, (0.7, 1.3))
            self.place("tuft", 26000, smooth(40, 0, near_turf), 0.8, near_turf > 0.3, above > 0.5, (0.45, 1.0))
        elif self.theme == "tropic":
            self.place("palm_a", 330, np.full(self.X.shape, 0.8), 0.8, near_turf > 5, above > 1.0, (0.8, 1.35), solid=(0.4, 0, 7.5))
            self.place("palm_b", 260, np.full(self.X.shape, 0.8), 0.8, near_turf > 5, above > 1.0, (0.8, 1.25), solid=(0.4, 0, 7.5))
            self.place("bush", 2200, 0.35 + 1.4 * wood + 0.4 * smooth(12, 3, near_turf), 0.72, near_turf > 3, above > 1.7, (0.7, 1.6))
            self.place("rock_b", 260, np.full(self.X.shape, 0.6), 0.0, near_turf > 5, above > -4.0, (0.6, 2.6), solid=(1.0, 0, 0), tilt=0.3)
            self.place("flowers", 2600, smooth(18, 1, near_turf), 0.86, near_turf > 0.8, above > 1.9, (0.8, 1.4))
            self.place("tuft", 17000, smooth(30, 0, near_turf), 0.8, near_turf > 0.3, above > 1.7, (0.45, 1.0))
        else:
            open_ = np.full(self.X.shape, 0.7)
            self.place("quiver_a", 230, 0.5 + wood, 0.82, near_turf > 6, above > 2.0, (0.75, 1.25), solid=(0.5, 1.5, 6.6))
            self.place("quiver_b", 200, 0.5 + wood, 0.8, near_turf > 6, above > 2.0, (0.7, 1.2), solid=(0.35, 1.3, 4.0))
            self.place("cactus", 230, 0.6 - wood, 0.82, near_turf > 5, above > 2.0, (0.7, 1.25), solid=(0.45, 0, 6.0))
            self.place("shrub", 2600, 0.35 + wood + smooth(9, 3, above), 0.74, near_turf > 3, above > 0.8, (0.35, 1.0))
            self.place("rock_a", 900, open_, 0.72, near_turf > 4, above > -1.0, (0.3, 1.7), solid=(1.0, 0, 0), tilt=0.4)
            self.place("rock_b", 300, open_, 0.72, near_turf > 6, above > -1.0, (0.6, 3.0), solid=(1.0, 0, 0), tilt=0.4)
            self.place("flowers", 1500, smooth(14, 1, near_turf), 0.86, near_turf > 0.8, above > 1.0, (0.7, 1.2))

    def place(self, kind, tries, density, min_up, room, dry, scale, solid=None, tilt=0.0):
        rng = np.random.default_rng(self.seed * 1000 + zlib.crc32(kind.encode()) % 1000)
        chance = np.where(room & dry & (self.normal_y > min_up), np.clip(density, 0, 1), 0)
        for hole in self.s["holes"]:   # keep the tee's view, and the toys, clear
            chance = chance * self.clear(hole, 12.0 if solid else 3.0)
        for p in self.s.get("props", []):
            chance = chance * (np.hypot(self.X - p["at"][0], self.Z - p["at"][1]) > 9)
        flat = chance.ravel()
        total = flat.sum()
        want = min(tries, int(total * 0.6))
        if want <= 0:
            return
        cells = rng.choice(flat.size, size=want, replace=False, p=flat / total)
        x = self.X.ravel()[cells] + rng.uniform(-0.5, 0.5, want)
        z = self.Z.ravel()[cells] + rng.uniform(-0.5, 0.5, want)
        if solid:   # don't grow two trees out of one hole
            order, taken = [], {}
            gap = 2.6
            for i in range(want):
                key = (int(x[i] // gap), int(z[i] // gap))
                if all((key[0] + a, key[1] + b) not in taken for a in (-1, 0, 1) for b in (-1, 0, 1)):
                    taken[key] = True
                    order.append(i)
            x, z = x[order], z[order]
        n = len(x)
        y = self.height(x, z)
        size = rng.uniform(scale[0], scale[1], n)
        yaw = rng.uniform(0, 2 * np.pi, n)
        lean = rng.uniform(-tilt, tilt, n)
        cell = (np.floor((z + HALF) / CHUNK) * 10 + np.floor((x + HALF) / CHUNK)).astype(int)
        order = np.argsort(cell, kind="stable")
        x, y, z, size, yaw, lean, cell = (a[order] for a in (x, y, z, size, yaw, lean, cell))
        c, s_, cl, sl = np.cos(yaw), np.sin(yaw), np.cos(lean), np.sin(lean)
        stretch = size * rng.uniform(0.9, 1.15, n)
        zero = np.zeros(n)
        # Rows of a 3 x 4 transform: yaw, then a lean about x (Godot's MultiMesh layout).
        buf = np.stack([c * size, s_ * sl * stretch, s_ * cl * size, x,
                        zero, cl * stretch, -sl * size, y - (0.15 * size if solid else 0.03),
                        -s_ * size, c * sl * stretch, c * cl * size, z], axis=1).astype("<f4")
        groups = []
        for g in np.unique(cell):
            idx = np.nonzero(cell == g)[0]
            groups.append([int(g), int(idx[0]), int(len(idx))])
        self.kinds[kind] = {"groups": groups, "data": buf}
        if solid:
            trunk, crown, top = solid   # no height: a rock; no crown: a bare post
            for i in range(n):
                self.solids.append((x[i], y[i], z[i], trunk * size[i], crown * size[i], top * size[i]))

    def clear(self, hole, room):
        """1 where things may grow; 0 round the tee, along the first shot, and by the toys."""
        X, Z = self.X, self.Z
        a = np.array(hole["tee"][:2], dtype=float)
        first = hole["pads"][0]["path"][0] if hole["pads"] else hole["green"]["at"]
        b = np.array(first[:2], dtype=float)
        d = b - a
        s = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / (d @ d), -0.12, 1)
        ok = np.hypot(X - a[0] - s * d[0], Z - a[1] - s * d[1]) > room
        for f in hole["features"]:
            reach = {"bridge": f.get("length", 0) / 2 + 6, "devil": 0, "ribs": 24, "wreck": 34, "gondola": f.get("span", 0) + 12}.get(f["kind"], 13)
            if f["kind"] in ("ribs", "wreck", "gondola"):
                ok &= np.hypot(X - f["at"][0], Z - f["at"][1]) > reach
                continue
            ok &= np.hypot(X - f["at"][0], Z - f["at"][1]) > min(room + 4, reach) if f["kind"] != "bridge" else (np.abs(Z - f["at"][1]) > 9) | (np.abs(X - f["at"][0]) > reach)
        return ok

    # --- writing it down ---

    def write(self, path):
        turf = lambda d: np.clip(127.5 - d / SDF_RANGE * 127.5, 0, 255)
        wear = fbm(self.X / 34, self.Z / 34, self.seed + 70, 5) * 127 + 128
        edges = np.stack([turf(self.fair), turf(self.green), turf(self.sand), np.clip(wear, 0, 255)], axis=-1)
        arrays = {
            "height": self.y.astype("<f4"),
            "edges": np.round(edges).astype(np.uint8),
            "light": np.round(self.maps["near"] * 255).astype(np.uint8),
            "far_height": self.far.astype("<f4"),
            "far_light": np.round(self.maps["far"] * 255).astype(np.uint8),
            "solids": np.array(self.solids, dtype="<f4").reshape(-1, 6),
        }
        if self.flow is not None:
            arrays["flow"] = self.flow
        header = {"half": HALF, "far_half": FAR_HALF, "far_step": FAR_STEP, "sdf_range": SDF_RANGE, "chunk": CHUNK,
                  "rails": self.rails, "scatter": {}, "sections": {}}
        if self.ribbons:
            header["ribbons"] = self.ribbons
        for kind, k in self.kinds.items():
            arrays["scatter_" + kind] = k["data"]
            header["scatter"][kind] = k["groups"]
        blob, at = [], 0
        for name, a in arrays.items():
            raw = a.tobytes()
            header["sections"][name] = [at, len(raw)]
            blob.append(raw)
            at += len(raw)
        head = json.dumps(header, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        raw = struct.pack("<I", len(head)) + head + b"".join(blob)
        with open(path, "wb") as f:
            f.write(gzip.compress(raw, 9, mtime=0))
        kinds = ", ".join(f"{k} {len(v['data'])}" for k, v in self.kinds.items())
        print(f"  {os.path.basename(path)}: {os.path.getsize(path) / 1e6:.1f} MB; {kinds}; {len(self.solids)} solid")

    def preview(self, path):
        lit = self.maps["near"]
        sun = np.array(self.s["sun"]) / np.linalg.norm(self.s["sun"])
        nx, nz = lit[..., 0] * 2 - 1, lit[..., 1] * 2 - 1
        dot = np.clip(nx * sun[0] + self.normal_y * sun[1] + nz * sun[2], 0, 1) * lit[..., 3]
        base = {"alpine": (0.30, 0.42, 0.18), "tropic": (0.35, 0.5, 0.2), "desert": (0.62, 0.36, 0.22)}[self.theme]
        base = {"fire": (0.25, 0.23, 0.24), "dunes": (0.8, 0.6, 0.4)}.get(self.s.get("form"), base)
        rgb = np.ones(self.y.shape + (3,)) * base
        if self.flow is not None:
            rgb = np.where((self.y < self.flow * 0.02)[..., None], (0.95, 0.35, 0.1) if self.s.get("flow_kind") == "lava" else (0.2, 0.75, 0.8), rgb)
        if self.water is not None:
            depth = np.clip((self.water - self.y) / 10, 0, 1)[..., None]
            rgb = np.where(self.y[..., None] < self.water, (0.2, 0.75, 0.75) * (1 - depth) + np.array((0.02, 0.2, 0.4)) * depth, rgb)
        for d, col in ((self.fair, (0.45, 0.7, 0.25)), (self.sand, (0.9, 0.8, 0.55)), (self.green, (0.6, 0.95, 0.4))):
            rgb = np.where(d[..., None] < 0, col, rgb)
        rgb = rgb * (0.35 * lit[..., 2] + 0.95 * dot)[..., None]
        contour = (np.floor(self.y / 5) != np.floor(np.roll(self.y, 1, 0) / 5)) | (np.floor(self.y / 5) != np.floor(np.roll(self.y, 1, 1) / 5))
        rgb = np.where(contour[..., None], rgb * 0.82, rgb)
        for x, _, z, _, _, _ in self.solids:
            rgb[int(z + HALF), int(x + HALF)] = (0.05, 0.12, 0.05)
        for hole_rails in self.rails:
            for r in hole_rails:
                for x, _, z in r:
                    rgb[int(z + HALF), int(x + HALF)] = (1, 0.2, 0.1)
        for h in self.s["holes"]:
            for (x, z), col in ((h["tee"][:2], (1, 1, 1)), (h["cup"], (1, 0, 0)), (h["ring"][::2], (1, 0.9, 0))):
                rgb[int(z) + HALF - 2:int(z) + HALF + 3, int(x) + HALF - 2:int(x) + HALF + 3] = col
        img = (np.clip(rgb, 0, 1)**0.8 * 255).astype(np.uint8)
        rows = b"".join(b"\0" + r.tobytes() for r in img)
        chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))


def box_blur(h, r):
    p = np.pad(h, r + 1, mode="edge")
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    return ((c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / k**2)[:h.shape[0], :h.shape[1]]


if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--preview=")), None)
    for name in sorted(f[:-5] for f in os.listdir(DATA) if f.endswith(".json")):
        if only and name not in only:
            continue
        with open(os.path.join(DATA, name + ".json"), encoding="utf-8") as f:
            course = Course(json.load(f))
        course.bake()
        course.write(os.path.join(DATA, name + ".terrain"))
        if out:
            course.preview(os.path.join(out, name + ".png"))
