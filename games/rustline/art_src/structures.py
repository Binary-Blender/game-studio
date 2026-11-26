"""Rustline's structures: the headquarters, the factory, salvage yards and ruins, each
rendered from the four sides into art/structures/, plus art/structures/manifest.json for
scripts/board.gd.

    B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'C:\\dev\\game-studio\\games\\rustline\\art_src\\structures.py' [-- kinds...]

With kinds, only those are rendered (the manifest keeps the others).

Same camera as the robots (art_src/robots.py, a tile 256 px wide). A structure stands on
its tile, centred on the origin, inside about 0.85 of the tile. Buildings are in neutral
colours: who holds one is shown by the flag the board draws at the "flag" marker (and,
for a headquarters, the gold star at "star"), since buildings change hands. Turn t
shows the model rotated -90 degrees x t (the board's view turn).
"""

import json
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import kit as K  # noqa: E402
from kit import box, cylinder, mat, marker, rod, sphere  # noqa: E402

K.HALF_TILE_PX = 128
K.PX_PER_UNIT = 2 * K.HALF_TILE_PX / math.sqrt(2)
K.CANVAS = (272, 352)
K.ANCHOR = (136, 256)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "structures")

CONCRETE = "#9a958c"
CONCRETE_DARK = "#77726a"
METAL = "#5a5e66"
LIGHT = "#8d929b"
DARK = "#2a2c30"
RUST = "#8e4f2c"
RUST_LIGHT = "#a8653a"
SAND = "#b89a6a"
OLIVE = "#6b6247"
LAMP = "#ffd25a"


def glow(hex_colour, strength=3.0):
    return mat(hex_colour, 0.4, strength)


def headquarters():
    """A command bunker: a sandbagged concrete base, a tower with a dish and lamps."""
    box((0.74, 0.74, 0.06), (0, 0, 0), mat(CONCRETE_DARK, 0.9), 0.01, name="pad")
    box((0.56, 0.56, 0.2), (0.02, 0, 0.06), mat(CONCRETE, 0.85), 0.02, name="bunker")
    box((0.02, 0.36, 0.04), (0.3, 0, 0.16), glow(LAMP, 1.5), name="slit")
    box((0.1, 0.16, 0.12), (0.33, 0, 0.06), mat(DARK, 0.8), 0.01, name="door")
    # Sandbags around the front corners.
    for i in range(7):
        a = math.radians(-60 + i * 20)
        sphere(0.045, (0.34 * math.cos(a) * 1.0 + 0.02, 0.36 * math.sin(a), 0.05), mat(SAND, 0.95), name="bag")
    box((0.26, 0.26, 0.42), (-0.08, 0.04, 0.26), mat(METAL), 0.015, name="tower")
    box((0.3, 0.3, 0.05), (-0.08, 0.04, 0.68), mat(DARK), 0.01, name="cap")
    box((0.02, 0.2, 0.05), (0.06, 0.04, 0.52), glow("#7fd8ff", 1.0), name="window")
    rod((-0.14, 0.12, 0.73), (-0.14, 0.12, 0.98), 0.008, mat(DARK), name="mast")
    # The dish.
    cylinder(0.075, 0.02, (0.0, -0.04, 0.76), mat(LIGHT, 0.4), name="dish")
    rod((0.0, -0.04, 0.73), (0.0, -0.04, 0.76), 0.012, mat(DARK), name="dish_post")
    sphere(0.018, (-0.14, 0.12, 0.99), glow("#ff4a3a", 4.0), name="beacon")
    marker("flag", (0.12, 0.2, 0.26))
    marker("star", (-0.08, 0.04, 0.45))


def factory():
    """A salvage works: a sawtooth-roofed shed, a big door, a stack and a crane."""
    box((0.8, 0.8, 0.04), (0, 0, 0), mat(CONCRETE_DARK, 0.9), 0.01, name="pad")
    box((0.56, 0.6, 0.26), (-0.04, 0, 0.04), mat(RUST, 0.85), 0.015, name="shed")
    # Sawtooth roof: three slanted strips with glass on their steep faces.
    for i in range(3):
        y = -0.2 + i * 0.2
        obj = box((0.58, 0.2, 0.012), (-0.04, y, 0.32), mat(METAL), 0.004, name="roof")
        obj.rotation_euler = (math.radians(-22), 0, 0)
        box((0.56, 0.012, 0.07), (-0.04, y + 0.1, 0.3), glow("#9fd3ff", 0.6), name="glass")
    box((0.02, 0.32, 0.2), (0.245, 0, 0.04), mat(DARK, 0.7), name="door")
    for z in (0.08, 0.14, 0.2):
        box((0.022, 0.32, 0.008), (0.25, 0, z), mat(METAL), name="slat")
    # Chimney stack with a band.
    cylinder(0.05, 0.62, (-0.24, 0.2, 0.04), mat(METAL), name="stack")
    cylinder(0.056, 0.05, (-0.24, 0.2, 0.52), mat(RUST_LIGHT), name="band")
    # A crane arm over the yard in front.
    rod((0.3, -0.3, 0.04), (0.3, -0.3, 0.46), 0.016, mat(LAMP, 0.6), name="crane_post")
    rod((0.3, -0.3, 0.46), (0.08, -0.3, 0.5), 0.012, mat(LAMP, 0.6), name="crane_arm")
    rod((0.12, -0.3, 0.49), (0.12, -0.3, 0.32), 0.004, mat(DARK), name="cable")
    box((0.05, 0.05, 0.03), (0.12, -0.3, 0.29), mat(DARK), name="hook")
    box((0.12, 0.12, 0.08), (0.18, 0.28, 0.04), mat(OLIVE, 0.9), 0.01, name="crate")
    marker("flag", (0.24, -0.2, 0.04))


