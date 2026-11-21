"""Shared bits for the Drowned Mall families: palette, the tide line every piece
wears at the flood's high-water mark, bent tubes (neon, rails, wire), dead neon,
roller shutters, scalloped awnings, dark shop interiors and shop windows."""
import math
import random

from envkit import *  # noqa: F401,F403

TILE = 8.0          # mall_back_wall repeats every 8 m (pilasters every 4 m)
TIDE = 0.9          # the flood's high-water mark, metres above the floor

CLAD = "#a8a08c"
MINT = "#8fae9f"
CORAL = "#c48878"
TEAL = "#4f8784"
MUSTARD = "#c9a24f"
TERRACOTTA = "#a0583f"
CHROME = "#a3aaa9"
TERRAZZO = "#a89f8e"
DARK = "#1b1a18"
NEON_PINK = "#d3a3ae"
NEON_TEAL = "#94c2bc"
NEON_GOLD = "#dccf98"


# --- helpers -----------------------------------------------------------------------

def _srgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def tidemark(z_m=TIDE, k=0.8, tint="#3a4236"):
    """post(): darken everything below the flood line a little and draw a silty tide
    line across it, wobbling. Works on the raw strip before cropping."""
    def post(arr, fw, frames, px_per_m):
        solid = arr[..., 3] > 0.6
        rows = np.where(solid.any(axis=1))[0]
        base = rows[-1]
        h, w = arr.shape[:2]
        cols = np.arange(w) / px_per_m
        line = base - z_m * px_per_m + (np.sin(cols * 7.0) * 0.015 + np.sin(cols * 2.3 + 1) * 0.03) * px_per_m
        rr = np.arange(h)[:, None]
        below = (rr > line[None, :]) & solid
        t = _srgb(tint)
        rgb = arr[..., :3]
        rgb[:] = np.where(below[..., None], rgb * k + t * (1 - k), rgb)
        band = (np.abs(rr - line[None, :]) < max(1.5, px_per_m * 0.012)) & solid
        rgb[:] = np.where(band[..., None], rgb * 0.55 + _srgb("#5a4e3a") * 0.45, rgb)
        return arr, fw, frames
    return post


def tube(name, pts, r, mat, y=0.0, closed=False):
    """A bent tube through (x, z) points on the plane y: neon, rails, wire."""
    pts = list(pts) + ([pts[0]] if closed else [])
    for i in range(len(pts) - 1):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        dx, dz = x1 - x0, z1 - z0
        L = math.hypot(dx, dz)
        if L < 1e-4:
            continue
        cyl(f"{name}{i}", r, L + r * 0.6, ((x0 + x1) / 2, y, (z0 + z1) / 2), mat,
            rot=(0, math.atan2(dx, dz), 0), verts=8)


def arc(cx, cz, r, a0, a1, n=16, rz=None):
    rz = rz or r
    return [(cx + r * math.cos(a0 + (a1 - a0) * t / n), cz + rz * math.sin(a0 + (a1 - a0) * t / n)) for t in range(n + 1)]


def star_pts(cx, cz, r, inner=0.45, points=5, rot=math.pi / 2):
    out = []
    for i in range(points * 2):
        a = rot + i * math.pi / points
        rr = r if i % 2 == 0 else r * inner
        out.append((cx + rr * math.cos(a), cz + rr * math.sin(a)))
    return out


def neon(name, pts, color, y, closed=False, r=0.03):
    """Dead neon: pale glass tube on little dark standoffs."""
    tube(name, pts, r, flat(color, shadow=0.7), y=y, closed=closed)
    for i, (x, z) in enumerate(pts[::3]):
        box(f"{name}_so{i}", (0.03, abs(y) * 0.0 + 0.08, 0.03), (x, y + 0.05, z), flat("#2a2826"))


def shutter(x0, x1, z_top, z_bot, y, mat, tilt=0.0, seed=0):
    """Roller shutter rolled down from z_top to z_bot (left end lower when tilt > 0)."""
    w = x1 - x0
    cx = (x0 + x1) / 2
    dark = flat("#3f4342", shadow=0.7)
    z = z_top - 0.05
    k = 0
    while z > z_bot:
        box(f"slat{seed}_{k}", (w - 0.04, 0.04, 0.09), (cx, y, z), mat, rot=(0, tilt, 0))
        box(f"slat_line{seed}_{k}", (w - 0.04, 0.045, 0.012), (cx, y - 0.003, z - 0.045), dark, rot=(0, tilt, 0))
        z -= 0.1
        k += 1
    box(f"rail{seed}", (w, 0.08, 0.1), (cx, y - 0.02, z_bot + 0.02), paint("#5a5e5a", rust=0.4, seed=seed), rot=(0, tilt, 0))
    for hx in (-0.3, 0.3):
        box(f"handle{seed}{hx}", (0.14, 0.05, 0.04), (cx + hx * w * 0.5, y - 0.07, z_bot - 0.02 - hx * w * 0.5 * math.sin(tilt)),
            flat("#2a2a28"))
    box(f"hood{seed}", (w + 0.1, 0.3, 0.28), (cx, y - 0.05, z_top + 0.14), paint("#6c706c", rust=0.3, seed=seed + 1))


