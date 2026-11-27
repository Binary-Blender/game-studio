"""Rustline's structures: the headquarters, the factory, salvage yards and ruins (and the
city's ruined blocks and scrapped car lots, "ruins_city" and "yard_city", and the
Boneyard's snow-heaped war machine wrecks and snowed-in scrapyards, "ruins_frost" and
"yard_frost"), each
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


STAINED = "#6f675c"
WALL = ["#8a857c", "#7b766e", "#6f685e"]
SOOT = "#45413c"
ASPHALT = "#3e3f43"
# Faded car and sign paint (no teal or bright red-orange: those are the sides).
PAINT = ["#a07a42", "#7a6f5e", "#6f7550", "#b8b09c", "#77797c"]


def concrete_chunks(rng, cx, cy, n, spread, height):
    """A heap of broken concrete: grey slabs and blocks at angles, a few with rebar."""
    colours = WALL + [STAINED, "#99938a"]
    for i in range(n):
        x = cx + rng.uniform(-spread, spread)
        y = cy + rng.uniform(-spread, spread)
        d = min(1.0, math.hypot(x - cx, y - cy) / spread)
        z = max(0.0, height * (1 - d) * rng.uniform(0.3, 1.0))
        size = (rng.uniform(0.05, 0.13), rng.uniform(0.04, 0.11), rng.uniform(0.025, 0.07))
        obj = box(size, (0, 0, 0), mat(rng.choice(colours), 0.92), 0.008, name="chunk")
        obj.location = (x, y, z)
        obj.rotation_euler = (rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(0, math.pi))
        if i % 5 == 0:
            rod((x, y, z + 0.02), (x + rng.uniform(-0.05, 0.05), y + rng.uniform(-0.05, 0.05), z + rng.uniform(0.05, 0.1)), 0.0035, mat(RUST, 0.8), name="rebar")


def rebar(x, y, z, n, rng, up=0.08):
    for i in range(n):
        dx, dy = rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02)
        rod((x + dx, y + dy, z - 0.01), (x + dx * 2 + rng.uniform(-0.025, 0.025), y + dy * 2 + rng.uniform(-0.025, 0.025), z + rng.uniform(0.4, 1.0) * up), 0.0035, mat(RUST, 0.8), name="rebar")


def column(x, y, z, h, broken, rng):
    """A concrete column; a broken one ends in a jagged stub, sometimes with rebar."""
    box((0.065, 0.065, h), (x, y, z), mat(rng.choice(WALL), 0.9), 0.006, name="column")
    if broken:
        cap = box((0.05, 0.04, 0.03), (0, 0, 0), mat(rng.choice(WALL), 0.9), 0.006, name="stub")
        cap.location = (x + 0.008, y - 0.006, z + h - 0.01)
        cap.rotation_euler = (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0)
        if rng.random() < 0.5:
            rebar(x, y, z + h, 2, rng)


def facade(x0, y0, x1, y1, z, storey, windows, rng):
    """One storey of an outer wall from (x0, y0) to (x1, y1): sill, piers between window
    holes and a lintel; the holes are blown out, the wall stained with soot and rust."""
    length = math.hypot(x1 - x0, y1 - y0)
    along_x = abs(x1 - x0) > abs(y1 - y0)
    t = 0.05
    colour = mat(rng.choice(WALL), 0.9)

    def piece(a, b, z0, h, m=colour, thick=t, out=0.0):
        mx = x0 + (x1 - x0) * (a + b) / 2
        my = y0 + (y1 - y0) * (a + b) / 2
        w = (b - a) * length
        size = (w, thick, h) if along_x else (thick, w, h)
        nx, ny = (0, out) if along_x else (out, 0)
        return box(size, (mx + nx, my + ny, z0), m, 0.005, name="wall")

    piece(0, 1, z, storey * 0.35)                              # sill
    piece(0, 1, z + storey * 0.78, storey * 0.22)              # lintel
    for i in range(windows + 1):                               # piers
        a = i / windows - 0.12 if i else 0
        b = i / windows + 0.12 if i < windows else 1
        piece(max(0, a), min(1, b), z + storey * 0.35, storey * 0.43)
    # Soot above a window, rust bleeding down below one (both faces).
    f = (rng.randrange(windows) + 0.5) / windows
    for s in (-1, 1):
        piece(f - 0.1, f + 0.1, z + storey * 0.78, storey * 0.2, mat(SOOT, 0.95), 0.004, s * (t / 2 + 0.002))
        g = (rng.randrange(windows) + 0.5) / windows
        piece(g - 0.025, g + 0.025, z - storey * 0.1, storey * 0.42, mat("#6a3f26", 0.95), 0.004, s * (t / 2 + 0.002))


def ruins_city(seed):
    """A ruined city block: the concrete shell of a building two or three storeys high.
    The outer walls stand on two sides with their windows blown out, the floors are
    broken off part way (the top one hanging), the front columns are stumps, and the
    rubble spills out of the front with a fallen shop sign in it."""
    rng = random.Random(seed)
    storey = 0.2
    box((0.8, 0.8, 0.025), (0, 0, 0), mat("#5f5a53", 0.95), 0.005, name="floor")
    e = 0.3   # the frame's half-size
    floors = 3 if seed % 3 != 1 else 2
    flip = seed % 2   # which back corner stands
    # The two walled sides meet at the back corner, which stands tallest.
    walled = [(-e, -e, -e, e), (-e, e, e, e)] if flip == 0 else [(-e, -e, e, -e), (-e, -e, -e, e)]
    for i, (x0, y0, x1, y1) in enumerate(walled):
        standing = floors if i == 0 else floors - 1
        for f in range(standing):
            if f == standing - 1:
                # The top storey broken off part way along.
                cut = rng.uniform(0.4, 0.7)
                facade(x0, y0, x0 + (x1 - x0) * cut, y0 + (y1 - y0) * cut, 0.025 + f * storey, storey, 1, rng)
            else:
                facade(x0, y0, x1, y1, 0.025 + f * storey, storey, 2, rng)
    # Columns: full height at the back, broken stumps in front.
    for x in (-e, 0, e):
        for y in (-e, 0, e):
            if x == 0 and y == 0:
                continue
            back = (x == -e or y == (e if flip == 0 else -e))
            if back:
                h = floors * storey * rng.uniform(0.7, 1.0)
            else:
                h = rng.uniform(0.25, 1.3) * storey
            column(x, y, 0.025, h, True, rng)
    # The floors: the first mostly whole, the next broken off short with one piece hanging.
    for f in range(1, floors):
        z = 0.025 + f * storey - 0.035
        keep = rng.uniform(0.6, 0.8) if f == 1 else rng.uniform(0.35, 0.5)
        span = 2 * e + 0.06
        if flip == 0:
            # Anchored on the x = -e wall, broken off toward +x, in two strips.
            for part, (ya, yb) in enumerate(((-e - 0.03, rng.uniform(-0.05, 0.1)), (None, e + 0.03))):
                if ya is None:
                    ya = prev
                k = keep * (1.0 if part else rng.uniform(0.7, 1.0))
                prev = yb
                box((span * k, yb - ya, 0.035), (-e - 0.03 + span * k / 2, (ya + yb) / 2, z), mat(rng.choice(WALL[:2]), 0.9), 0.006, name="slab")
                rebar(-e - 0.03 + span * k, (ya + yb) / 2, z + 0.02, 2, rng, 0.05)
            hang_at, hang_rot = (-e - 0.03 + span * keep + 0.08, 0.05), (0, math.radians(38), 0)
        else:
            for part, (xa, xb) in enumerate(((-e - 0.03, rng.uniform(-0.05, 0.1)), (None, e + 0.03))):
                if xa is None:
                    xa = prev
                k = keep * (1.0 if part else rng.uniform(0.7, 1.0))
                prev = xb
                box((xb - xa, span * k, 0.035), ((xa + xb) / 2, -e - 0.03 + span * k / 2, z), mat(rng.choice(WALL[:2]), 0.9), 0.006, name="slab")
                rebar((xa + xb) / 2, -e - 0.03 + span * k, z + 0.02, 2, rng, 0.05)
            hang_at, hang_rot = (0.05, -e - 0.03 + span * keep + 0.08), (math.radians(-38), 0, 0)
        if f == floors - 1:
            # The piece that broke off, hanging down from the edge.
            piece = box((0.18, 0.24, 0.03) if flip == 0 else (0.24, 0.18, 0.03), (0, 0, 0), mat(STAINED, 0.9), 0.006, name="hanging_slab")
            piece.location = (hang_at[0], hang_at[1], z - 0.1)
            piece.rotation_euler = hang_rot
    # The rubble spilling out of the front, with a slab come down on it.
    front = (0.16, 0.14)
    concrete_chunks(rng, front[0], front[1], 22, 0.22, 0.13)
    concrete_chunks(rng, -0.1, 0.0, 8, 0.14, 0.05)
    fallen = box((0.28, 0.24, 0.035), (0, 0, 0), mat(STAINED, 0.9), 0.006, name="fallen_slab")
    fallen.location = (front[0] + 0.02, front[1] - 0.02, 0.05)
    fallen.rotation_euler = (rng.uniform(0.25, 0.45), rng.uniform(-0.45, -0.25), rng.uniform(0, 0.6))
    if seed != 6:
        # The fallen sign: a painted board with a faded stripe, leaning in the rubble.
        paint = rng.choice(PAINT[:4])
        sign = box((0.04, 0.3, 0.1), (0, 0, 0), mat(paint, 0.85), 0.006, name="sign")
        stripe = box((0.006, 0.27, 0.024), (0.022, 0, 0.038), mat("#d8cfb5", 0.9), 0.0, name="sign_stripe")
        stripe.parent = sign
        for y in (-0.09, 0.0, 0.09):
            letter = box((0.006, 0.035, 0.024), (0.022, y, 0.072), mat(DARK, 0.9), 0.0, name="sign_letter")
            letter.parent = sign
        sign.location = (0.3, rng.choice([-0.2, 0.18]) if flip == 0 else -0.2, 0.03)
        sign.rotation_euler = (math.radians(rng.uniform(-10, 10)), math.radians(-55), math.radians(rng.uniform(-25, 25)))
    else:
        # A street lamp, bent over.
        rod((0.3, -0.3, 0.02), (0.3, -0.3, 0.32), 0.009, mat(METAL), name="lamp_post")
        rod((0.3, -0.3, 0.32), (0.4, -0.22, 0.29), 0.008, mat(METAL), name="lamp_arm")
        box((0.06, 0.04, 0.02), (0.4, -0.22, 0.27), mat(DARK), 0.004, name="lamp_head")


def car(x, y, turn, paint, rng, on=0.02, wheels=True, crushed=False):
    """A scrapped car: a body, a cabin with its glass gone, rust, maybe its wheels. A
    crushed one's cabin is flattened."""
    parts = []
    body = mat(paint, 0.9)
    parts.append(box((0.24, 0.12, 0.05), (0, 0, 0.03), body, 0.015, name="car_body"))
    cabin_h = 0.022 if crushed else 0.045
    parts.append(box((0.12, 0.11, cabin_h), (-0.02, 0, 0.08), body, 0.012, name="car_cabin"))
    if not crushed:
        parts.append(box((0.004, 0.09, 0.03), (0.041, 0, 0.088), mat(DARK, 0.6), 0.0, name="car_window"))
        parts.append(box((0.004, 0.09, 0.03), (-0.081, 0, 0.088), mat(DARK, 0.6), 0.0, name="car_window"))
    for side in (-1, 1):
        if not crushed:
            parts.append(box((0.08, 0.004, 0.028), (-0.02, side * 0.056, 0.088), mat(DARK, 0.6), 0.0, name="car_window"))
        parts.append(box((rng.uniform(0.05, 0.12), 0.004, 0.035), (rng.uniform(-0.07, 0.07), side * 0.061, 0.035), mat(rng.choice([RUST, "#6e3b22"]), 0.95), 0.0, name="rust"))
    # Rust on the bonnet and roof.
    parts.append(box((0.06, 0.07, 0.004), (0.08, rng.uniform(-0.02, 0.02), 0.08), mat(RUST, 0.95), 0.0, name="rust"))
    parts.append(box((0.05, 0.05, 0.004), (-0.03, rng.uniform(-0.02, 0.02), 0.08 + cabin_h), mat("#6e3b22", 0.95), 0.0, name="rust"))
    if wheels:
        for wx in (-0.075, 0.075):
            for wy in (-0.055, 0.055):
                if rng.random() < 0.8:
                    parts.append(rod((wx, wy - 0.015, 0.03), (wx, wy + 0.015, 0.03), 0.03, mat(DARK, 0.9), name="wheel"))
    pivot = bpy.data.objects.new("car", None)
    bpy.context.scene.collection.objects.link(pivot)
    for p in parts:
        p.parent = pivot
    pivot.location = (x, y, on - (0.0 if wheels else 0.02))
    pivot.rotation_euler = (0, 0, turn)
    return pivot


