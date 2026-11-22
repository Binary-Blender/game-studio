"""Boomtown's buildings: two designs per zone and stage, each rendered from four sides
into art/buildings/, plus art/buildings/manifest.json for scripts/board.gd.

    B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'C:\\dev\\game-studio\\games\\boomtown\\art_src\\buildings.py' [-- home_1_a shop_3_b ...]

With names, only those are rendered (the manifest keeps the others). Every building
stands on one 1 x 1 tile, centred on the origin; Blender -Y is the board's left wall.
Keep footprints inside about 0.9 x 0.9 so neighbours don't touch.
"""

import json
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import toytown as T  # noqa: E402
from toytown import box, cylinder, gable, marker, sphere, all_windows, mat  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "buildings")
FLOOR = 0.26

GLASS = "#6f9cc7"
LIT = "#ffe39a"
GREEN = "#5fa84f"
LEAF = "#4f9a46"
TRUNK = "#8a5a36"
BRICK = "#b4583f"
DOOR = "#7a4b2e"


def g(c=GLASS):
    return mat(c, 0.15)


def lit():
    return mat(LIT, 0.4, emit=0.6)


def bush(x, y, r=0.065):
    sphere(r, (x, y, r * 0.8), mat(GREEN, 0.9), name="bush")


def tree(x, y, h=0.12, r=0.1):
    cylinder(0.022, h, (x, y, 0), mat(TRUNK))
    sphere(r, (x, y, h + r * 0.7), mat(LEAF, 0.9), name="tree")


def parapet(w, d, z, colour, t=0.03, h=0.05):
    for (sx, sy, x, y) in ((w, t, 0, -d / 2 + t / 2), (w, t, 0, d / 2 - t / 2), (t, d, -w / 2 + t / 2, 0), (t, d, w / 2 - t / 2, 0)):
        box((sx, sy, h), (x, y, z), mat(colour), bevel=0.004, name="parapet")


def awning(x0, x1, y, z, colours, depth=0.11, drop=0.05, stripes=6):
    """A striped awning sloping out from a -y wall."""
    width = (x1 - x0) / stripes
    for i in range(stripes):
        s = box((width, depth, 0.012), (x0 + width * (i + 0.5), y - depth / 2, z), mat(colours[i % 2], 0.7), bevel=0.002, name="awning")
        s.rotation_euler = (math.atan2(drop, depth), 0, 0)


def chimney(x, y, base, h, r=0.045, colour=BRICK, stripes=None):
    if stripes:
        n = len(stripes) * 2
        for i in range(n):
            cylinder(r, h / n, (x, y, base + h / n * i), mat(stripes[i % len(stripes)]), name="chimney")
    else:
        cylinder(r, h, (x, y, base), mat(colour), name="chimney")
    cylinder(r * 1.15, 0.025, (x, y, base + h), mat("#555a62"), name="chimney_cap")
    marker("smoke", (x, y, base + h + 0.03))


# --- homes ---------------------------------------------------------------------------------

def home_1_a():
    w, d, h = 0.5, 0.44, 0.3
    box((w, d, h), (0, 0, 0), mat("#f3e3c3"))
    gable((w + 0.08, d + 0.08, 0.22), (0, 0, h), mat("#c9503c", 0.55), along_x=True)
    box((0.08, 0.02, 0.17), (0, -d / 2 - 0.006, 0), mat(DOOR), bevel=0.003)
    all_windows(w, d, 0.02, 1, h - 0.02, 2, 1, g(), lit())
    box((0.07, 0.07, 0.2), (0.13, 0.09, h), mat(BRICK))
    bush(0.34, -0.3)
    bush(-0.33, -0.28, 0.055)
    bush(-0.3, 0.32)


def home_1_b():
    w, d, h = 0.44, 0.52, 0.28
    box((w, d, h), (0.02, 0.02, 0), mat("#cfe8d5"))
    gable((w + 0.08, d + 0.08, 0.2), (0.02, 0.02, h), mat("#4f6fa8", 0.55), along_x=False)
    box((0.08, 0.02, 0.16), (0.08, -d / 2 + 0.014, 0), mat(DOOR), bevel=0.003)
    all_windows(w, d, 0.02, 1, h - 0.02, 1, 2, g(), lit(), cx=0.02, cy=0.02)
    tree(-0.3, -0.3)
    bush(0.33, -0.32, 0.05)


