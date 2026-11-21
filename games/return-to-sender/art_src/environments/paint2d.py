"""Sky pieces and tileable grounds, painted with numpy (no Blender needed).

    python3 paint2d.py [preview] [grounds] [sky] [concrete] [linoleum] [creek] [mall] [orchard]

Grounds are seamless: noise is band-limited in the Fourier domain (so it wraps)
and every stroke is stamped with wrap-around. Everything is posterised into a
few flat tones so it matches the painted-card look of the Blender pieces.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent
REPO = GAME.parent.parent
PREVIEW = "preview" in sys.argv
OUT = REPO / "builds" / "env_preview" if PREVIEW else GAME / "art" / "environments"
PARTS = REPO / "builds" / "manifest_parts"
OUT.mkdir(parents=True, exist_ok=True)
PARTS.mkdir(parents=True, exist_ok=True)
S = 0.5 if PREVIEW else 1.0


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255


def save(name, rgba, entry):
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA")
    img.save(OUT / f"{name}.png")
    entry = {"file": f"res://art/environments/{name}.png", **entry}
    if not PREVIEW:
        (PARTS / f"{name}.json").write_text(json.dumps({name: entry}))
    print("PAINTED", name, img.size)


def tile_noise(n, scale, seed, octaves=4):
    """Seamless fractal noise in [0,1]: white noise filtered in the frequency domain."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    out = np.zeros((n, n), np.float32)
    amp = 1.0
    for o in range(octaves):
        cutoff = scale * (2 ** o) / n
        spec = np.fft.fft2(rng.standard_normal((n, n)))
        filt = np.exp(-(f / cutoff) ** 2)
        layer = np.real(np.fft.ifft2(spec * filt))
        layer = (layer - layer.mean()) / (layer.std() + 1e-6)
        out += layer * amp
        amp *= 0.5
    out = (out - out.min()) / (out.max() - out.min())
    return out


def posterise(v, levels):
    return np.floor(v * levels).clip(0, levels - 1) / (levels - 1)


def ramp(v, stops):
    """Map v in [0,1] through colour stops [(pos, '#hex'), ...]."""
    pos = np.array([p for p, _ in stops])
    cols = np.stack([hexc(c) for _, c in stops])
    out = np.empty(v.shape + (3,), np.float32)
    for ch in range(3):
        out[..., ch] = np.interp(v, pos, cols[:, ch])
    return out


def stamp_wrap(canvas, x, y, r, value, mode="set"):
    """Draw a soft-edged disc into a wrapping canvas (2D float array)."""
    n = canvas.shape[0]
    ri = int(math.ceil(r)) + 1
    ys = (np.arange(int(y) - ri, int(y) + ri + 1)) % n
    xs = (np.arange(int(x) - ri, int(x) + ri + 1)) % n
    yy, xx = np.meshgrid(np.arange(int(y) - ri, int(y) + ri + 1), np.arange(int(x) - ri, int(x) + ri + 1), indexing="ij")
    d = np.sqrt((yy - y) ** 2 + (xx - x) ** 2)
    m = np.clip(r + 0.5 - d, 0, 1)
    sub = canvas[np.ix_(ys, xs)]
    if mode == "max":
        canvas[np.ix_(ys, xs)] = np.maximum(sub, m * value)
    else:
        canvas[np.ix_(ys, xs)] = sub * (1 - m) + value * m


def blend_disc(rgb, x, y, r, color, alpha=1.0):
    """Paint a soft disc of `color` straight into a wrapping RGB canvas."""
    n = rgb.shape[0]
    ri = int(math.ceil(r)) + 1
    iy = np.arange(int(y) - ri, int(y) + ri + 1)
    ix = np.arange(int(x) - ri, int(x) + ri + 1)
    d = np.sqrt((iy[:, None] - y) ** 2 + (ix[None, :] - x) ** 2)
    m = (np.clip(r + 0.5 - d, 0, 1) * alpha)[..., None]
    sel = np.ix_(iy % n, ix % n)
    rgb[sel] = rgb[sel] * (1 - m) + color * m


def crack(mask, rng, n, length, width):
    x, y = rng.uniform(0, n), rng.uniform(0, n)
    ang = rng.uniform(0, 2 * math.pi)
    for _ in range(int(length)):
        ang += rng.normal(0, 0.25)
        x, y = x + math.cos(ang) * 1.5, y + math.sin(ang) * 1.5
        stamp_wrap(mask, x, y, width, 1.0, "max")
        if rng.random() < 0.01:
            crack(mask, rng, n, length * 0.4, width * 0.7)


