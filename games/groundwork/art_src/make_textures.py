"""Packs the photographed CC0 surfaces (docs/credits.md) into the stacks the shaders read.

  python3 -I art_src/make_textures.py <folder of unpacked 1K-JPG downloads> [skies folder [sky name]]
  (a "-" for the first makes only the sky)

  assets/textures/ground_colour.webp, ground_shape.webp   the land's layers, one above another
  assets/textures/built_colour.webp, built_shape.webp     walls, concrete, felt, wood, brick
  assets/textures/noise.webp                              four soft noises, seamless
  assets/textures/sky.webp                                the upper half of the storm sky
  assets/textures/sky_bog.webp                            and of the one over Soft Ground
Shape files hold the normal's x and y and the height.
"""
import glob
import os
import site
import sys

sys.path.append(site.getusersitepackages())
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
# name, brightness (linear average), how much broad blotchiness it loses
GROUND = [("Grass004", 0.075, 0.8), ("Ground103", 0.13, 0.6), ("Asphalt031", 0.085, 0.7), ("Concrete034", 0.33, 0.4), ("Gravel041", 0.24, 0.7), ("Ground067", 0.085, 0.6), ("Gravel022", 0.25, 0.7)]
BUILT = [("Plaster007", 0.5, 0.2), ("Concrete042A", 0.5, 0.3), ("Rocks011", 0.5, 0.6), ("Asphalt026C", 0.5, 0.4), ("Planks023A", 0.5, 0.3), ("Bricks090", 0.5, 0.4)]


def broad(a, sigma):
    down, along = np.fft.fftfreq(a.shape[0]), np.fft.fftfreq(a.shape[1])
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (down[:, None] ** 2 + along[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def pack(source, layers, size, name, keep):
    colour, shape = [], []
    for folder, middle, even in layers:
        def read(part, mode):
            f = glob.glob(f"{source}/{folder}/*{part}.jpg")
            return np.asarray(Image.open(f[0]).convert(mode).resize((size, size), Image.LANCZOS), np.float32) / 255
        lin = read("Color", "RGB") ** 2.2
        lum = lin.mean(2)
        lin = lin / ((broad(lum, size / 11) / lum.mean())[..., None] ** even)
        grey = lin.mean(2, keepdims=True)
        lin = grey + (lin - grey) * keep
        lin = np.clip(lin / lin.mean() * middle, 0, 1)
        colour.append(lin ** (1 / 2.2))
        n = read("NormalGL", "RGB")
        try:
            high = read("Displacement", "L")
        except IndexError:
            high = lum
        high = high - broad(high, size / 11)
        shape.append(np.stack([n[..., 0], n[..., 1], np.clip(0.5 + high / (high.std() * 5 + 1e-6), 0, 1)], -1))
    for file, parts, q in ((name + "_colour", colour, 88), (name + "_shape", shape, 92)):
        Image.fromarray((np.concatenate(parts) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{file}.webp", quality=q, method=6)
        print(file, len(parts), "layers")


def noise(size=512):
    rng = np.random.default_rng(3)
    f = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.fftfreq(size)[None, :]) * size
    out = []
    for low, power in ((3, 1.7), (6, 1.5), (14, 1.2), (30, 0.9)):
        a = np.fft.fft2(rng.normal(size=(size, size))) * np.where(f < low, 0, (np.maximum(f, 1) / low) ** -power)
        a = np.real(np.fft.ifft2(a))
        out.append(np.clip(0.5 + a / a.std() * 0.19, 0, 1))
    Image.fromarray((np.stack(out[:3], -1) * 255).astype(np.uint8)).save(f"{OUT}/noise.webp", quality=95)


def read_hdr(path):
    raw = open(path, "rb").read()
    head = raw.index(b"\n\n") + 2
    end = raw.index(b"\n", head)
    size = raw[head:end].split()
    h, w = int(size[1]), int(size[3])
    out = np.zeros((h // 2, 4, w), np.uint8)
    p = end + 1
    for y in range(h // 2):
        p += 4
        for c in range(4):
            x, row = 0, out[y, c]
            while x < w:
                n = raw[p]
                if n > 128:
                    row[x:x + n - 128] = raw[p + 1]
                    x += n - 128
                    p += 2
                else:
                    row[x:x + n] = np.frombuffer(raw, np.uint8, n, p + 1)
                    x += n
                    p += n + 1
    return out[:, :3].astype(np.float32).transpose(0, 2, 1) * np.ldexp(1.0, out[:, 3].astype(int) - 136)[..., None].astype(np.float32)


def sky(path, name="sky"):
    img = read_hdr(path)
    h, w, _ = img.shape
    light = img.mean(2)
    soft = light[: h // 32 * 32, : w // 32 * 32].reshape(h // 32, 32, w // 32, 32).mean((1, 3))
    sun = np.unravel_index(np.argmax(soft[: -2]), soft.shape)
    sun = (sun[0] * 32 + 16, sun[1] * 32 + 16)
    img = np.roll(img, -sun[1], 1) * (0.3 / np.median(light[: h * 3 // 4]))
    grey = img.mean(2, keepdims=True)
    img = np.clip(grey + (img - grey) * 1.15, 0, None)
    img = np.where(img > 1.4, 1.4 + (img - 1.4) / (1 + (img - 1.4) * 0.8), img)
    Image.fromarray(np.uint8(np.clip(img / 4, 0, 1) ** (1 / 2.2) * 255 + 0.5)).resize((2048, 512), Image.LANCZOS).save(f"{OUT}/{name}.webp", quality=97, method=6)
    print("sky: horizon", [round(float(v), 2) for v in img[-60:-10].reshape(-1, 3).mean(0)], "sun", round(90 - 90 * sun[0] / h), "up")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if len(sys.argv) > 2:
        sky(glob.glob(sys.argv[2] + "/*.hdr")[0], *sys.argv[3:4])
        if sys.argv[1] == "-":          # only the sky
            sys.exit()
    pack(sys.argv[1], GROUND, 1024, "ground", 0.85)
    pack(sys.argv[1], BUILT, 512, "built", 0.5)
    noise()