def yard_city(seed):
    """A scrapped car lot: cracked asphalt with faded bays, rusted wrecks in a row, crushed
    ones stacked, a heap of scrap, and a magnet crane or a broken fence."""
    rng = random.Random(seed)
    box((0.78, 0.78, 0.02), (0, 0, 0), mat(ASPHALT, 0.95), 0.005, name="ground")
    for i in range(4):
        box((0.006, 0.18, 0.002), (-0.3 + i * 0.16, -0.22, 0.02), mat("#9d978a", 0.9), 0.0, name="bay_line")
    paints = rng.sample(PAINT, 4)
    car(-0.22, -0.2, math.pi / 2 + rng.uniform(-0.15, 0.15), paints[0], rng)
    car(-0.06, -0.2, math.pi / 2 + rng.uniform(-0.25, 0.25), paints[1], rng, wheels=False)
    # A stack of crushed cars.
    turn = rng.uniform(-0.3, 0.3)
    for level in range(3):
        stacked = car(0.15, 0.13, turn + rng.uniform(-0.15, 0.15), paints[(level + 2) % 4], rng, on=0.02 + level * 0.075, wheels=False, crushed=True)
        stacked.rotation_euler = (rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), stacked.rotation_euler[2])
    scrap_pile(rng, -0.2, 0.18, 14, 0.13, 0.1)
    if seed % 2 == 0:
        # A broken chain-link fence along one edge: posts and a sagging top rail.
        for i in range(4):
            px = -0.34 + i * 0.2
            h = 0.2 if i != 2 else 0.12
            rod((px, 0.36, 0.02), (px + (0.03 if i == 2 else 0), 0.36, 0.02 + h), 0.006, mat(LIGHT, 0.5), name="post")
        rod((-0.34, 0.36, 0.2), (-0.14, 0.36, 0.19), 0.004, mat(LIGHT, 0.5), name="rail")
        rod((0.06, 0.36, 0.2), (0.26, 0.36, 0.2), 0.004, mat(LIGHT, 0.5), name="rail")
    else:
        rod((-0.3, 0.32, 0.02), (-0.3, 0.32, 0.5), 0.014, mat(METAL), name="pylon")
        rod((-0.3, 0.32, 0.5), (-0.08, 0.2, 0.46), 0.01, mat(METAL), name="boom")
        rod((-0.1, 0.21, 0.32), (-0.1, 0.21, 0.46), 0.003, mat(DARK), name="chain")
        cylinder(0.05, 0.03, (-0.1, 0.21, 0.29), mat(DARK), name="magnet")
    marker("flag", (0.3, -0.3, 0.02))