def scallops(x0, x1, n, z, y, mats, r=None):
    """A scalloped valance: half-discs hanging along an awning's front edge."""
    w = (x1 - x0) / n
    r = r or w / 2
    for k in range(n):
        slab(f"scallop{x0}{k}", arc(0, 0, r, math.pi, math.tau, 10), 0.03, y, mats[k % len(mats)]).location = \
            (x0 + w * (k + 0.5), 0, z)


def interior(x0, x1, z0, z1, y, seed=0, kind="shelves"):
    """The dark shop beyond an open shutter: a few dim silhouettes, so it reads as a room."""
    w, h = x1 - x0, z1 - z0
    box(f"dark{seed}", (w, 0.1, h), ((x0 + x1) / 2, y + 0.4, (z0 + z1) / 2), flat("#191816", shadow=0.95))
    sil = flat("#2b2925", shadow=0.95)
    sil2 = flat("#34312c", shadow=0.95)
    rnd = random.Random(seed)
    if kind == "shelves":
        for k in range(3):
            box(f"shelf{seed}{k}", (w * 0.8, 0.05, 0.05), ((x0 + x1) / 2, y + 0.3, z0 + 0.5 + k * 0.6), sil2)
            for j in range(6):
                box(f"goods{seed}{k}{j}", (rnd.uniform(0.15, 0.3), 0.05, rnd.uniform(0.2, 0.4)),
                    (x0 + w * 0.15 + j * w * 0.13, y + 0.32, z0 + 0.65 + k * 0.6), sil)
    elif kind == "racks":
        for j in range(4):
            x = x0 + w * (0.15 + j * 0.23)
            box(f"rack{seed}{j}", (0.6, 0.05, 0.9), (x, y + 0.3, z0 + 0.9), sil)
            box(f"rackbar{seed}{j}", (0.7, 0.05, 0.04), (x, y + 0.31, z0 + 1.38), sil2)
    elif kind == "screens":
        for r in range(3):
            for c in range(5):
                box(f"tv{seed}{r}{c}", (w * 0.15, 0.05, 0.42), (x0 + w * (0.12 + c * 0.19), y + 0.3, z0 + 0.45 + r * 0.55), sil2)
                box(f"tvg{seed}{r}{c}", (0.04, 0.03, 0.22), (x0 + w * (0.16 + c * 0.19), y + 0.27, z0 + 0.5 + r * 0.55),
                    flat("#4a4c4a", shadow=0.9), rot=(0, 0.5, 0))
    box(f"floor_glint{seed}", (w * 0.7, 0.03, 0.03), ((x0 + x1) / 2, y + 0.2, z0 + 0.06), flat("#3a3c38", shadow=0.95))


def tiles_grid(x0, x1, z0, z1, y, dx, dz, mat):
    """Grout lines over a clad wall."""
    x = x0 + dx
    while x < x1 - 1e-3:
        box("grout_v", (0.018, 0.02, z1 - z0), (x, y, (z0 + z1) / 2), mat)
        x += dx
    z = z0 + dz
    while z < z1 - 1e-3:
        box("grout_h", (x1 - x0, 0.02, 0.018), ((x0 + x1) / 2, y, z), mat)
        z += dz


def mosaic_stripes(x, z0, z1, y, width=0.6, colors=(TEAL, "#d8ccb0", MUSTARD, "#d8ccb0", TEAL)):
    n = len(colors)
    for i, c in enumerate(colors):
        box(f"mos{x}{i}", (width / n, 0.02, z1 - z0), (x - width / 2 + width * (i + 0.5) / n, y, (z0 + z1) / 2),
            paint(c, scale=9, seed=i))


def display_window(x, w, z0, z1, frame, seed=0):
    """A shop window: frame, dark glass, and a pale glint (cutouts can't see through)."""
    box(f"wframe{seed}", (w + 0.12, 0.06, z1 - z0 + 0.12), (x, -0.03, (z0 + z1) / 2), frame)
    box(f"wglass{seed}", (w, 0.06, z1 - z0), (x, -0.05, (z0 + z1) / 2), flat("#1f2527", shadow=0.95))
    box(f"wglint{seed}", (0.05, 0.02, (z1 - z0) * 0.5), (x + w * 0.3, -0.2, z0 + (z1 - z0) * 0.65),
        flat("#c9d2d2", shadow=0.9), rot=(0, 0.5, 0))
    box(f"wglint2{seed}", (0.025, 0.02, (z1 - z0) * 0.3), (x + w * 0.38, -0.2, z0 + (z1 - z0) * 0.6),
        flat("#c9d2d2", shadow=0.9), rot=(0, 0.5, 0))




def scale_all(f, name="scale_pivot"):
    """Scale everything built so far about the origin (keeps the base on the floor)."""
    pivot = box(name, (0.01, 0.01, 0.01), (0, 0, 0), None)
    pivot.hide_render = True
    for o in list(bpy.context.scene.objects):
        if o is pivot or o.parent is not None or o.type not in ("MESH", "EMPTY"):
            continue
        C.parent(o, pivot)
    pivot.scale = (f, f, f)
    return pivot