def home_2_a():
    w, d, h = 0.6, 0.5, 2 * FLOOR
    box((w, d, h), (0, 0.02, 0), mat("#f2c9a0"))
    gable((w + 0.08, d + 0.08, 0.24), (0, 0.02, h), mat("#a8452f", 0.55), along_x=True)
    all_windows(w, d, 0.0, 2, FLOOR, 3, 2, g(), lit(), cy=0.02)
    box((0.22, 0.12, 0.02), (0, -0.29, 0.22), mat("#ffffff"), bevel=0.004)        # porch roof
    for x in (-0.09, 0.09):
        box((0.02, 0.02, 0.22), (x, -0.33, 0), mat("#ffffff"), bevel=0.002)
    box((0.09, 0.02, 0.18), (0, -d / 2 + 0.014, 0), mat(DOOR), bevel=0.003)
    bush(0.36, -0.34, 0.05)


def home_2_b():
    for x, wall, roof in ((-0.17, "#f3e3c3", "#4f8f5a"), (0.17, "#cfe0f2", "#c9503c")):
        box((0.32, 0.5, 0.48), (x, 0, 0), mat(wall))
        gable((0.38, 0.56, 0.2), (x, 0, 0.48), mat(roof, 0.55), along_x=False)
        all_windows(0.32, 0.5, 0.0, 2, 0.24, 1, 2, g(), lit(), cx=x)
        box((0.07, 0.02, 0.16), (x, -0.256, 0), mat(DOOR), bevel=0.003)
    bush(-0.36, -0.36, 0.05)
    bush(0.38, 0.36, 0.05)


def home_3_a():
    w, d, floors = 0.72, 0.56, 5
    h = floors * FLOOR
    box((w, d, h), (0, 0, 0), mat("#f5e7b8"))
    parapet(w, d, h, "#d9c99a")
    all_windows(w, d, 0.0, floors, FLOOR, 4, 3, g(), lit(), frac=0.5)
    for fl in range(1, floors):
        for x in (-0.2, 0.2):
            for side in (-1, 1):
                box((0.16, 0.06, 0.02), (x, side * (d / 2 + 0.03), fl * FLOOR), mat("#ffffff"), bevel=0.003)
                box((0.16, 0.008, 0.06), (x, side * (d / 2 + 0.058), fl * FLOOR), mat("#8a9099"), bevel=0.0)
    for leg in ((-0.05, -0.05), (0.05, -0.05), (-0.05, 0.05), (0.05, 0.05)):
        box((0.015, 0.015, 0.08), (0.18 + leg[0], 0.1 + leg[1], h), mat("#6b5a4a"), bevel=0.0)
    cylinder(0.075, 0.14, (0.18, 0.1, h + 0.08), mat("#9a6b4a"))
    box((0.1, 0.08, 0.06), (-0.2, -0.1, h), mat("#c0c4ca"))


def home_3_b():
    w, d, floors = 0.56, 0.56, 6
    h = floors * FLOOR
    box((w, d, h), (0, 0, 0), mat("#f2c9a0"))
    for cx in (-1, 1):
        for cy in (-1, 1):
            box((0.05, 0.05, h + 0.02), (cx * (w / 2 - 0.02), cy * (d / 2 - 0.02), 0), mat("#c9805a"), bevel=0.004)
    all_windows(w, d, 0.0, floors, FLOOR, 3, 3, g(), lit(), frac=0.5)
    box((w - 0.08, d - 0.08, 0.04), (0, 0, h), mat(GREEN, 0.9))
    for (x, y) in ((-0.12, -0.1), (0.1, 0.12), (0.12, -0.12)):
        sphere(0.05, (x, y, h + 0.07), mat(LEAF, 0.9), name="roof_bush")
    tree(-0.38, 0.34, 0.1, 0.08)


# --- shops ---------------------------------------------------------------------------------

def shop_1_a():
    w, d, h = 0.6, 0.5, 0.34
    box((w, d, h), (0, 0.02, 0), mat("#fbfaf5"))
    parapet(w, d, h, "#4f8fd6", h=0.06)
    all_windows(w, d, 0.02, 1, h - 0.06, 2, 2, g(), lit(), cy=0.02, frac=0.75, height_frac=0.6)
    awning(-w / 2, w / 2, -d / 2 + 0.02, 0.27, ["#e8574a", "#ffffff"])
    box((0.34, 0.03, 0.09), (0, -d / 2 + 0.03, h + 0.06), mat("#4f8fd6", emit=0.2))
    bush(0.38, 0.38, 0.05)