SNOW = "#eaf0f5"
SNOW_SHADE = "#d3dde6"
ICE_BLUE = "#a9c7da"
# Dead war-machine steel, gone dull and dark under the frost (no teal or red-orange).
DEAD = "#5d6269"
DEAD_DARK = "#34383e"
DEAD_RUST = "#7a4a2f"
CRANE = "#a8924e"


def slab(size, at, rot, material, bevel=0.008, name="part"):
    """A box of `size` (its base centre at the origin) moved to `at` and turned by `rot`."""
    obj = box(size, (0, 0, 0), material, bevel, name=name)
    obj.location = at
    obj.rotation_euler = rot
    return obj


def cap(parent, size, z, rng, name="snow_cap"):
    """Snow lying on a part's top face (`size` x, y; the face at local height z)."""
    snow = box((size[0] * rng.uniform(0.75, 0.95), size[1] * rng.uniform(0.8, 0.98), 0.022), (rng.uniform(-0.03, 0.03), 0, z), mat(SNOW, 0.85), 0.01, name=name)
    snow.parent = parent
    return snow


def drift(at, r, squash, name="drift"):
    """A heap of snow: a squashed ball, mostly buried."""
    obj = sphere(r, at, mat(SNOW, 0.85), name=name)
    obj.scale = squash
    return obj


