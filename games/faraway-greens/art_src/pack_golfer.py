"""The golfer's textures, from the CC0 packs named in docs/credits.md, and wrinkled cloth.

  python3 art_src/pack_golfer.py <asset folder>
"""

import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
SYSTEM = "makehuman_system_assets/"
FILES = {
    "golfer_skin": (SYSTEM + "skins/young_caucasian_male/young_lightskinned_male_diffuse.png", 1024, "RGB"),
    "golfer_shoes": (SYSTEM + "clothes/shoes05/shoes05_diffuse.png", 512, "RGB"),
    "golfer_hair": (SYSTEM + "hair/short04/short04_diffuse.png", 512, "RGBA"),
    "golfer_brows": (SYSTEM + "eyebrows/eyebrow001/eyebrow001.png", 256, "RGBA"),
    "golfer_eyes": (SYSTEM + "eyes/materials/brownlight_eye.png", 256, "RGB"),
}


def waves(n, seed, low, high, stretch):
    """Tileable noise from random waves between two frequencies, longer one way."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f, f)
    r = np.hypot(fx * stretch, fy)
    keep = (r > low) & (r < high)
    spec = np.where(keep, 1.0 / np.maximum(r, 1) ** 1.4, 0) * np.exp(1j * rng.uniform(0, 2 * np.pi, (n, n)))
    out = np.fft.ifft2(spec).real
    return out / out.std()


def cloth(n=512):
    """Soft folds that gather into creases, with a fine weave: a facing map."""
    a, b = waves(n, 3, 1.5, 9, 0.45), waves(n, 4, 2, 14, 0.7)
    folds = -np.abs(a) * 0.7 - np.abs(b) * 0.35
    y, x = np.mgrid[0:n, 0:n]
    weave = (np.sin(x * 2 * np.pi / 4) * np.sin(y * 2 * np.pi / 4)) * 0.02
    h = folds * 3.4 + weave * 3
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    v = np.dstack([-dx, dy, np.ones_like(h)])
    v /= np.linalg.norm(v, axis=2, keepdims=True)
    return Image.fromarray(np.uint8(np.clip(v * 0.5 + 0.5, 0, 1) * 255))


def main():
    for name, (path, size, mode) in FILES.items():
        img = Image.open(os.path.join(sys.argv[1], path)).convert(mode).resize((size, size), Image.LANCZOS)
        img.save(f"{OUT}/{name}.webp", quality=90)
    cloth().save(f"{OUT}/cloth_facing.webp", quality=95)


main()
