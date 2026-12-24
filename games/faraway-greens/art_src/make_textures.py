"""The realistic ground: packs five photographed CC0 surfaces (docs/credits.md) into two
stacks the land shader reads, and paints the leaf sheet (fir branch, birch leaves).

  python3 art_src/make_textures.py <folder with the unpacked downloads>     (land and leaves)
  python3 art_src/make_textures.py                                          (leaves only)

  assets/textures/land_colour.webp   each layer divided by its own average, so the theme's
                                     colours still decide what grass looks like
  assets/textures/land_shape.webp    normal x, normal y, height (0..1)
  assets/textures/leaves.webp        left half the branch, top right birch leaves
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "textures")
SIZE = 1024
MIDDLE = 0.32        # what every layer averages to, in linear light
# layer: [folder, how much of its own hue it keeps, how much broad blotchiness it loses]
LAYERS = [["Grass005", 0.8, 0.85], ["Grass004", 0.9, 0.75], ["Rock030", 0.35, 0.5], ["Ground054", 0.5, 0.8], ["Snow010A", 0.3, 0.8]]


def to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def broad(a, sigma):
    """A blur that wraps, by way of the frequencies."""
    f = np.fft.fftfreq(a.shape[0])
    k = np.exp(-2 * (math.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def land(source):
    colour, shape = [], []
    for name, hue, even in LAYERS:
        def read(part, mode):
            return np.asarray(Image.open(f"{source}/{name}/{name}_1K-JPG_{part}.jpg").convert(mode).resize((SIZE, SIZE)), np.float32) / 255
        lin = to_linear(read("Color", "RGB"))
        lum = lin @ np.array([0.2126, 0.7152, 0.0722])
        flat = broad(lum, 90) / lum.mean()
        lin = lin / (flat[..., None] ** even)
        grey = (lin @ np.array([0.2126, 0.7152, 0.0722]))[..., None]
        ratio = lin / lin.mean(axis=(0, 1))
        plain = grey / grey.mean()
        out = MIDDLE * (plain + (ratio - plain) * hue)
        colour.append(to_srgb(out))
        n = read("NormalGL", "RGB")
        high = read("Displacement", "L")
        high = high - broad(high, 90)
        high = np.clip(0.5 + high / (high.std() * 5 + 1e-6), 0, 1)
        shape.append(np.stack([n[..., 0], n[..., 1], high], axis=-1))
        print(name, "average", np.round(out.mean(axis=(0, 1)), 3), "clipped %.2f%%" % (100 * (out > 1).mean()))
    for file, layers in [("land_colour", colour), ("land_shape", shape)]:
        img = Image.fromarray((np.concatenate(layers) * 255 + 0.5).astype(np.uint8))
        img.save(f"{OUT}/{file}.webp", quality=88 if file == "land_colour" else 92, method=6)


def fir(w, h):
    """One fir branch seen from above, its stem at the bottom."""
    rng = random.Random(4)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def needles(x0, y0, x1, y1, length, light):
        run = math.hypot(x1 - x0, y1 - y0)
        a = math.atan2(y1 - y0, x1 - x0)
        for i in range(int(run / 1.5)):
            t = i * 1.5 / run
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            side = rng.choice([-1, 1])
            b = a + side * rng.uniform(0.35, 1.05)
            long = length * rng.uniform(0.7, 1.1) * (1 - 0.35 * t)
            k = light * rng.uniform(0.62, 1.15) * (0.75 + 0.35 * t)
            c = (int(62 * k), int(92 * k), int(48 * k + 8), 255)
            d.line([x, y, x + math.cos(b) * long, y + math.sin(b) * long], fill=c, width=5)

    cx = w / 2
    twigs = []
    for i in range(30):
        t = i / 29
        y = h * (0.985 - 0.9 * t)
        reach = w * 0.47 * (math.sin(math.pi * min(1.0, 0.22 + t * 0.86)) ** 0.8) * rng.uniform(0.82, 1.05)
        side = -1 if i % 2 else 1
        a = math.radians(rng.uniform(36, 52))
        twigs.append((cx, y, cx + side * reach * math.cos(a) * 1.15, y - reach * math.sin(a), t))
    for x0, y0, x1, y1, t in twigs:              # an under-layer in shade, then the lit twigs
        needles(x0, y0 + 10, x1, y1 + 10, w * 0.05, 0.55)
    for x0, y0, x1, y1, t in twigs:
        d.line([x0, y0, x1, y1], fill=(74, 56, 38, 255), width=5)
        needles(x0, y0, x1, y1, w * 0.046, 1.05)
        for s in (-1, 1):                        # each twig carries two more
            for u in (0.42, 0.68):
                a = math.atan2(y1 - y0, x1 - x0) + s * 0.75
                x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
                long = math.hypot(x1 - x0, y1 - y0) * 0.3
                needles(x, y, x + math.cos(a) * long, y + math.sin(a) * long, w * 0.05, 1.15)
    d.line([cx, h, cx, h * 0.1], fill=(80, 60, 42, 255), width=11)
    needles(cx, h * 0.97, cx, h * 0.03, w * 0.06, 1.1)
    return img


def birch(w):
    """A spray of small pointed leaves, pale so each tree can be tinted."""
    rng = random.Random(9)
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(7):
        a = k * math.tau / 7 + rng.uniform(-0.3, 0.3)
        d.line([w / 2, w / 2, w / 2 + math.cos(a) * w * 0.4, w / 2 + math.sin(a) * w * 0.4], fill=(92, 74, 52, 255), width=6)
    for i in range(330):
        deep = i / 330                            # later ones are nearer, and brighter
        r = w * 0.445 * math.sqrt(rng.random())
        a = rng.random() * math.tau
        x, y = w / 2 + math.cos(a) * r, w / 2 + math.sin(a) * r
        turn = a + rng.uniform(-1.1, 1.1)
        long, wide = w * rng.uniform(0.042, 0.062), w * rng.uniform(0.02, 0.029)
        pts = []
        for j in range(12):
            u = j / 12 * math.tau
            px, py = math.cos(u) * long, math.sin(u) * wide * (1.15 if math.cos(u) < 0 else 0.8)
            pts.append((x + px * math.cos(turn) - py * math.sin(turn), y + px * math.sin(turn) + py * math.cos(turn)))
        k = (0.5 + 0.5 * deep) * rng.uniform(0.82, 1.08)
        d.polygon(pts, fill=(int(205 * k), int(206 * k), int(150 * k * rng.uniform(0.7, 1.1)), 255))
        d.line([x - math.cos(turn) * long, y - math.sin(turn) * long, x + math.cos(turn) * long, y + math.sin(turn) * long], fill=(int(225 * k), int(222 * k), int(175 * k), 255), width=3)
    return img


def leaves():
    big = 2
    sheet = Image.new("RGBA", (SIZE * big, SIZE * big), (0, 0, 0, 0))
    half = SIZE * big // 2
    sheet.paste(fir(half - 32, SIZE * big - 32), (16, 16))
    sheet.paste(birch(half - 32), (half + 16, 16))
    a = np.asarray(sheet, np.float32) / 255
    # Carry the leaf colour out under the clear parts, or every edge gets a dark rim.
    rgb, alpha = a[..., :3] * a[..., 3:], a[..., 3]
    full = rgb.copy()
    seen = alpha.copy()
    for sigma in (3, 9, 30, 90):
        grown = np.stack([broad(rgb[..., i], sigma) for i in range(3)], -1)
        weight = np.maximum(broad(alpha, sigma), 1e-5)
        todo = np.clip(1 - seen, 0, 1)
        use = np.clip(weight * 12, 0, 1) * todo
        full += (grown / weight[..., None]) * use[..., None]
        seen += use
    full = np.clip(full / np.maximum(seen, 1e-4)[..., None], 0, 1)
    small = [np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.BOX)) for c in (full[..., 0], full[..., 1], full[..., 2], alpha)]
    Image.fromarray(np.stack(small, -1), "RGBA").save(f"{OUT}/leaves.webp", quality=92, method=6, exact=True)


os.makedirs(OUT, exist_ok=True)
if len(sys.argv) > 1:
    land(sys.argv[1])
leaves()