def ground(name, size_m, base_stops, seed, cracks=0, crack_w=1.2, pebbles=0, blades=0, blade_cols=None):
    n = int(1024 * S)
    rng = np.random.default_rng(seed)
    v = 0.65 * tile_noise(n, 3, seed) + 0.35 * tile_noise(n, 24, seed + 1, octaves=3)
    v = posterise(v, 7) * 0.8 + v * 0.2      # painted tones, not photo noise
    rgb = ramp(v, base_stops)
    if blades:
        # Dry grass: short strokes in a few straw tones.
        cols = [hexc(c) for c in blade_cols]
        for _ in range(int(blades * S * S)):
            x, y = rng.uniform(0, n), rng.uniform(0, n)
            ang = -math.pi / 2 + rng.normal(0, 0.45)
            L = rng.uniform(6, 16) * S
            c = cols[rng.integers(len(cols))] * rng.uniform(0.85, 1.1)
            for t in np.linspace(0, 1, int(L) + 2):
                blend_disc(rgb, x + math.cos(ang) * L * t, y + math.sin(ang) * L * t, max(0.7, 1.4 * S * (1 - t)), c)
    if pebbles:
        lit, dark = hexc(base_stops[-1][1]) * 1.08, hexc(base_stops[0][1]) * 0.8
        for _ in range(int(pebbles * S * S)):
            x, y, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(1.5, 4.5) * S
            blend_disc(rgb, x + r * 0.35, y + r * 0.35, r, dark, 0.6)
            blend_disc(rgb, x, y, r, lit * rng.uniform(0.75, 1.0))
    if cracks:
        mask = np.zeros((n, n), np.float32)
        for _ in range(cracks):
            crack(mask, rng, n, rng.uniform(150, 400) * S, crack_w * S)
        rgb = rgb * (1 - mask[..., None] * 0.75)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save(name, rgba, {"height": size_m, "tile": size_m})


def sky_dusk():
    w, h = int(2048 * S), int(1024 * S)
    y = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    rgb = ramp(y, [(0.0, "#1f2833"), (0.35, "#3d3f4a"), (0.6, "#7a5c55"), (0.82, "#c08460"), (1.0, "#d9a070")])
    rng = np.random.default_rng(5)
    # Cut-paper cloud bands: smooth noise thresholded into a few flat layers.
    yy = np.linspace(0, 1, h)[:, None]
    xs = np.linspace(0, 1, w)
    # Cut-paper cloud banks: scalloped tops, flat fills, a lit rim. Back to front.
    for z, thick, col, alpha, lumps in [(0.33, 0.09, "#3f3f4b", 0.95, 9), (0.47, 0.10, "#5e4e52", 0.95, 7),
                                        (0.6, 0.10, "#8a6457", 0.95, 11), (0.72, 0.09, "#b57a5a", 0.9, 6)]:
        phase = rng.uniform(0, 1)
        bumps = np.abs(np.sin((xs + phase) * math.pi * lumps)) ** 0.6
        bumps += 0.4 * np.abs(np.sin((xs + phase * 2) * math.pi * lumps * 2.3)) ** 0.6
        top = z - bumps * thick * 0.55
        bot = z + thick * (0.5 + 0.2 * np.sin(xs * math.pi * 3 + phase * 6))
        m = ((yy > top[None, :]) & (yy < bot[None, :])).astype(np.float32)
        m = np.array(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7 * S))) / 255
        shade = np.clip(np.roll(m, int(5 * S) + 1, axis=0) - m, 0, 1)   # soft shadow under each bank
        rgb = rgb * (1 - shade[..., None] * 0.25)
        rgb = rgb * (1 - m[..., None] * alpha) + hexc(col) * m[..., None] * alpha
        rim = np.clip(m - np.roll(m, int(3 * S) + 1, axis=0), 0, 1)
        rgb = rgb * (1 - rim[..., None] * 0.45) + hexc("#e8c49a") * rim[..., None] * 0.45
    rgba = np.concatenate([rgb, np.ones((h, w, 1), np.float32)], axis=2)
    save("sky_dusk", rgba, {"height": 60.0, "sky": True})


def sun():
    n = int(512 * S)
    yy, xx = np.mgrid[0:n, 0:n] / n - 0.5
    d = np.sqrt(xx ** 2 + yy ** 2) * 2
    disc = np.clip((0.42 - d) * n * 0.25, 0, 1)
    glow = np.clip(1 - d, 0, 1) ** 2.2 * 0.55
    ring = np.clip(1 - np.abs(d - 0.62) * 18, 0, 1) * 0.18
    a = np.clip(disc + glow + ring, 0, 1)
    rgb = np.where(disc[..., None] > 0.5, hexc("#fbe6bd"), hexc("#f6d7a0"))
    save("sun", np.concatenate([rgb, a[..., None]], axis=2), {"height": 13.0, "sky": True})


