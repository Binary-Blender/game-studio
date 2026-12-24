"""Photographed skies, from Poly Haven HDRIs (CC0, named in docs/credits.md).

  python3 art_src/make_skies.py <folder of .hdr files> [land...]

Writes assets/scenery/<course>_sky.webp: the upper half of the sky, 4096 x 1024, brightness kept
as (light / 4) ^ (1 / 2.2). The photographed sun is toned down and the picture turned so it was
at the left edge: sky.gdshader puts the game's own sun there. Prints the colour of each horizon,
for the haze in game/look.gd.
"""

import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "scenery")
# course: file, how bright the middle of the sky should come out, how much colour, a tint
SKIES = {
    "cloudpine": ("kloofendal_38d_partly_cloudy_puresky", 0.33, 1.15, (0.97, 1.0, 1.04)),
    "coral": ("kloofendal_48d_partly_cloudy_puresky", 0.5, 1.05, (0.84, 1.06, 1.02)),
    "ember": ("kloofendal_43d_clear_puresky", 0.35, 1.1, (1.0, 1.0, 0.98)),
    "cloudpine_lake": ("table_mountain_1_puresky", 0.34, 1.1, (0.96, 1.0, 1.03)),
    "cloudpine_sky": ("kloppenheim_06_puresky", 0.36, 1.2, (1.08, 0.96, 0.94)),
    "coral_karst": ("sunflowers_puresky", 0.42, 1.1, (0.98, 1.03, 1.02)),
    "coral_fire": ("belfast_sunset_puresky", 0.2, 1.35, (1.06, 0.93, 1.0)),
    "ember_falls": ("rustig_koppie_puresky", 0.36, 1.05, (0.98, 1.0, 1.0)),
    "ember_dunes": ("qwantani_sunset_puresky", 0.34, 1.25, (1.12, 0.98, 0.86)),
}


def read_hdr(path):
    """A Radiance picture, run-length packed, as floats."""
    raw = open(path, "rb").read()
    head = raw.index(b"\n\n") + 2
    end = raw.index(b"\n", head)
    size = raw[head:end].split()
    h, w = int(size[1]), int(size[3])
    out = np.zeros((h // 2, 4, w), np.uint8)           # the upper half is all we need
    p = end + 1
    for y in range(h // 2):
        p += 4
        for c in range(4):
            x = 0
            row = out[y, c]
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
    rgb = out[:, :3].astype(np.float32).transpose(0, 2, 1)
    return rgb * np.ldexp(1.0, out[:, 3].astype(int) - 136)[..., None].astype(np.float32)


def main():
    for course, (name, middle, colour, tint) in SKIES.items():
        if len(sys.argv) > 2 and course not in sys.argv[2:]:
            continue
        img = read_hdr(os.path.join(sys.argv[1], name + ".hdr"))
        h, w, _ = img.shape
        light = img.mean(2)
        sun = np.unravel_index(np.argmax(light), light.shape)
        img = np.roll(img, -sun[1], 1)
        img *= middle / np.median(light[: h * 3 // 4])
        grey = img.mean(2, keepdims=True)
        img = np.clip(grey + (img - grey) * colour, 0, None) * np.array(tint, np.float32)
        img = np.where(img > 1.4, 1.4 + (img - 1.4) / (1 + (img - 1.4) * 0.8), img)     # tame the glare
        img = img[:, : w // 4 * 4]
        code = np.clip(img / 4.0, 0, 1) ** (1 / 2.2)
        Image.fromarray(np.uint8(code * 255 + 0.5)).resize((4096, 1024), Image.LANCZOS).save(f"{OUT}/{course}_sky.webp", quality=88)
        low = img[-60:-10].reshape(-1, 3).mean(0)
        print(course, "sun", round(90 - 90 * sun[0] / h, 1), "degrees up; horizon", [round(float(v), 2) for v in low], "top", [round(float(v), 2) for v in img[:200].reshape(-1, 3).mean(0)])


main()