def snowfield(rng, n=5):
    """The tile under snow: a pale pad with a few low drifts."""
    box((0.8, 0.8, 0.02), (0, 0, 0), mat(SNOW_SHADE, 0.9), 0.006, name="snow_pad")
    for i in range(n):
        x, y = rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)
        drift((x, y, 0.0), rng.uniform(0.07, 0.12), (1.0, rng.uniform(0.6, 1.0), 0.35))


def icicles(a, b, n, rng, length=0.05):
    """Icicles hanging from an edge from a to b."""
    for i in range(n):
        t = (i + 0.5) / n
        x, y, z = (a[k] + (b[k] - a[k]) * t for k in range(3))
        bpy.ops.mesh.primitive_cone_add(radius1=0.008, radius2=0.0, depth=length * rng.uniform(0.6, 1.2), location=(x, y, z - length * 0.45), vertices=8)
        obj = bpy.context.active_object
        obj.name = "icicle"
        obj.rotation_euler = (math.pi, 0, 0)
        obj.data.materials.append(mat(ICE_BLUE, 0.15))


def frost_scrap(rng, cx, cy, n, spread, height):
    """Scattered plates and parts in the snow, some capped with it."""
    colours = [DEAD, DEAD_DARK, DEAD_RUST, METAL, OLIVE]
    for i in range(n):
        x, y = cx + rng.uniform(-spread, spread), cy + rng.uniform(-spread, spread)
        d = min(1.0, math.hypot(x - cx, y - cy) / spread)
        z = max(0.0, height * (1 - d) * rng.uniform(0.3, 1.0))
        size = (rng.uniform(0.05, 0.12), rng.uniform(0.04, 0.1), rng.uniform(0.02, 0.05))
        part = slab(size, (x, y, z), (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0, math.pi)), mat(rng.choice(colours), 0.8), 0.006, name="scrap")
        if i % 3 == 0:
            cap(part, size, size[2], rng)


def group(build, at, rot, scale=1.0):
    """Builds a part around the origin, then moves, turns and scales it as one (a hand, a
    shell)."""
    before = set(bpy.data.objects)
    build()
    pivot = bpy.data.objects.new("pivot", None)
    bpy.context.scene.collection.objects.link(pivot)
    for obj in set(bpy.data.objects) - before:
        if obj.parent is None and obj is not pivot:
            obj.parent = pivot
    pivot.location = at
    pivot.rotation_euler = rot
    pivot.scale = (scale, scale, scale)
    return pivot