def scrap_pile(rng, cx, cy, n, spread, height):
    colours = [RUST, RUST_LIGHT, METAL, OLIVE, DARK, LIGHT]
    for i in range(n):
        x = cx + rng.uniform(-spread, spread)
        y = cy + rng.uniform(-spread, spread)
        d = math.hypot(x - cx, y - cy) / spread
        z = max(0.0, height * (1 - d) * rng.uniform(0.4, 1.0))
        size = (rng.uniform(0.05, 0.14), rng.uniform(0.04, 0.12), rng.uniform(0.03, 0.08))
        obj = box(size, (x, y, z), mat(rng.choice(colours), 0.85), 0.006, name="scrap")
        obj.rotation_euler = (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0, math.pi))


def yard(seed):
    """A salvage yard: heaps of scrap, a wrecked hull, a magnet crane or a drum stack."""
    rng = random.Random(seed)
    box((0.78, 0.78, 0.02), (0, 0, 0), mat(OLIVE, 0.95), 0.005, name="ground")
    scrap_pile(rng, -0.12, 0.1, 22, 0.2, 0.2)
    scrap_pile(rng, 0.18, -0.16, 12, 0.13, 0.12)
    if seed % 2 == 0:
        # A wrecked hull on its side.
        hull = box((0.26, 0.14, 0.1), (0.16, 0.2, 0.02), mat(RUST_LIGHT, 0.9), 0.02, name="hull")
        hull.rotation_euler = (0.4, 0, 0.5)
        rod((-0.28, -0.24, 0.02), (-0.28, -0.24, 0.46), 0.014, mat(METAL), name="pylon")
        rod((-0.28, -0.24, 0.46), (-0.08, -0.18, 0.44), 0.01, mat(METAL), name="boom")
        cylinder(0.05, 0.03, (-0.1, -0.18, 0.3), mat(DARK), name="magnet")
        rod((-0.1, -0.18, 0.33), (-0.1, -0.18, 0.44), 0.003, mat(DARK), name="chain")
    else:
        for i, (x, y) in enumerate([(0.2, 0.18), (0.27, 0.1), (0.13, 0.25)]):
            cylinder(0.045, 0.12, (x, y, 0.02), mat([RUST, METAL, OLIVE][i], 0.8), name="drum")
        cylinder(0.045, 0.12, (0.21, 0.17, 0.14), mat(RUST_LIGHT, 0.8), name="drum")
        box((0.16, 0.1, 0.12), (-0.26, -0.2, 0.02), mat(METAL), 0.01, name="shack")
        box((0.18, 0.12, 0.015), (-0.26, -0.2, 0.14), mat(RUST), name="shack_roof")
    marker("flag", (0.28, -0.3, 0.02))


def ruins(seed):
    """Broken walls of an old building: corners standing to different heights."""
    rng = random.Random(seed)
    colours = [CONCRETE, CONCRETE_DARK, "#8b867d"]
    box((0.7, 0.7, 0.02), (0, 0, 0), mat(CONCRETE_DARK, 0.95), 0.005, name="floor")
    walls = [((-0.28, 0), (0.06, 0.58)), ((0, -0.28), (0.58, 0.06)), ((0.28, 0), (0.06, 0.58)), ((0, 0.28), (0.58, 0.06))]
    keep = rng.sample(range(4), 2 + seed % 2)
    for w in keep:
        (x, y), (sx, sy) = walls[w]
        pieces = 3
        for p in range(pieces):
            t = (p - 1) / pieces
            px = x + (t * sx if sx > sy else 0)
            py = y + (t * sy if sy > sx else 0)
            h = rng.uniform(0.08, 0.42)
            part = (sx / pieces if sx > sy else sx, sy / pieces if sy > sx else sy, h)
            box(part, (px, py, 0.02), mat(rng.choice(colours), 0.9), 0.01, name="wall")
    scrap_pile(rng, rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 10, 0.15, 0.06)
    rod((0.1, -0.2, 0.02), (0.16, -0.12, 0.36), 0.008, mat(RUST), name="rebar")


KINDS = {
    "hq": [headquarters],
    "factory": [factory],
    "yard": [lambda: yard(1), lambda: yard(2)],
    "ruins": [lambda: ruins(3), lambda: ruins(4), lambda: ruins(7)],
}


def render(name):
    entry = K.render_turns(name, OUT)
    entry.pop("smoke", None)
    root = bpy.data.objects["root"]
    for key in ("flag", "star"):
        if key in bpy.data.objects:
            points = []
            for t in range(4):
                root.rotation_euler = (0, 0, -math.pi / 2 * t)
                bpy.context.view_layer.update()
                points.append(list(K._pixel(bpy.data.objects[key].matrix_world.translation)))
            entry[key] = points
    return entry


def main():
    os.makedirs(OUT, exist_ok=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    manifest_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    manifest.update({
        "_comment": "Made by art_src/structures.py. canvas/anchor/half_tile_px place each sprite on its tile (the anchor is the tile top's centre). structures[kind] is a list of designs; files[t] is the view turn t; top[t] is how far above the anchor the highest pixel is; flag[t] and star[t] are where the board draws the owner's flag and the HQ star (px from the anchor).",
        "canvas": list(K.CANVAS), "anchor": list(K.ANCHOR), "half_tile_px": K.HALF_TILE_PX})
    structures = manifest.setdefault("structures", {})
    for kind, builds in KINDS.items():
        if argv and kind not in argv:
            continue
        structures[kind] = []
        for i, build in enumerate(builds):
            K.reset()
            bpy.context.scene.cycles.samples = 32
            build()
            structures[kind].append(render(f"{kind}_{i}"))
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)


main()
