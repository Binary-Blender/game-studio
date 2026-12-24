"""Wood, stone, plaster, tiles, thatch and rust for the buildings and toys, from ambientCG (CC0).

  python3 art_src/make_props.py <folder of unpacked 1K-JPG downloads>

Colours are evened out to a middle grey-ish tone, so game/look.gd's own colour does the rest.
"""

import glob
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
KINDS = {"wood": ("Planks023A", 0.55), "stone": ("Bricks108A", 0.6), "plaster": ("Plaster007", 0.5),
         "tiles": ("RoofingTiles013A", 0.5), "thatch": ("ThatchedRoof001A", 0.6), "rust": ("Rust009", 0.25)}


def main():
    for kind, (name, keep) in KINDS.items():
        colour = Image.open(glob.glob(f"{sys.argv[1]}/{name}/*Color.jpg")[0]).convert("RGB").resize((512, 512), Image.LANCZOS)
        lin = (np.asarray(colour) / 255.0) ** 2.2
        grey = lin.mean(2, keepdims=True)
        tone = lin.mean((0, 1)) / lin.mean()
        lin = grey + (lin / tone - grey) * keep
        lin = np.clip(lin / lin.mean() * 0.6, 0, 1)
        Image.fromarray(np.uint8(lin ** (1 / 2.2) * 255)).save(f"{OUT}/prop_{kind}.webp", quality=88)
        facing = Image.open(glob.glob(f"{sys.argv[1]}/{name}/*NormalGL.jpg")[0]).convert("RGB").resize((512, 512), Image.LANCZOS)
        facing.save(f"{OUT}/prop_{kind}_facing.webp", quality=90)


main()