def shop_1_b():
    w, d, h = 0.5, 0.48, 0.3
    box((w, d, h), (0.05, 0.05, 0), mat("#cfe0f2"))
    parapet(w, d, h, "#ffffff", h=0.04)
    all_windows(w, d, 0.02, 1, h - 0.04, 2, 2, g(), lit(), cx=0.05, cy=0.05, frac=0.7, height_frac=0.6)
    awning(-0.2, 0.3, -0.19, 0.24, ["#4f9a46", "#ffffff"], stripes=5)
    for (x, y) in ((-0.3, -0.32), (0.32, -0.34)):
        cylinder(0.035, 0.07, (x, y, 0), mat("#ffffff"))
        cylinder(0.005, 0.16, (x, y, 0.07), mat("#888888"))
        umbrella = sphere(0.09, (x, y, 0.21), mat("#e8574a", 0.6), name="umbrella")
        umbrella.scale = (1, 1, 0.35)


def shop_2_a():
    w, d = 0.76, 0.54
    h = 2 * 0.3
    box((w, d, h), (0, 0, 0), mat("#efe3d2"))
    parapet(w, d, h, "#c96a4a", h=0.05)
    all_windows(w, d, 0.02, 1, 0.26, 3, 2, g(), lit(), frac=0.8, height_frac=0.7)
    all_windows(w, d, 0.32, 1, 0.26, 4, 3, g(), lit())
    awning(-w / 2, w / 2, -d / 2, 0.28, ["#e8574a", "#ffffff"], stripes=8)
    box((0.5, 0.03, 0.11), (0, -d / 2 - 0.01, h + 0.02), mat("#ffc93c", emit=0.15))


def shop_2_b():
    w, d, h = 0.72, 0.6, 0.5
    box((w, d, h), (0, 0, 0), mat("#c96a4a"))
    all_windows(w, d, 0.04, 2, 0.22, 3, 2, g(), lit(), frac=0.6)
    gable((w + 0.04, d + 0.04, 0.18), (0, 0, h), g("#9cc4e4"), along_x=True)
    box((0.36, 0.03, 0.1), (0, -d / 2 - 0.012, 0.3), mat("#ffffff", emit=0.1))
    box((0.16, 0.02, 0.2), (0, -d / 2 - 0.006, 0), mat(DOOR), bevel=0.003)


def shop_3_a():
    w, d, floors = 0.6, 0.6, 8
    fh = 0.27
    h = floors * fh
    box((w, d, h), (0, 0, 0), mat("#d6dde6"))
    all_windows(w, d, 0.0, floors, fh, 3, 3, g("#5b8fc2"), lit(), frac=0.86, height_frac=0.62)
    parapet(w, d, h, "#aab4c0", h=0.06)
    box((0.22, 0.22, 0.12), (0, 0, h), mat("#aab4c0"))
    cylinder(0.008, 0.36, (0.05, 0.05, h + 0.12), mat("#888888"))
    sphere(0.02, (0.05, 0.05, h + 0.49), mat("#ff4a3a", emit=2.0), name="beacon")


def shop_3_b():
    w, d, floors = 0.82, 0.66, 4
    h = floors * FLOOR
    box((w, d, h), (0, 0, 0), mat("#f7f1e3"))
    for fl in range(1, floors):
        box((w + 0.02, d + 0.02, 0.02), (0, 0, fl * FLOOR - 0.01), mat("#c9a46a"), bevel=0.003)
    all_windows(w, d, 0.0, floors, FLOOR, 4, 3, g(), lit(), frac=0.7, height_frac=0.55)
    parapet(w, d, h, "#c9a46a", h=0.05)
    box((0.5, 0.05, 0.15), (0, -0.1, h + 0.02), mat("#e8574a", emit=0.25))
    box((0.3, 0.14, 0.02), (0, -d / 2 - 0.07, 0.22), mat("#4f8fd6"), bevel=0.004)


# --- factories -----------------------------------------------------------------------------

def factory_1_a():
    w, d, h = 0.76, 0.6, 0.3
    box((w, d, h), (0, 0, 0), mat("#dcc79f"))
    for i in range(3):
        gable((w / 3, d + 0.04, 0.14), (-w / 3 + i * w / 3, 0, h), mat("#8c9097", 0.5), along_x=False)
    all_windows(w, d, 0.04, 1, 0.2, 3, 2, g(), lit())
    box((0.16, 0.02, 0.2), (0.2, -d / 2 - 0.006, 0), mat("#7d8590"), bevel=0.003)
    chimney(-0.26, 0.2, h, 0.32)


