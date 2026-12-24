"""The realistic ground: packs six photographed CC0 surfaces (docs/credits.md) into two
stacks the land shader reads.

  python3 art_src/make_textures.py <folder with the unpacked downloads>

  assets/textures/land_colour.webp   each layer divided by its own average, so the theme's
                                     colours still decide what grass looks like
  assets/textures/land_shape.webp    normal x, normal y, height (0..1)
"""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "textures")
SIZE = 1024
MIDDLE = 0.32        # what every layer averages to, in linear light
# layer: [folder, how much of its own hue it keeps, how much broad blotchiness it loses]
LAYERS = [["Grass005", 0.8, 0.85], ["Grass004", 0.9, 0.75], ["rock_face_03", 0.3, 0.45], ["Ground054", 0.5, 0.8], ["Snow010A", 0.3, 0.8], ["Ground037", 0.8, 0.6]]


def to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def broad(a, sigma):
    """A blur that wraps, by way of the frequencies."""
    down, along = np.fft.fftfreq(a.shape[0]), np.fft.fftfreq(a.shape[1])
    k = np.exp(-2 * (math.pi * sigma) ** 2 * (down[:, None] ** 2 + along[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def land(source):
    colour, shape = [], []
    for name, hue, even in LAYERS:
        def read(part, mode):
            file = f"{source}/{name}/{name}_1K-JPG_{part}.jpg"
            if not os.path.exists(file):             # Poly Haven names its parts differently
                file = f"{source}/{name}/" + {"Color": "Diffuse", "NormalGL": "nor_gl", "Displacement": "Displacement"}[part] + ".jpg"
            return np.asarray(Image.open(file).convert(mode).resize((SIZE, SIZE)), np.float32) / 255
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


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    land(sys.argv[1])
