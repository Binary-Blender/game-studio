"""Packs the pictures from make_trees.py into the sheets game/shaders/far_tree.gdshader reads:
one row for each tree and camera height, eight sides across. Colours are evened out so the
theme decides the green.

  python3 art_src/pack_trees.py <work folder> <downloads> [tree] [desert] [tropic]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

from make_textures import broad, to_linear, to_srgb

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")
SHEETS = {"tree": ["fir_a", "fir_b", "leafy"], "desert": ["quiver_a", "quiver_b", "shrub"], "tropic": ["palm_a", "palm_b", "bush"]}
MIDDLE = {"fir_a": (0.05, 0.088, 0.03), "fir_b": (0.058, 0.1, 0.03), "leafy": (0.15, 0.16, 0.05), "bush": (0.075, 0.125, 0.03)}   # linear


def bleed(rgb, alpha):
    """Carries colour out past the edge of the leaves, so small copies don't go dark."""
    total, seen = rgb * alpha[..., None], alpha.copy()
    for sigma in (1.5, 5, 16, 50):
        weight = np.maximum(broad(alpha, sigma), 1e-5)
        grown = np.stack([broad(rgb[..., i] * alpha, sigma) for i in range(3)], -1) / weight[..., None]
        use = np.clip(weight * 12, 0, 1) * np.clip(1 - seen, 0, 1)
        total += grown * use[..., None]
        seen += use
    return np.clip(total / np.maximum(seen, 1e-4)[..., None], 0, 1)


def tint(lin, mean, want):
    """Leaves take the wanted colour; bark and dead twigs, which are greyer, only its depth."""
    high, low = lin.max(-1), lin.min(-1)
    leaf = np.clip(((high - low) / np.maximum(high, 1e-4) - 0.3) / 0.25, 0, 1)[..., None]
    as_leaf = lin / mean * want
    as_bark = lin * (want.mean() / mean.mean()) * 0.5
    return as_bark + (as_leaf - as_bark) * leaf


def tree_sheets(work, sheet):
    colour, facing, frames = [], [], {}
    for name in SHEETS[sheet]:
        frames[name] = json.load(open(f"{work}/{name}.json"))
        rows = [[np.asarray(Image.open(f"{work}/{name}_colour_{r}_{s}.png"), np.float32) / 255 for s in range(8)] for r in (0, 1)]
        turned = [[np.asarray(Image.open(f"{work}/{name}_facing_{r}_{s}.png"), np.float32) / 255 for s in range(8)] for r in (0, 1)]
        c, f = np.concatenate([np.concatenate(r, 1) for r in rows]), np.concatenate([np.concatenate(r, 1) for r in turned])
        alpha = c[..., 3]
        lin = to_linear(c[..., :3])
        mean = (lin * alpha[..., None]).sum((0, 1)) / alpha.sum()
        if name in MIDDLE:                          # the desert's plants keep their own colours
            lin = tint(lin, mean, np.array(MIDDLE[name]))
        colour.append(np.concatenate([bleed(to_srgb(lin), alpha), alpha[..., None]], -1))
        facing.append(np.concatenate([bleed(f[..., :3], alpha)], -1))
    save = lambda a, n: Image.fromarray((np.clip(np.concatenate(a), 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{n}.webp", quality=90, method=6, exact=True)
    save(colour, sheet + "_colour")
    save(facing, sheet + "_facing")
    for name, f in frames.items():
        print(name, "height %.2f" % f["height"], "frames", [round(x, 3) for x in f["frames"]])


def twigs(source):
    """The close-up needles and their bark, side by side."""
    base = f"{source}/fir_sapling_medium/textures/fir_sapling_medium_"
    rgb = np.asarray(Image.open(base + "twigs_diff_1k.png").convert("RGB"), np.float32) / 255
    alpha = np.asarray(Image.open(base + "twigs_alpha_1k.png").convert("L"), np.float32) / 255
    lin = to_linear(rgb)
    mean = (lin * alpha[..., None]).sum((0, 1)) / alpha.sum()
    lin = tint(lin, mean, np.array(MIDDLE["fir_a"])) * 1.35       # the mesh carries its own shade
    out = np.concatenate([bleed(to_srgb(lin), alpha), alpha[..., None]], -1)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/fir_twigs.webp", quality=92, method=6, exact=True)
    Image.open(base + "branches_diff_1k.png").convert("RGB").resize((512, 512)).save(f"{OUT}/fir_bark.webp", quality=88)


if __name__ == "__main__":
    only = sys.argv[3:] or list(SHEETS)
    for sheet in only:
        tree_sheets(sys.argv[1], sheet)
    if "tree" in only:
        twigs(sys.argv[2])
    if "desert" in only:
        for name, file in (("quiver_a_leaf", "quiver_tree_01/textures/quiver_tree_01_leaf_diff_1k.png"), ("quiver_a_bark", "quiver_tree_01/textures/quiver_tree_01_trunk_diff_1k.png"), ("quiver_b_leaf", "quiver_tree_02/textures/quiver_tree_02_diff_1k.jpg")):
            Image.open(f"{sys.argv[2]}/{file}").convert("RGB").resize((512, 512)).save(f"{OUT}/{name}.webp", quality=90)