def halo():
    """The Halo: a pale orbital ring of stations arcing over the whole sky."""
    w, h = int(3000 * S), int(700 * S)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d, g = ImageDraw.Draw(img), ImageDraw.Draw(glow)

    def pt(t, off=0.0):
        p0, p1, p2 = (0, h * 0.98 + off), (w / 2, -h * 0.47 + off), (w, h * 0.98 + off)
        return ((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
    ts = np.linspace(0, 1, 400)
    for off, width, col in ((0, 10, (243, 230, 200, 150)), (14 * S, 3, (243, 230, 200, 90)), (-9 * S, 2, (250, 240, 215, 120))):
        pts = [pt(t, off) for t in ts]
        d.line(pts, fill=col, width=max(1, int(width * S)))
    g.line([pt(t) for t in ts], fill=(255, 225, 180, 90), width=int(40 * S))
    # Stations: hubs with solar wings and a lit window or two.
    for t in (0.14, 0.27, 0.41, 0.5, 0.59, 0.73, 0.86):
        x, y = pt(t)
        r = (16 if t == 0.5 else 11) * S
        g.ellipse([x - r * 3, y - r * 3, x + r * 3, y + r * 3], fill=(255, 235, 200, 60))
        d.rectangle([x - r * 2.6, y - r * 0.35, x + r * 2.6, y + r * 0.35], fill=(205, 200, 185, 230))
        for sx in (-1, 1):
            d.rectangle([x + sx * r * 2.6 - (r * 1.4 if sx > 0 else 0), y - r * 1.1, x + sx * r * 2.6 + (r * 1.4 if sx < 0 else 0), y + r * 1.1],
                        fill=(110, 130, 160, 220))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(245, 236, 214, 255))
        d.ellipse([x - r * 0.35, y - r * 0.35, x + r * 0.35, y + r * 0.35], fill=(255, 210, 140, 255))
    glow = glow.filter(ImageFilter.GaussianBlur(14 * S))
    out = Image.alpha_composite(glow, img)
    arr = np.array(out).astype(np.float32) / 255
    save("halo", arr, {"height": 26.0, "sky": True})


ARGS = [a for a in sys.argv[1:] if a != "preview"]
if not ARGS or "grounds" in ARGS:
  ground("ground_dirt", 4.0, [(0.0, "#3a3028"), (0.45, "#4e3f32"), (0.75, "#614e3e"), (1.0, "#725c48")], 1,
         cracks=6, crack_w=1.0, pebbles=420)
  ground("ground_asphalt", 5.0, [(0.0, "#26272a"), (0.5, "#36373a"), (0.85, "#45454a"), (1.0, "#545357")], 2,
         cracks=14, crack_w=1.3, pebbles=900)
  ground("ground_lawn", 4.0, [(0.0, "#2a2410"), (0.45, "#3d3416"), (0.8, "#4b3f1c"), (1.0, "#564822")], 3,
         blades=9000, blade_cols=["#6e5a28", "#5e4e20", "#7a6430", "#4a3f1a", "#535c24"], pebbles=60)


def concrete():
    """Stained depot floor: poured slabs with expansion joints, oil, tyre scuffs."""
    n = int(1024 * S)
    rng = np.random.default_rng(7)
    v = 0.6 * tile_noise(n, 2, 7) + 0.4 * tile_noise(n, 30, 8, octaves=3)
    v = posterise(v, 6) * 0.75 + v * 0.25
    rgb = ramp(v, [(0.0, "#4a4844"), (0.5, "#5e5b56"), (0.85, "#6e6a63"), (1.0, "#7a756d")])
    # Oil stains: many faint blots, so they read soft rather than as circles.
    for _ in range(9):
        x, y, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(25, 70) * S
        for k in range(30):
            blend_disc(rgb, x + rng.normal(0, r * 0.35), y + rng.normal(0, r * 0.25), r * rng.uniform(0.15, 0.45),
                       hexc("#2c2a28"), 0.05)
    # Expansion joints on a 2 m grid (the tile is 4 m, so the grid wraps).
    joint = np.zeros((n, n), np.float32)
    for c in (0, n // 2):
        joint[:, max(0, c - 1):c + 2] = 1
        joint[max(0, c - 1):c + 2, :] = 1
    rgb = rgb * (1 - joint[..., None] * 0.55)
    mask = np.zeros((n, n), np.float32)
    for _ in range(5):
        crack(mask, rng, n, rng.uniform(120, 300) * S, 1.0 * S)
    rgb = rgb * (1 - mask[..., None] * 0.6)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("ground_concrete", rgba, {"height": 4.0, "tile": 4.0})


def linoleum():
    """The clubhouse floor: faded two-tone checker, low contrast because fighters stand on it."""
    n = int(1024 * S)
    tiles = 8                       # 8 x 8 checks per texture tile (0.5 m each over 4 m)
    yy, xx = np.mgrid[0:n, 0:n] * tiles // n
    check = ((xx + yy) % 2).astype(np.float32)
    a, b = hexc("#c9bfa5"), hexc("#80978b")
    rgb = a * (1 - check[..., None]) + b * check[..., None]
    grime = tile_noise(n, 3, 9)
    rgb = rgb * (0.82 + 0.18 * posterise(grime, 5)[..., None])
    rng = np.random.default_rng(10)
    for _ in range(int(400 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, math.pi)
        L = rng.uniform(10, 40) * S
        for t in np.linspace(0, 1, int(L)):
            blend_disc(rgb, x + math.cos(ang) * L * t, y + math.sin(ang) * L * t, 0.8 * S, hexc("#4a4640"), 0.25)
    grout = np.zeros((n, n), np.float32)
    step = n // tiles
    for c in range(0, n, step):
        grout[:, c:c + 1] = 1
        grout[c:c + 1, :] = 1
    rgb = rgb * (1 - grout[..., None] * 0.3)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("ground_linoleum", rgba, {"height": 4.0, "tile": 4.0})


def flow_noise(n, along, across, seed):
    """Seamless noise stretched along X: long streaks, like slow current."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    filt = np.exp(-((fx / (along / n)) ** 2 + (fy / (across / n)) ** 2))
    out = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * filt))
    return (out - out.min()) / (out.max() - out.min())


def creek():
    """Rust Creek: murky, slow water seen from above. Tileable; lies flat on the ground.
    Current runs along X (the path), so streaks and ripples run that way too."""
    n = int(1024 * S)
    rng = np.random.default_rng(12)
    v = 0.6 * flow_noise(n, 2, 10, 12) + 0.4 * flow_noise(n, 8, 40, 13)
    v = posterise(v, 9) * 0.45 + v * 0.55
    rgb = ramp(v, [(0.0, "#1c2622"), (0.4, "#2b3a32"), (0.7, "#3d4d3c"), (1.0, "#56604a")])
    rust = flow_noise(n, 3, 6, 14)[..., None]
    rust = np.clip((rust - 0.62) * 4, 0, 1) * 0.4
    rgb = rgb * (1 - rust) + hexc("#5e3a22") * rust
    # Oily sheen along the current.
    for _ in range(int(60 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        L = rng.uniform(60, 160) * S
        col = hexc(rng.choice(["#6f7a8a", "#7a6a8a", "#5f7a6a"]))
        for t in np.linspace(0, 1, int(L / 2)):
            blend_disc(rgb, x + L * t, y + math.sin(t * 5 + x) * 2 * S, 1.6 * S, col, 0.1)
    # Ripple highlights: short pale arcs, bunched where the flow catches.
    for _ in range(int(420 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        L = rng.uniform(10, 26) * S
        for t in np.linspace(0, 1, max(3, int(L))):
            blend_disc(rgb, x + L * t, y - math.sin(t * math.pi) * 2.2 * S, 0.9 * S, hexc("#9aa48a"), 0.45)
    for _ in range(int(20 * S * S)):   # leaves and scum
        blend_disc(rgb, rng.uniform(0, n), rng.uniform(0, n), rng.uniform(2, 5) * S, hexc("#7a5a32"), 0.85)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("creek_water", rgba, {"height": 4.0, "tile": 4.0, "flat": True})


if not ARGS or "sky" in ARGS:
    sky_dusk()
    sun()
    halo()
if not ARGS or "concrete" in ARGS:
    concrete()
if not ARGS or "linoleum" in ARGS:
    linoleum()
if not ARGS or "creek" in ARGS:
    creek()


# --- Chapter 3: the Drowned Mall ------------------------------------------------------

def ring(rgb, x, y, r, color, alpha, width=1.0):
    """A thin soft ring (ripple, cup rim) into a wrapping RGB canvas."""
    n = rgb.shape[0]
    ri = int(math.ceil(r + width)) + 1
    iy = np.arange(int(y) - ri, int(y) + ri + 1)
    ix = np.arange(int(x) - ri, int(x) + ri + 1)
    d = np.sqrt((iy[:, None] - y) ** 2 + (ix[None, :] - x) ** 2)
    m = (np.clip(width - np.abs(d - r), 0, 1) * alpha)[..., None]
    sel = np.ix_(iy % n, ix % n)
    rgb[sel] = rgb[sel] * (1 - m) + color * m


def blend_rect(rgb, x, y, w, h, ang, color, alpha=1.0):
    """A soft-edged rotated rectangle (centre x, y) into a wrapping RGB canvas."""
    n = rgb.shape[0]
    ri = int(math.ceil(max(w, h))) + 2
    iy = np.arange(int(y) - ri, int(y) + ri + 1)
    ix = np.arange(int(x) - ri, int(x) + ri + 1)
    dy, dx = iy[:, None] - y, ix[None, :] - x
    u = dx * math.cos(ang) + dy * math.sin(ang)
    v = -dx * math.sin(ang) + dy * math.cos(ang)
    m = np.clip(w / 2 + 0.5 - np.abs(u), 0, 1) * np.clip(h / 2 + 0.5 - np.abs(v), 0, 1)
    m = (m * alpha)[..., None]
    sel = np.ix_(iy % n, ix % n)
    rgb[sel] = rgb[sel] * (1 - m) + color * m


def mall_tile():
    """Drowned Mall floor: 1960s terrazzo in big two-tone squares with brass divider
    strips, chipped and cracked, with dried flood rings and silt where the water went
    down. Low contrast: fighters stand on it."""
    n = int(1024 * S)
    rng = np.random.default_rng(31)
    sq = 4                                   # 1 m squares over the 4 m tile
    yy, xx = np.mgrid[0:n, 0:n] * sq // n
    check = ((xx + yy) % 2).astype(np.float32)[..., None]
    a, b = hexc("#7d776c"), hexc("#7a6a62")
    rgb = a * (1 - check) + b * check
    # Terrazzo chips: sparse blobs of marble colour in each tone.
    for seed, col, thr in ((32, "#a8a090", 0.66), (33, "#57524a", 0.68), (34, "#9c7f68", 0.70), (35, "#b8b09c", 0.72),
                           (36, "#64706c", 0.72)):
        chips = tile_noise(n, int(200 * S), seed, octaves=1)
        m = np.clip((chips - thr) * 30, 0, 1)[..., None] * 0.75
        rgb = rgb * (1 - m) + hexc(col) * m
    # Soft wear: big low-frequency blotches, posterised into painted tones.
    wear = posterise(tile_noise(n, 3, 37), 5)
    rgb = rgb * (0.86 + 0.14 * wear[..., None])
    # Brass divider strips on the square grid, dulled and green in places.
    strip = np.zeros((n, n), np.float32)
    step = n // sq
    w = max(1, int(3 * S))
    for c in range(0, n, step):
        strip[:, c:c + w] = 1
        strip[c:c + w, :] = 1
    verd = tile_noise(n, 6, 38)[..., None]
    brass = hexc("#8a7448") * (1 - verd * 0.5) + hexc("#5f7466") * verd * 0.5
    rgb = rgb * (1 - strip[..., None] * 0.85) + brass * strip[..., None] * 0.85
    # Flood rings: where the water stood and dried, a darker silt wash with a sharp tide line.
    lvl = tile_noise(n, 2, 39, octaves=3)
    gy, gx = np.gradient(lvl)
    slope = np.sqrt(gx ** 2 + gy ** 2) + 1e-4
    for L, k in ((0.58, 0.10), (0.70, 0.1)):
        inside = np.clip((lvl - L) * 40, 0, 1)[..., None]
        rgb = rgb * (1 - inside * k) + hexc("#5a5040") * inside * k
        # A tide line of even width: distance to the contour is |lvl - L| / slope.
        line = np.clip(2.2 * S + 0.5 - np.abs(lvl - L) / slope, 0, 1)[..., None] * 0.4
        rgb = rgb * (1 - line) + hexc("#4a4236") * line
    # Still-wet patches: darker and a touch green, with a couple of pale glints.
    wet = np.clip((tile_noise(n, 3, 40) - 0.8) * 12, 0, 1)[..., None]
    rgb = rgb * (1 - wet * 0.3) + hexc("#454a44") * wet * 0.3
    for _ in range(int(14 * S * S) + 6):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        if wet[int(y) % n, int(x) % n, 0] > 0.5:
            blend_rect(rgb, x, y, rng.uniform(20, 50) * S, 2.0 * S, 0.0, hexc("#8a9290"), 0.35)
    # Cracks across the squares, and a few chipped corners.
    mask = np.zeros((n, n), np.float32)
    for _ in range(7):
        crack(mask, rng, n, rng.uniform(120, 320) * S, 1.1 * S)
    rgb = rgb * (1 - mask[..., None] * 0.45)
    for _ in range(10):
        cx, cy = rng.integers(0, sq) * step, rng.integers(0, sq) * step
        blend_disc(rgb, cx + rng.uniform(-6, 6) * S, cy + rng.uniform(-6, 6) * S, rng.uniform(5, 11) * S,
                   hexc("#4f4a42"), 0.8)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("ground_mall_tile", rgba, {"height": 4.0, "tile": 4.0})


def water_surface():
    """Floodwater in the mall, seen from above: still, murky green-grey, with grey
    skylight reflected in broken bands, oily sheen, and the mall's litter floating
    on it (cups, lids, straws, foam trays, a price tag, leaves). Tileable; lies flat."""
    n = int(1024 * S)
    rng = np.random.default_rng(41)
    v = 0.55 * flow_noise(n, 3, 5, 41) + 0.45 * flow_noise(n, 12, 24, 42)
    v = posterise(v, 8) * 0.5 + v * 0.5
    rgb = ramp(v, [(0.0, "#222d2a"), (0.4, "#303c36"), (0.75, "#3f4b43"), (1.0, "#525c53")])
    silt = np.clip((flow_noise(n, 2, 3, 43) - 0.6) * 4, 0, 1)[..., None] * 0.35
    rgb = rgb * (1 - silt) + hexc("#4a4232") * silt
    # Skylight reflections: rows of pale panes, broken by ripples into horizontal slivers.
    refl = np.zeros((n, n), np.float32)
    for _ in range(2):
        x0, y0 = rng.uniform(0, n), rng.uniform(0, n)
        pw, ph = rng.uniform(80, 110) * S, rng.uniform(150, 200) * S
        for i in range(3):
            for j in range(2):
                px, py = int(x0 + i * pw * 1.15), int(y0 + j * ph * 1.08)
                fade = 1.0 - 0.45 * j
                refl[np.ix_(np.arange(py, py + int(ph)) % n, np.arange(px, px + int(pw)) % n)] = fade
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    wob = flow_noise(n, 6, 20, 44)
    bands = np.sin(yy / n * math.tau * 70 + wob * 14) * 0.5 + 0.5
    refl = refl * np.clip((bands - 0.35) * 3, 0, 1)
    refl = np.real(np.fft.ifft2(np.fft.fft2(refl) * np.exp(-(np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None, :] ** 2) / (2 * (0.25 / max(1.5 * S, 0.5)) ** 2))))
    rgb = rgb * (1 - refl[..., None] * 0.3) + hexc("#97a2a2") * refl[..., None] * 0.3
    # Oily sheen: long faint lilac and green streaks.
    for _ in range(int(40 * S * S) + 10):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        L = rng.uniform(60, 180) * S
        col = hexc(rng.choice(["#6f6a86", "#5f7a6a", "#7a7060"]))
        for t in np.linspace(0, 1, int(L / 2)):
            blend_disc(rgb, x + L * t, y + math.sin(t * 4 + x) * 3 * S, 1.8 * S, col, 0.08)
    # Small ripple highlights everywhere.
    for _ in range(int(260 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        L = rng.uniform(8, 20) * S
        for t in np.linspace(0, 1, max(3, int(L))):
            blend_disc(rgb, x + L * t, y - math.sin(t * math.pi) * 1.8 * S, 0.8 * S, hexc("#7c8a80"), 0.3)
    # Floating litter, each with a faint ripple ring.
    shadow = hexc("#151c1a")

    def ripple(x, y, r):
        ring(rgb, x, y, r * 1.6, hexc("#7c8a80"), 0.25, 1.0 * S)
        ring(rgb, x, y, r * 2.3, hexc("#7c8a80"), 0.12, 1.0 * S)

    for _ in range(9):     # paper cups seen from above: rim, dark inside, coloured band
        x, y, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(14, 18) * S
        ripple(x, y, r)
        blend_disc(rgb, x + 2 * S, y + 2 * S, r, shadow, 0.5)
        blend_disc(rgb, x, y, r, hexc(rng.choice(["#b8ae98", "#a8a290"])))
        ring(rgb, x, y, r * 0.8, hexc(rng.choice(["#9a4a3a", "#3f6f8c", "#b08a3a"])), 0.9, 2.2 * S)
        blend_disc(rgb, x, y, r * 0.55, hexc("#4a4438"), 0.9)
    for _ in range(6):     # lids on their side: flat discs with a cross for the straw
        x, y, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(12, 16) * S
        ripple(x, y, r)
        blend_disc(rgb, x, y, r, hexc("#a8a493"))
        blend_rect(rgb, x, y, r * 0.8, 1.6 * S, 0.6, hexc("#6a665a"), 0.8)
        blend_rect(rgb, x, y, r * 0.8, 1.6 * S, 0.6 + math.pi / 2, hexc("#6a665a"), 0.8)
    for _ in range(12):    # straws
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        blend_rect(rgb, x, y, rng.uniform(44, 64) * S, 4.0 * S, rng.uniform(0, math.pi),
                   hexc(rng.choice(["#b04a3a", "#c8b48a", "#4a7a8a"])), 0.85)
    for _ in range(4):     # foam food trays
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, math.pi)
        ripple(x, y, 30 * S)
        blend_rect(rgb, x + 3 * S, y + 3 * S, 70 * S, 48 * S, ang, shadow, 0.45)
        blend_rect(rgb, x, y, 70 * S, 48 * S, ang, hexc("#b5b0a0"))
        blend_rect(rgb, x, y, 58 * S, 36 * S, ang, hexc("#9e9a8c"))
    for _ in range(3):     # price tags: a card with a punched hole and a string
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, math.pi)
        blend_rect(rgb, x, y, 26 * S, 40 * S, ang, hexc("#c4b48a"))
        blend_disc(rgb, x - math.sin(ang) * 9 * S, y + math.cos(ang) * 9 * S, 2.2 * S, hexc("#2a332f"))
        for t in np.linspace(0, 1, 12):
            blend_disc(rgb, x - math.sin(ang) * (9 + 22 * t) * S + math.sin(t * 7) * 3 * S,
                       y + math.cos(ang) * (9 + 22 * t) * S, 0.8 * S, hexc("#8a3a2a"), 0.9)
    for _ in range(int(40 * S * S) + 10):   # leaves and scum from the planters
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        blend_rect(rgb, x, y, rng.uniform(10, 18) * S, rng.uniform(6, 9) * S, rng.uniform(0, math.pi),
                   hexc(rng.choice(["#6a5a30", "#5a6a34", "#7a5a32"])), 0.85)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("water_surface", rgba, {"height": 4.0, "tile": 4.0, "flat": True})


if not ARGS or "mall" in ARGS:
    mall_tile()
    water_surface()


# --- Chapter 4: No-Man's Orchard -------------------------------------------------------

def orchard_tile():
    """The orchard floor: long gold-green grass, clover patches, fallen leaves going
    brown, a windfall apple or two, a few wildflowers. Warm, but painted dark like the
    other grounds, and low in contrast: fighters and mines stand on it."""
    n = int(1024 * S)
    rng = np.random.default_rng(51)
    v = 0.6 * tile_noise(n, 3, 51) + 0.4 * tile_noise(n, 20, 52, octaves=3)
    v = posterise(v, 7) * 0.8 + v * 0.2
    rgb = ramp(v, [(0.0, "#2c2a12"), (0.45, "#3e3c18"), (0.8, "#4e4a1e"), (1.0, "#5c5424")])
    # Clover: rounder, greener patches.
    clover = np.clip((tile_noise(n, 5, 53) - 0.62) * 6, 0, 1)[..., None] * 0.45
    rgb = rgb * (1 - clover) + hexc("#3a4a1c") * clover
    # Grass blades in gold and green, leaning a little the same way (the afternoon wind).
    cols = [hexc(c) for c in ("#6e6228", "#7c6c2e", "#5a5e24", "#8a7834", "#4a4e1e", "#94803a")]
    for _ in range(int(11000 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = -math.pi / 2 + 0.25 + rng.normal(0, 0.4)
        L = rng.uniform(7, 17) * S
        c = cols[rng.integers(len(cols))] * rng.uniform(0.85, 1.08)
        for t in np.linspace(0, 1, int(L) + 2):
            blend_disc(rgb, x + math.cos(ang) * L * t, y + math.sin(ang) * L * t, max(0.7, 1.4 * S * (1 - t)), c)
    # Fallen leaves: small almonds in browns and old gold.
    for _ in range(int(160 * S * S) + 20):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, math.pi)
        c = hexc(rng.choice(["#7a5a2a", "#8a6a2e", "#6a4a26", "#8a7a3a"]))
        blend_rect(rgb, x + 1.5 * S, y + 1.5 * S, 13 * S, 6 * S, ang, hexc("#1e1c0e"), 0.4)
        blend_rect(rgb, x, y, 13 * S, 6 * S, ang, c, 0.9)
        blend_rect(rgb, x, y, 11 * S, 1.0 * S, ang, c * 0.7, 0.8)
    # Wildflowers: cream and yellow specks in small clusters.
    for _ in range(int(26 * S * S) + 6):
        cx, cy = rng.uniform(0, n), rng.uniform(0, n)
        col = hexc(rng.choice(["#b8ae80", "#b0943a"]))
        for k in range(rng.integers(3, 7)):
            blend_disc(rgb, cx + rng.normal(0, 10 * S), cy + rng.normal(0, 10 * S), 2.2 * S, col, 0.9)
    # A couple of windfall apples with a soft shadow and a lit side.
    for _ in range(2):
        x, y, r = rng.uniform(0, n), rng.uniform(0, n), 9 * S
        blend_disc(rgb, x + 3 * S, y + 3 * S, r * 1.1, hexc("#14120a"), 0.5)
        blend_disc(rgb, x, y, r, hexc("#5e2a1c"))
        blend_disc(rgb, x - 2.5 * S, y - 2.5 * S, r * 0.55, hexc("#74361f"))
        blend_disc(rgb, x - 0.5 * S, y - 1 * S, 1.2 * S, hexc("#3a2a18"))
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("ground_orchard_tile", rgba, {"height": 4.0, "tile": 4.0})


def mud_tile():
    """Trench mud: churned grey-brown earth, boot-trodden ruts, standing puddles holding
    the overcast sky, stones, a little rotten straw. Grey and tired, low contrast."""
    n = int(1024 * S)
    rng = np.random.default_rng(61)
    v = 0.6 * tile_noise(n, 3, 61) + 0.4 * tile_noise(n, 22, 62, octaves=3)
    v = posterise(v, 6) * 0.75 + v * 0.25
    rgb = ramp(v, [(0.0, "#24211c"), (0.45, "#302c25"), (0.8, "#3b362e"), (1.0, "#454036")])
    # Ruts: long wavering grooves, dark with a lit ridge beside them.
    for _ in range(9):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.normal(0, 0.25)
        L = rng.uniform(300, 700) * S
        w = rng.uniform(12, 20) * S
        for t in np.linspace(0, 1, int(L / (3 * S))):
            px = x + math.cos(ang) * L * t
            py = y + math.sin(ang) * L * t + math.sin(t * 9 + x) * 6 * S
            blend_disc(rgb, px, py - w * 0.8, w * 0.45, hexc("#433e34"), 0.12)
            blend_disc(rgb, px, py, w * 0.6, hexc("#1e1b17"), 0.12)
    # Boot prints: pairs of rounded ovals along a few tracks.
    for _ in range(5):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, math.tau)
        for k in range(8):
            side = 1 if k % 2 else -1
            px = x + math.cos(ang) * k * 34 * S - math.sin(ang) * side * 7 * S
            py = y + math.sin(ang) * k * 34 * S + math.cos(ang) * side * 7 * S
            blend_rect(rgb, px, py, 22 * S, 10 * S, ang, hexc("#1e1b17"), 0.4)
    # Puddles: grey sky in still water with a dark wet rim and a pale glint.
    lvl = tile_noise(n, 4, 63, octaves=3)
    wet = np.clip((lvl - 0.74) * 25, 0, 1)[..., None]
    rim = np.clip((lvl - 0.68) * 12, 0, 1)[..., None] * (1 - wet)
    rgb = rgb * (1 - rim * 0.35) + hexc("#1a1814") * rim * 0.35
    sky = ramp(tile_noise(n, 2, 64, octaves=2), [(0.0, "#363938"), (1.0, "#454846")])
    rgb = rgb * (1 - wet * 0.8) + sky * wet * 0.8
    for _ in range(int(30 * S * S) + 8):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        if wet[int(y) % n, int(x) % n, 0] > 0.6:
            blend_rect(rgb, x, y, rng.uniform(18, 40) * S, 1.8 * S, 0.0, hexc("#646a66"), 0.35)
    # Stones and rotten straw.
    for _ in range(int(420 * S * S)):
        x, y, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(1.5, 4.5) * S
        if wet[int(y) % n, int(x) % n, 0] > 0.3:
            continue
        blend_disc(rgb, x + r * 0.4, y + r * 0.4, r, hexc("#181612"), 0.5)
        blend_disc(rgb, x, y, r, hexc(rng.choice(["#5a564c", "#4e4a42", "#62584a"])))
    for _ in range(int(260 * S * S)):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        blend_rect(rgb, x, y, rng.uniform(8, 18) * S, 1.6 * S, rng.uniform(0, math.pi),
                   hexc(rng.choice(["#5e5432", "#4e4630"])), 0.7)
    rgba = np.concatenate([rgb, np.ones((n, n, 1), np.float32)], axis=2)
    save("ground_mud_tile", rgba, {"height": 4.0, "tile": 4.0})


if not ARGS or "orchard" in ARGS:
    orchard_tile()
    mud_tile()