def wreck_walker(rng):
    """A toppled walker: a war machine's torso fallen on its side, its head rolled off, one
    leg still raised and hung with icicles, snow heaped against it."""
    snowfield(rng, 3)
    torso = slab((0.36, 0.24, 0.2), (-0.04, 0.06, 0.0), (0.35, 0.12, 0.55), mat(DEAD, 0.75), name="torso")
    cap(torso, (0.36, 0.24), 0.2, rng)
    plate = box((0.006, 0.16, 0.12), (0.181, 0, 0.04), mat(DEAD_RUST, 0.95), 0.0, name="rust")
    plate.parent = torso
    vent = box((0.2, 0.006, 0.05), (0, -0.121, 0.12), mat(DEAD_DARK, 0.7), 0.0, name="vent")
    vent.parent = torso
    # The head, rolled away, its visor dark.
    head = slab((0.13, 0.12, 0.1), (0.22, -0.18, 0.0), (0.2, -0.3, 1.1), mat(DEAD_DARK, 0.7), name="head")
    visor = box((0.006, 0.09, 0.02), (0.066, 0, 0.06), mat("#1b1d21", 0.4), 0.0, name="visor")
    visor.parent = head
    cap(head, (0.13, 0.12), 0.1, rng)
    # One leg along the ground, one raised in the air.
    rod((-0.12, 0.18, 0.08), (-0.3, 0.28, 0.05), 0.035, mat(DEAD), name="thigh")
    rod((-0.3, 0.28, 0.05), (-0.34, 0.08, 0.04), 0.03, mat(DEAD), name="shin")
    sphere(0.045, (-0.3, 0.28, 0.05), mat(DEAD_DARK), name="knee")
    hip, knee, ankle = (-0.18, -0.04, 0.16), (-0.26, -0.18, 0.4), (-0.36, -0.3, 0.34)
    rod(hip, knee, 0.034, mat(DEAD), name="thigh")
    rod(knee, ankle, 0.03, mat(DEAD), name="shin")
    sphere(0.045, knee, mat(DEAD_DARK), name="knee")
    foot = slab((0.14, 0.09, 0.04), ankle, (0.5, -0.9, 0.7), mat(DEAD_DARK, 0.7), name="foot")
    cap(foot, (0.14, 0.09), 0.04, rng)
    drift((knee[0], knee[1], knee[2] + 0.035), 0.04, (1.0, 1.0, 0.45))
    icicles((knee[0] - 0.03, knee[1] - 0.03, knee[2] - 0.03), (ankle[0] + 0.02, ankle[1] + 0.02, ankle[2] - 0.03), 4, rng)
    # An arm flung out, its fist half buried.
    rod((0.05, 0.2, 0.1), (0.22, 0.3, 0.04), 0.03, mat(DEAD), name="arm")
    slab((0.1, 0.1, 0.08), (0.25, 0.3, -0.02), (0.2, 0.2, 0.4), mat(DEAD_DARK, 0.7), name="fist")
    # Snow drifted up against it, deepest on the windward side.
    drift((0.0, 0.2, 0.0), 0.16, (1.4, 0.7, 0.45))
    drift((-0.2, 0.1, 0.0), 0.13, (1.0, 1.1, 0.5))
    drift((0.18, -0.02, 0.0), 0.1, (1.0, 0.8, 0.45))
    frost_scrap(rng, 0.2, -0.25, 5, 0.1, 0.02)