def factory_1_b():
    w, d, h = 0.8, 0.6, 0.3
    box((w, d, h), (0, 0, 0), mat("#c7c2b8"))
    gable((w + 0.04, d + 0.04, 0.1), (0, 0, h), mat("#7f9a8c", 0.5), along_x=True)
    box((0.26, 0.02, 0.22), (-0.1, -d / 2 - 0.006, 0), mat("#e0b13a"), bevel=0.003)
    all_windows(w, d, 0.12, 1, 0.12, 4, 3, g(), lit(), frac=0.6)
    cylinder(0.04, 0.24, (0.25, 0.15, h), mat("#9aa0a8"))
    marker("smoke", (0.25, 0.15, h + 0.27))


def factory_2_a():
    w, d, h = 0.78, 0.62, 0.42
    box((w, d, h), (0, 0.02, 0), mat("#c96a4a"))
    gable((w + 0.04, d + 0.04, 0.16), (0, 0.02, h), mat("#8c9097", 0.5), along_x=True)
    all_windows(w, d, 0.06, 1, 0.3, 4, 3, g(), lit())
    chimney(-0.24, 0.22, h, 0.62, 0.05)
    chimney(0.02, 0.22, h, 0.62, 0.05)
    cylinder(0.09, 0.3, (0.38, -0.34, 0), mat("#e8e8e8"))


def factory_2_b():
    w, d, h = 0.8, 0.6, 0.4
    box((w, d, h), (0, 0, 0), mat("#dcc79f"))
    for i in range(4):
        gable((w / 4, d + 0.04, 0.14), (-w * 3 / 8 + i * w / 4, 0, h), mat("#8c9097", 0.5), along_x=False)
    all_windows(w, d, 0.06, 1, 0.26, 4, 3, g(), lit())
    box((0.3, 0.12, 0.12), (0.2, -d / 2 - 0.06, 0), mat("#9aa0a8"))
    chimney(-0.3, 0.2, 0.0, 1.0, 0.06)


def factory_3_a():
    w, d, h = 0.6, 0.66, 0.55
    box((w, d, h), (-0.12, 0, 0), mat("#c7c2b8"))
    gable((w + 0.04, d + 0.04, 0.14), (-0.12, 0, h), mat("#7f8a96", 0.5), along_x=False)
    all_windows(w, d, 0.08, 2, 0.22, 3, 3, g(), lit(), cx=-0.12)
    for y in (-0.22, 0.12):
        cylinder(0.11, 0.9, (0.3, y, 0), mat("#eeeeee"))
        dome = sphere(0.11, (0.3, y, 0.9), mat("#d6d6d6"), name="dome")
        dome.scale = (1, 1, 0.5)
    chimney(-0.3, 0.24, h, 0.9, 0.06, stripes=["#e8574a", "#ffffff"])


def factory_3_b():
    box((0.32, 0.3, 0.36), (-0.25, -0.22, 0), mat("#dcc79f"))
    all_windows(0.32, 0.3, 0.06, 1, 0.24, 2, 2, g(), lit(), cx=-0.25, cy=-0.22)
    for (x, y, r, hh) in ((0.2, -0.22, 0.14, 0.5), (0.22, 0.2, 0.12, 0.42), (-0.18, 0.22, 0.1, 0.36)):
        cylinder(r, hh, (x, y, 0), mat("#f1f1f1"))
        cylinder(r * 1.02, 0.03, (x, y, hh * 0.6), mat("#e0b13a"))
    box((0.6, 0.03, 0.03), (0.02, 0.0, 0.3), mat("#9aa0a8"), bevel=0.004)
    box((0.03, 0.44, 0.03), (0.2, 0.0, 0.34), mat("#9aa0a8"), bevel=0.004)
    chimney(-0.38, 0.0, 0.0, 1.1, 0.055, stripes=["#e8574a", "#ffffff"])


# --- structures (power plants and parks: one stage) ------------------------------------------

def power_1_a():
    box((0.52, 0.44, 0.38), (0.08, -0.04, 0), mat("#c96a4a"))
    gable((0.56, 0.48, 0.12), (0.08, -0.04, 0.38), mat("#6b6f75", 0.5), along_x=True)
    all_windows(0.52, 0.44, 0.08, 1, 0.24, 3, 2, g(), lit(), cx=0.08, cy=-0.04)
    chimney(-0.3, 0.28, 0.0, 1.05, 0.065, stripes=["#e8574a", "#ffffff"])
    for x in (0.28, 0.38):
        box((0.07, 0.07, 0.1), (x, 0.32, 0), mat("#9aa0a8"))
    for x in (-0.36, -0.2):   # a little pylon pair
        box((0.02, 0.02, 0.32), (x, -0.36, 0), mat("#6b6f75"), bevel=0.0)
        box((0.12, 0.015, 0.015), (x, -0.36, 0.3), mat("#6b6f75"), bevel=0.0)