def wreck_tank(rng):
    """A tank hulk sunk in the snow: tracks, a hull with its turret knocked askew and its
    gun drooping to the ground, a hatch thrown open."""
    snowfield(rng, 3)
    hull_rot = (0.0, 0.08, 0.45)

    def tank():
        hull = box((0.5, 0.26, 0.12), (0, 0, 0.04), mat(DEAD, 0.75), 0.015, name="hull")
        cap(hull, (0.44, 0.24), 0.16, rng)
        box((0.12, 0.27, 0.07), (0.25, 0, 0.04), mat(DEAD_DARK, 0.7), 0.012, name="glacis")
        for y in (-0.165, 0.165):
            box((0.54, 0.08, 0.1), (0, y, 0.0), mat(DEAD_DARK, 0.9), 0.025, name="tread")
            for x in (-0.18, -0.06, 0.06, 0.18):
                rod((x, y - 0.045, 0.05), (x, y + 0.045, 0.05), 0.035, mat(METAL, 0.6), name="wheel")
        box((0.006, 0.12, 0.06), (0.251, 0.05, 0.08), mat(DEAD_RUST, 0.95), 0.0, name="rust")
        box((0.18, 0.006, 0.05), (-0.08, 0.131, 0.08), mat(DEAD_RUST, 0.95), 0.0, name="rust")
        turret = slab((0.24, 0.2, 0.1), (-0.04, 0.0, 0.16), (0.12, 0.0, 0.7), mat(DEAD, 0.75), name="turret")
        cap(turret, (0.24, 0.2), 0.1, rng)
        hatch = box((0.07, 0.07, 0.012), (0.0, 0.0, 0.0), mat(DEAD_DARK, 0.7), 0.004, name="hatch")
        hatch.parent = turret
        hatch.location = (-0.06, 0.08, 0.1)
        hatch.rotation_euler = (-1.2, 0, 0)
        gun = rod((0.08, 0.0, 0.0), (0.4, 0.0, 0.0), 0.022, mat(DEAD_DARK, 0.6), name="gun")
        gun.parent = turret
        gun.location = (0.0, 0.0, 0.05)
        gun.rotation_euler = (0.0, 0.42, 0.0)
    group(tank, (0.0, -0.02, 0.0), hull_rot)
    drift((-0.05, 0.22, 0.0), 0.16, (1.6, 0.7, 0.5))
    drift((-0.25, 0.05, 0.0), 0.12, (0.9, 1.3, 0.55))
    drift((0.22, -0.12, 0.0), 0.08, (1.2, 1.0, 0.4))
    frost_scrap(rng, 0.22, 0.24, 4, 0.08, 0.02)


def giant_hand(rng):
    """The hand of a giant war machine, reaching up out of the snow from its buried arm,
    the fingers half curled, snow lying in the palm."""
    snowfield(rng, 3)

    def hand():
        rod((-0.08, 0, 0.04), (-0.34, 0, 0.04), 0.075, mat(DEAD, 0.75), name="forearm")
        for x in (-0.2,):
            rod((x - 0.015, 0, 0.04), (x + 0.015, 0, 0.04), 0.085, mat(DEAD_DARK, 0.7), name="cuff")
        sphere(0.07, (-0.06, 0, 0.05), mat(DEAD_DARK, 0.7), name="wrist")
        palm = box((0.2, 0.24, 0.08), (0.03, 0, 0.0), mat(DEAD, 0.75), 0.02, name="palm")
        box((0.006, 0.14, 0.05), (0.131, -0.03, 0.01), mat(DEAD_RUST, 0.95), 0.0, name="rust")
        drift((0.02, 0.0, 0.08), 0.08, (1.0, 1.1, 0.3), name="snow_palm")
        for i, y in enumerate((-0.085, -0.028, 0.028, 0.085)):
            curl = 0.6 + 0.25 * rng.random()
            p0 = (0.13, y, 0.05)
            p1 = (p0[0] + 0.09, y, p0[2] + 0.02)
            p2 = (p1[0] + 0.07 * math.cos(curl), y, p1[2] + 0.07 * math.sin(curl))
            p3 = (p2[0] + 0.03 * math.cos(curl * 2), y, p2[2] + 0.05 * math.sin(curl * 2))
            for a, b in ((p0, p1), (p1, p2), (p2, p3)):
                rod(a, b, 0.024, mat(DEAD, 0.75), name="finger")
                sphere(0.028, b, mat(DEAD_DARK, 0.7), name="knuckle")
            sphere(0.03, p0, mat(DEAD_DARK, 0.7), name="knuckle")
            drift((p1[0], y, p1[2] + 0.02), 0.026, (1.2, 1.0, 0.5), name="snow_knuckle")
        t0, t1, t2 = (0.0, -0.12, 0.05), (0.06, -0.19, 0.1), (0.12, -0.2, 0.17)
        rod(t0, t1, 0.026, mat(DEAD, 0.75), name="thumb")
        rod(t1, t2, 0.023, mat(DEAD, 0.75), name="thumb")
        sphere(0.03, t1, mat(DEAD_DARK, 0.7), name="knuckle")
    group(hand, (0.07, 0.03, 0.19), (0.0, -0.75, 0.35), 1.45)
    # The buried arm's snow, heaped around the wrist.
    drift((-0.16, -0.06, 0.0), 0.2, (1.2, 1.0, 0.55))
    drift((-0.22, -0.09, 0.0), 0.15, (1.1, 1.1, 1.0))
    drift((-0.25, 0.12, 0.0), 0.12, (1.0, 1.0, 0.45))
    drift((0.1, -0.18, 0.0), 0.09, (1.0, 1.0, 0.4))
    frost_scrap(rng, 0.22, 0.22, 4, 0.1, 0.02)


def gun_barrel(rng):
    """A great gun's barrel, torn from its mount and lying half buried: cooling rings, a
    muzzle brake, the breech block in the snow, and spent shells around it."""
    snowfield(rng, 3)
    a, b = (-0.36, 0.26, 0.02), (0.3, -0.2, 0.16)
    rod(a, b, 0.065, mat(DEAD, 0.7), name="barrel")
    for t in (0.2, 0.35, 0.5):
        p0 = tuple(a[k] + (b[k] - a[k]) * (t - 0.02) for k in range(3))
        p1 = tuple(a[k] + (b[k] - a[k]) * (t + 0.02) for k in range(3))
        rod(p0, p1, 0.078, mat(DEAD_DARK, 0.7), name="ring")
    m0 = tuple(a[k] + (b[k] - a[k]) * 0.97 for k in range(3))
    m1 = tuple(a[k] + (b[k] - a[k]) * 1.1 for k in range(3))
    rod(m0, m1, 0.085, mat(DEAD_DARK, 0.65), name="muzzle_brake")
    rod(tuple(m1[k] - 0.001 * (b[k] - a[k]) for k in range(3)), m1, 0.05, mat("#16181b", 0.6), name="bore")
    icicles((m0[0], m0[1], m0[2] - 0.08), (m1[0], m1[1], m1[2] - 0.08), 3, rng, 0.06)
    # Snow along the top of the barrel.
    s0 = tuple(a[k] + (b[k] - a[k]) * 0.05 for k in range(3))
    s1 = tuple(a[k] + (b[k] - a[k]) * 0.88 for k in range(3))
    rod((s0[0], s0[1], s0[2] + 0.045), (s1[0], s1[1], s1[2] + 0.045), 0.03, mat(SNOW, 0.85), name="snow_ridge")
    # The breech block, tipped over at the low end.
    breech = slab((0.18, 0.18, 0.14), (-0.33, 0.2, -0.02), (0.3, -0.2, 0.62), mat(DEAD_RUST, 0.85), name="breech")
    cap(breech, (0.18, 0.18), 0.14, rng)
    # Shells, one standing, two lying.
    for at, rot in (((0.2, 0.2, 0.02), (0, 0, 0)), ((0.06, 0.27, 0.04), (1.5, 0, 0.4)), ((0.28, 0.06, 0.04), (1.5, 0, 1.9))):
        def shell():
            cylinder(0.035, 0.13, (0, 0, 0), mat("#7f7350", 0.5), name="shell")
            bpy.ops.mesh.primitive_cone_add(radius1=0.035, radius2=0.0, depth=0.06, location=(0, 0, 0.16), vertices=16)
            tip = bpy.context.active_object
            tip.data.materials.append(mat(DEAD_DARK, 0.5))
        group(shell, at, rot)
    drift((-0.1, 0.12, 0.0), 0.15, (1.4, 0.8, 0.45))
    drift((-0.3, 0.32, 0.0), 0.12, (1.0, 1.0, 0.5))
    drift((0.16, -0.02, 0.0), 0.1, (1.0, 1.0, 0.35))


def ruins_frost(design):
    """The Boneyard's ruins: snow-heaped wrecks of dead war machines."""
    rng = random.Random(40 + design)
    [wreck_walker, wreck_tank, giant_hand, gun_barrel][design](rng)


def bale(at, turn, colour, rng):
    """A crushed hulk: a squashed block of scrap with crumple lines, snow on top."""
    size = (0.2, 0.15, 0.085)
    b = slab(size, at, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), turn), mat(colour, 0.85), 0.01, name="bale")
    for z in (0.025, 0.055):
        line = box((size[0] + 0.004, size[1] + 0.004, 0.006), (0, 0, z), mat(DEAD_DARK, 0.8), 0.0, name="crumple")
        line.parent = b
    if rng.random() < 0.6:
        r = box((0.006, size[1] * 0.5, 0.04), (size[0] / 2 + 0.002, rng.uniform(-0.03, 0.03), 0.02), mat(DEAD_RUST, 0.95), 0.0, name="rust")
        r.parent = b
    cap(b, size, size[2], rng)
    return b