def _cooling_tower(x, y, h=0.62, base=0.16, waist=0.11):
    rings = 8
    for i in range(rings):
        f = i / (rings - 1)
        r = waist + (base - waist) * (2 * f - 1) ** 2 * (1.0 if f < 0.5 else 0.6)
        cylinder(r, h / rings, (x, y, h / rings * i), mat("#e9e6df", 0.8), segments=24, name="tower")
    marker("smoke", (x, y, h + 0.04))


def power_1_b():
    _cooling_tower(-0.2, 0.18)
    _cooling_tower(0.2, 0.22, h=0.54, base=0.14, waist=0.1)
    box((0.34, 0.24, 0.22), (0.1, -0.24, 0), mat("#cfd3d8"))
    all_windows(0.34, 0.24, 0.05, 1, 0.14, 2, 1, g(), lit(), cx=0.1, cy=-0.24)
    box((0.1, 0.1, 0.12), (-0.28, -0.28, 0), mat("#e0b13a"))


def _plinth(colour="#6fbf5a"):
    box((0.9, 0.9, 0.025), (0, 0, 0), mat(colour, 0.95), bevel=0.006)


def park_1_a():
    _plinth()
    path = box((0.16, 0.92, 0.008), (0.05, 0, 0.025), mat("#e6d3a8", 0.9), bevel=0.0)
    path.rotation_euler = (0, 0, 0.5)
    tree(-0.25, -0.22, 0.12, 0.12)
    tree(0.28, 0.2, 0.14, 0.11)
    tree(-0.22, 0.28, 0.1, 0.09)
    box((0.14, 0.04, 0.04), (0.25, -0.25, 0.025), mat("#8a5a36"), bevel=0.004)   # a bench
    for (x, y, c) in ((-0.32, 0.02, "#e8574a"), (-0.28, 0.06, "#ffc93c"), (-0.35, 0.08, "#f2a0c8")):
        sphere(0.03, (x, y, 0.05), mat(c, 0.8), name="flower")


def park_1_b():
    _plinth()
    pond = cylinder(0.22, 0.012, (0.05, 0.02, 0.026), mat("#4fa3d9", 0.1), segments=28)
    pond.scale = (1.25, 1.0, 1.0)
    cylinder(0.035, 0.06, (0.05, 0.02, 0.026), mat("#ffffff"))
    sphere(0.025, (0.05, 0.02, 0.1), mat("#bfe3f5", 0.1), name="spray")
    tree(-0.3, -0.3, 0.12, 0.1)
    tree(0.32, 0.3, 0.1, 0.09)
    bush(-0.32, 0.3, 0.06)
    bush(0.3, -0.32, 0.06)


DESIGNS = {name: fn for name, fn in globals().items() if name.split("_")[0] in ("home", "shop", "factory", "power", "park") and callable(fn)}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [n for n in names if n in DESIGNS] or sorted(DESIGNS)
    os.makedirs(OUT, exist_ok=True)
    manifest_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    manifest.update({"_comment": "Made by art_src/buildings.py. canvas/anchor/half_tile_px place each sprite on the board; sprites[zone][stage] lists the designs, each with one file per turn, the drawn top (px above the anchor) and smoke points (px from the anchor) per turn.",
                     "canvas": list(T.CANVAS), "anchor": list(T.ANCHOR), "half_tile_px": T.HALF_TILE_PX})
    sprites = manifest.setdefault("sprites", {})
    T.reset()
    for name in names:
        zone, stage, variant = name.split("_")
        T.clear_models()
        DESIGNS[name]()
        entry = T.render_turns(name, OUT)
        entry["name"] = name
        designs = sprites.setdefault(zone, {}).setdefault(stage, [])
        designs[:] = [e for e in designs if e["name"] != name] + [entry]
        designs.sort(key=lambda e: e["name"])
        print(f"BUILT {name}: top {entry['top']}, smoke points {len(entry['smoke'][0])}")
    with open(manifest_path, "w", newline="\n") as f:
        json.dump(manifest, f, indent=1)
        f.write("\n")


main()