def yard_frost(design):
    """A scrapyard under snow: a lattice crane over a stack of scrap, or a pile of crushed
    hulks; the owner's flag at the front corner."""
    rng = random.Random(60 + design)
    snowfield(rng, 4)
    colours = [DEAD, DEAD_RUST, OLIVE, METAL, "#6b5a48"]
    if design == 0:
        # The stack under the crane: crushed blocks and loose scrap.
        for i, (x, y, z) in enumerate(((0.12, 0.1, 0.02), (0.14, -0.08, 0.02), (0.13, 0.01, 0.105))):
            bale((x, y, z), rng.uniform(-0.3, 0.3), colours[i], rng)
        frost_scrap(rng, -0.05, 0.2, 10, 0.12, 0.1)
        # The crane: a lattice tower in the back corner, its jib over the stack, a
        # counterweight behind, the magnet hanging on its cable.
        tx, ty, top = -0.26, -0.24, 0.6
        d = 0.04
        corners = [(tx - d, ty - d), (tx + d, ty - d), (tx + d, ty + d), (tx - d, ty + d)]
        for x, y in corners:
            rod((x, y, 0.02), (x, y, top), 0.008, mat(CRANE, 0.6), name="leg")
        for i in range(4):
            z0, z1 = 0.02 + i * 0.145, 0.02 + (i + 1) * 0.145
            for k in range(4):
                (x0, y0), (x1, y1) = corners[k], corners[(k + 1) % 4]
                rod((x0, y0, z0), (x1, y1, z1), 0.004, mat(CRANE, 0.6), name="brace")
        box((0.1, 0.1, 0.06), (tx, ty, top), mat(DEAD_DARK, 0.7), 0.01, name="cab")
        cab_snow = box((0.11, 0.11, 0.02), (tx, ty, top + 0.06), mat(SNOW, 0.85), 0.008, name="snow_cap")
        jib_end = (0.14, 0.04, top + 0.06)
        rod((tx, ty, top + 0.06), jib_end, 0.012, mat(CRANE, 0.6), name="jib")
        rod((tx, ty, top + 0.14), jib_end, 0.005, mat(DARK), name="stay")
        rod((tx, ty, top + 0.06), (tx, ty, top + 0.15), 0.008, mat(CRANE, 0.6), name="mast")
        back = (tx - 0.12, ty - 0.08, top + 0.06)
        rod((tx, ty, top + 0.06), back, 0.01, mat(CRANE, 0.6), name="counter_jib")
        weight = box((0.07, 0.08, 0.06), (back[0], back[1], back[2] - 0.05), mat(DEAD_DARK, 0.7), 0.008, name="counterweight")
        box((0.075, 0.085, 0.018), (back[0], back[1], back[2] + 0.01), mat(SNOW, 0.85), 0.006, name="snow_cap")
        mx, my = 0.11, 0.02
        rod((mx, my, top + 0.06), (mx, my, 0.34), 0.003, mat(DARK), name="cable")
        cylinder(0.055, 0.03, (mx, my, 0.31), mat(DEAD_DARK, 0.6), name="magnet")
        drift((mx, my, 0.345), 0.04, (1.2, 1.2, 0.3), name="snow_cap")
        icicles((tx + 0.02, ty, top + 0.04), (0.1, 0.02, top + 0.04), 5, rng, 0.04)
        drift((tx, ty, 0.0), 0.1, (1.2, 1.2, 0.5))
    else:
        # Crushed hulks in a heap: a bottom row of three, two on them, one on top, and a
        # war machine's head left on the very top.
        rows = [((0.0, 0.14), (0.02, -0.04), (0.04, -0.21)), ((-0.12, 0.08), (-0.1, -0.1)), ((-0.04, -0.01),)]
        for level, row in enumerate(rows):
            for x, y in row:
                bale((x - 0.05 * level, y, 0.02 + level * 0.085), rng.uniform(-0.25, 0.25) + math.pi / 2, rng.choice(colours), rng)
        head = slab((0.1, 0.09, 0.08), (-0.08, -0.02, 0.28), (0.25, 0.1, 0.6), mat(DEAD_DARK, 0.7), name="head")
        eye = box((0.006, 0.06, 0.015), (0.051, 0, 0.045), mat("#1b1d21", 0.4), 0.0, name="visor")
        eye.parent = head
        cap(head, (0.1, 0.09), 0.08, rng)
        frost_scrap(rng, -0.22, 0.22, 8, 0.1, 0.06)
        # A track torn off a tank, curled in the snow.
        for i in range(7):
            ang = i * 0.35
            slab((0.06, 0.09, 0.015), (-0.24 + 0.12 * math.cos(ang), -0.24 + 0.05 * i * 0.3, 0.02 + 0.08 * math.sin(ang) * 0.5), (0, -ang, 0.3), mat(DEAD_DARK, 0.85), 0.004, name="track")
        drift((0.12, 0.0, 0.0), 0.15, (1.0, 1.6, 0.45))
        drift((-0.2, 0.05, 0.0), 0.11, (1.0, 1.0, 0.5))
    marker("flag", (0.3, -0.3, 0.02))


KINDS = {
    "hq": [headquarters],
    "factory": [factory],
    "yard": [lambda: yard(1), lambda: yard(2)],
    "ruins": [lambda: ruins(3), lambda: ruins(4), lambda: ruins(7)],
    # Act two's city (the board draws "<kind>_city" on a map with "theme": "city").
    "ruins_city": [lambda: ruins_city(2), lambda: ruins_city(5), lambda: ruins_city(6), lambda: ruins_city(9)],
    "yard_city": [lambda: yard_city(1), lambda: yard_city(2)],
    # Act three's Boneyard ("theme": "frost").
    "ruins_frost": [lambda: ruins_frost(0), lambda: ruins_frost(1), lambda: ruins_frost(2), lambda: ruins_frost(3)],
    "yard_frost": [lambda: yard_frost(0), lambda: yard_frost(1)],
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
