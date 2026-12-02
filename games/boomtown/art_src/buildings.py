"""Boomtown's buildings: two designs per zone and stage, each rendered from four sides
into art/buildings/, plus art/buildings/manifest.json for scripts/board.gd.

    B=/mnt/z/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'Z:\\game-studio\\games\\boomtown\\art_src\\buildings.py' [-- home_1_a shop_3_b ...]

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


# --- more shapes (0.6: variety, so a street reads as a real town) ---------------------------

def hip(size, at, material, name="roof"):
    """A hip roof on top of height at[2]: sloped on all four sides, ridge along the longer side."""
    w, d, rise = size
    x, y, z = at
    rx, ry = max(0.0, (w - d) / 2), max(0.0, (d - w) / 2)
    base = [(x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z)]
    if rx == 0 and ry == 0:
        v = base + [(x, y, z + rise)]
        f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2, 1)]
    elif rx > 0:
        v = base + [(x - rx, y, z + rise), (x + rx, y, z + rise)]
        f = [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4), (0, 3, 2, 1)]
    else:
        v = base + [(x, y - ry, z + rise), (x, y + ry, z + rise)]
        f = [(0, 1, 4), (1, 2, 5, 4), (2, 3, 5), (3, 0, 4, 5), (0, 3, 2, 1)]
    return T._object(name, v, f, material, 0.006)


def cone(radius, height, at, material, segments=20, name="cone"):
    x, y, z = at
    v = [(x + radius * math.cos(2 * math.pi * i / segments), y + radius * math.sin(2 * math.pi * i / segments), z) for i in range(segments)]
    v.append((x, y, z + height))
    f = [tuple(range(segments - 1, -1, -1))] + [(i, (i + 1) % segments, segments) for i in range(segments)]
    obj = T._object(name, v, f, material, 0.0)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def vault(length, radius, at, material, along_x=True, segments=14, name="vault"):
    """A half-cylinder roof (a market hall, a hangar) sitting on height at[2]."""
    x, y, z = at
    ring = [(radius * math.cos(math.pi * i / segments), radius * math.sin(math.pi * i / segments)) for i in range(segments + 1)]
    v = []
    for end in (-length / 2, length / 2):
        for (a, b) in ring:
            v.append((x + end, y + a, z + b) if along_x else (x + a, y + end, z + b))
    n = segments + 1
    f = [(i, i + 1, n + i + 1, n + i) for i in range(segments)]
    f += [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n)), (0, n, 2 * n - 1, n - 1)]
    obj = T._object(name, v, f, material, 0.0)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def tilt(obj, angles, pivot):
    """Turns a part about its own pivot point (rotation_euler would turn it about the tile centre)."""
    from mathutils import Euler, Matrix, Vector
    pv = Vector(pivot)
    obj.data.transform(Matrix.Translation(pv) @ Euler(angles).to_matrix().to_4x4() @ Matrix.Translation(-pv))
    obj.data.update()
    return obj


def cornice(w, d, z, colour, cx=0.0, cy=0.0, out=0.02, h=0.03):
    box((w + out, d + out, h), (cx, cy, z), mat(colour), bevel=0.004, name="cornice")


def fence(x0, y0, x1, y1, colour="#ffffff", posts=6):
    for i in range(posts):
        f = i / (posts - 1)
        box((0.012, 0.012, 0.06), (x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, 0), mat(colour), bevel=0.0, name="fence")
    rail = box((math.hypot(x1 - x0, y1 - y0), 0.008, 0.01), ((x0 + x1) / 2, (y0 + y1) / 2, 0.04), mat(colour), bevel=0.0, name="fence")
    rail.rotation_euler = (0, 0, math.atan2(y1 - y0, x1 - x0))


def ac_units(spots, z):
    for (x, y) in spots:
        box((0.07, 0.06, 0.045), (x, y, z), mat("#c0c4ca"), bevel=0.004, name="ac")
        cylinder(0.018, 0.006, (x, y, z + 0.045), mat("#5a5f66"), segments=12, name="fan")


def water_tower(x, y, z, r=0.06, h=0.1):
    for (dx, dy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        box((0.012, 0.012, 0.08), (x + dx * r * 0.6, y + dy * r * 0.6, z), mat("#5a4a3c"), bevel=0.0, name="leg")
    cylinder(r, h, (x, y, z + 0.08), mat("#9a6b4a"), segments=16, name="tank")
    cone(r * 1.08, 0.05, (x, y, z + 0.08 + h), mat("#6b5a4a"), segments=16)


def storefront(w, d, h, colour, cx=0.0, cy=0.0, faces=("-y", "-x")):
    """A tall glass shop window band along the ground floor of the named walls."""
    for face in faces:
        if face[1] == "y":
            yy = cy + (d / 2 + 0.006) * (1 if face[0] == "+" else -1)
            box((w * 0.84, 0.02, h), (cx, yy, 0.02), g("#8fc3e6"), bevel=0.003, name="shopglass")
            box((w * 0.9, 0.03, 0.03), (cx, yy, h + 0.02), mat(colour), bevel=0.003, name="fascia")
        else:
            xx = cx + (w / 2 + 0.006) * (1 if face[0] == "+" else -1)
            box((0.02, d * 0.84, h), (xx, cy, 0.02), g("#8fc3e6"), bevel=0.003, name="shopglass")
            box((0.03, d * 0.9, 0.03), (xx, cy, h + 0.02), mat(colour), bevel=0.003, name="fascia")


def car(x, y, colour, along_x=True):
    l, w = (0.13, 0.065) if along_x else (0.065, 0.13)
    box((l, w, 0.035), (x, y, 0.012), mat(colour, 0.3), bevel=0.01, name="car")
    box((l * 0.55, w * 0.9, 0.03), (x, y, 0.047), g("#3d4e60"), bevel=0.008, name="car")


# --- more homes ------------------------------------------------------------------------------

def home_1_c():
    """A hip-roofed cottage with a picket fence."""
    w, d, h = 0.46, 0.42, 0.27
    box((w, d, h), (0, 0.04, 0), mat("#bfd8ec"))
    hip((w + 0.08, d + 0.08, 0.2), (0, 0.04, h), mat("#6b5a4a", 0.6))
    all_windows(w, d, 0.03, 1, h - 0.03, 2, 2, g(), lit(), cy=0.04)
    box((0.08, 0.02, 0.17), (-0.08, 0.04 - d / 2 - 0.006, 0), mat("#c9503c"), bevel=0.003)
    fence(-0.4, -0.36, 0.4, -0.36)
    tree(0.32, 0.3, 0.12, 0.1)
    bush(-0.3, -0.26, 0.05)


def home_1_d():
    """An L-shaped bungalow with a garage and a car in the drive."""
    box((0.5, 0.26, 0.24), (-0.08, 0.12, 0), mat("#f2dc8c"))
    gable((0.56, 0.32, 0.16), (-0.08, 0.12, 0.24), mat("#7a4b2e", 0.6), along_x=True)
    box((0.24, 0.3, 0.24), (-0.21, -0.12, 0), mat("#f2dc8c"))
    gable((0.3, 0.34, 0.16), (-0.21, -0.12, 0.24), mat("#7a4b2e", 0.6), along_x=False)
    all_windows(0.5, 0.26, 0.03, 1, 0.21, 3, 1, g(), lit(), cx=-0.08, cy=0.12)
    box((0.22, 0.24, 0.17), (0.24, -0.1, 0), mat("#e8e2d4"))
    box((0.18, 0.02, 0.13), (0.24, -0.226, 0), mat("#b8b2a6"), bevel=0.003)
    box((0.2, 0.2, 0.004), (0.24, -0.33, 0), mat("#9a9a9a", 0.9), bevel=0.0)
    car(0.24, -0.33, "#d94a3d", along_x=False)
    bush(0.36, 0.32, 0.05)


def home_1_e():
    """A narrow red-brick house with a steep roof and a porch."""
    w, d, h = 0.34, 0.46, 0.34
    box((w, d, h), (0.04, 0.04, 0), mat("#b4583f"))
    gable((w + 0.06, d + 0.06, 0.26), (0.04, 0.04, h), mat("#3e4652", 0.55), along_x=False)
    all_windows(w, d, 0.03, 1, h - 0.03, 1, 2, g(), lit(), cx=0.04, cy=0.04)
    box((w + 0.06, 0.12, 0.02), (0.04, 0.04 - d / 2 - 0.06, 0.18), mat("#ffffff"), bevel=0.004)
    for x in (-0.1, 0.18):
        box((0.02, 0.02, 0.18), (x, 0.04 - d / 2 - 0.1, 0), mat("#ffffff"), bevel=0.002)
    cylinder(0.035, 0.2, (0.12, 0.2, h), mat(BRICK), name="chimney")   # a house chimney: no smoke marker
    fence(-0.4, -0.38, -0.2, -0.38, posts=3)
    tree(-0.32, 0.26, 0.11, 0.1)


def home_2_c():
    """A three-floor brick walk-up with a cornice and a stoop."""
    w, d, floors = 0.54, 0.48, 3
    h = floors * FLOOR
    box((w, d, h), (0, 0, 0), mat("#9c4a35"))
    for fl in range(1, floors):
        box((w + 0.012, d + 0.012, 0.012), (0, 0, fl * FLOOR), mat("#d8c8a8"), bevel=0.002, name="band")
    all_windows(w, d, 0.0, floors, FLOOR, 3, 3, g(), lit(), frac=0.42, height_frac=0.55)
    cornice(w, d, h, "#d8c8a8")
    box((0.12, 0.08, 0.05), (0, -d / 2 - 0.04, 0), mat("#d8c8a8"), bevel=0.004)
    box((0.08, 0.02, 0.17), (0, -d / 2 - 0.006, 0.04), mat(DOOR), bevel=0.003)
    ac_units([(0.14, 0.1)], h + 0.03)
    tree(-0.36, -0.36, 0.1, 0.08)


def home_2_d():
    """A big family house: hip roof, dormer and a long porch."""
    w, d, h = 0.6, 0.48, 2 * FLOOR
    box((w, d, h), (0, 0.04, 0), mat("#e8e6f2"))
    hip((w + 0.08, d + 0.08, 0.22), (0, 0.04, h), mat("#4a5868", 0.6))
    box((0.12, 0.1, 0.1), (0.1, 0.04 - d / 2 + 0.06, h + 0.02), mat("#e8e6f2"))
    gable((0.15, 0.13, 0.07), (0.1, 0.04 - d / 2 + 0.06, h + 0.12), mat("#4a5868", 0.6), along_x=False)
    all_windows(w, d, 0.0, 2, FLOOR, 3, 2, g(), lit(), cy=0.04)
    box((w + 0.04, 0.12, 0.02), (0, 0.04 - d / 2 - 0.06, 0.22), mat("#ffffff"), bevel=0.004)
    for x in (-0.28, -0.1, 0.1, 0.28):
        box((0.02, 0.02, 0.22), (x, 0.04 - d / 2 - 0.11, 0), mat("#ffffff"), bevel=0.002)
    bush(0.38, 0.36, 0.05)
    bush(-0.38, 0.34, 0.06)


def home_2_e():
    """A row of three narrow townhouses in different colours."""
    for x, wall, trim, floors in ((-0.24, "#e8b4a0", "#ffffff", 3), (0.0, "#a8d0c8", "#ffffff", 2), (0.24, "#f0d890", "#ffffff", 3)):
        h = floors * 0.22
        box((0.24, 0.5, h), (x, 0, 0), mat(wall))
        cornice(0.24, 0.5, h, trim, cx=x, out=0.016)
        all_windows(0.24, 0.5, 0.0, floors, 0.22, 1, 2, g(), lit(), cx=x, frac=0.5)
        box((0.06, 0.02, 0.15), (x, -0.256, 0), mat(DOOR), bevel=0.003)
    tree(-0.36, -0.38, 0.1, 0.07)
    tree(0.36, -0.38, 0.1, 0.07)


def home_3_c():
    """A tall red-brick block with a timber water tower on the roof."""
    w, d, floors = 0.6, 0.54, 7
    h = floors * FLOOR
    box((w, d, h), (0, 0, 0), mat("#a5523c"))
    box((w + 0.01, d + 0.01, FLOOR), (0, 0, 0), mat("#d8c8a8"))
    all_windows(w, d, 0.0, floors, FLOOR, 3, 3, g(), lit(), frac=0.45, height_frac=0.55)
    cornice(w, d, h, "#d8c8a8", out=0.03, h=0.04)
    water_tower(0.12, 0.1, h + 0.04)
    ac_units([(-0.16, -0.12)], h + 0.04)


def home_3_d():
    """A terraced block: four floors, then three set back behind a roof garden."""
    w, d = 0.76, 0.62
    lower, upper = 4, 3
    box((w, d, lower * FLOOR), (0, 0, 0), mat("#eeeae0"))
    all_windows(w, d, 0.0, lower, FLOOR, 4, 3, g(), lit(), frac=0.62, height_frac=0.6)
    box((w - 0.06, d - 0.06, 0.03), (0, 0, lower * FLOOR), mat(GREEN, 0.9))
    for (x, y) in ((-0.3, -0.24), (0.3, -0.24), (-0.3, 0.24), (0.3, 0.24)):
        sphere(0.045, (x, y, lower * FLOOR + 0.06), mat(LEAF, 0.9), name="roof_bush")
    z = lower * FLOOR + 0.03
    box((0.46, 0.36, upper * FLOOR), (0.04, 0.06, z), mat("#d8e4ea"))
    all_windows(0.46, 0.36, z, upper, FLOOR, 3, 2, g(), lit(), cx=0.04, cy=0.06, frac=0.7, height_frac=0.62)
    parapet(0.46, 0.36, z + upper * FLOOR, "#9aa8b4")
    ac_units([(0.12, 0.12)], z + upper * FLOOR)


def home_3_e():
    """Twin slim towers on a shared base, teal and white."""
    box((0.8, 0.5, 0.3), (0, 0, 0), mat("#ffffff"))
    storefront(0.8, 0.5, 0.2, "#2f8f88")
    for x, floors in ((-0.2, 8), (0.2, 6)):
        h = floors * 0.24
        box((0.32, 0.36, h), (x, 0.04, 0.3), mat("#bfe4dc"))
        for fl in range(floors):
            box((0.34, 0.38, 0.02), (x, 0.04, 0.3 + fl * 0.24), mat("#ffffff"), bevel=0.003, name="band")
        all_windows(0.32, 0.36, 0.3, floors, 0.24, 2, 2, g("#5aa8b8"), lit(), cx=x, cy=0.04, frac=0.7, height_frac=0.6)
        parapet(0.32, 0.36, 0.3 + h, "#2f8f88")


# --- more shops ------------------------------------------------------------------------------

def shop_1_c():
    """A roadside diner: round ends, a red stripe and a lit sign."""
    l, r, h = 0.5, 0.15, 0.26
    box((l, 2 * r, h), (0, 0, 0), mat("#e6eaee", 0.25))
    for x in (-l / 2, l / 2):
        cylinder(r, h, (x, 0, 0), mat("#e6eaee", 0.25), segments=24)
        cylinder(r * 1.01, 0.04, (x, 0, 0.1), mat("#d94a3d"), segments=24)
    box((l, 2 * r + 0.012, 0.04), (0, 0, 0.1), mat("#d94a3d"), bevel=0.002, name="stripe")
    for side in (-1, 1):
        box((l * 0.9, 0.02, 0.07), (0, side * (r + 0.004), 0.155), g("#8fc3e6"), bevel=0.003)
    box((l + 0.3, 2 * r + 0.04, 0.02), (0, 0, h), mat("#c0c4ca"), bevel=0.004)
    cylinder(0.01, 0.2, (0.3, 0.3, 0), mat("#888888"))
    box((0.04, 0.16, 0.08), (0.3, 0.3, 0.2), mat("#ffc93c", emit=0.5))
    car(-0.3, -0.33, "#4f8fd6")
    car(0.0, -0.33, "#5fa84f")


def shop_1_d():
    """A corner bakery: two floors, a gable front and awnings on two sides."""
    w, d, h = 0.46, 0.46, 0.46
    box((w, d, h), (0.06, 0.06, 0), mat("#f6e4c8"))
    gable((w + 0.06, d + 0.06, 0.18), (0.06, 0.06, h), mat("#a8452f", 0.55), along_x=False)
    storefront(w, d, 0.16, "#7a4b2e", cx=0.06, cy=0.06)
    all_windows(w, d, 0.24, 1, 0.2, 2, 2, g(), lit(), cx=0.06, cy=0.06)
    awning(0.06 - w / 2, 0.06 + w / 2, 0.06 - d / 2 + 0.02, 0.22, ["#f2a0c8", "#ffffff"], stripes=6)
    for (x, y) in ((-0.3, -0.3), (-0.34, 0.1)):
        cylinder(0.03, 0.05, (x, y, 0), mat("#ffffff"))
        sphere(0.04, (x, y, 0.08), mat("#e8574a", 0.8), name="flowers")


def shop_1_e():
    """A filling station: a canopy on posts, pumps and a little kiosk."""
    box((0.26, 0.22, 0.22), (0.24, 0.26, 0), mat("#ffffff"))
    storefront(0.26, 0.22, 0.14, "#e8574a", cx=0.24, cy=0.26, faces=("-y",))
    box((0.6, 0.4, 0.04), (-0.08, -0.12, 0.26), mat("#ffffff"), bevel=0.006)
    box((0.61, 0.41, 0.025), (-0.08, -0.12, 0.27), mat("#e8574a", emit=0.15), bevel=0.004)
    for (x, y) in ((-0.32, -0.28), (0.16, -0.28), (-0.32, 0.04), (0.16, 0.04)):
        box((0.025, 0.025, 0.26), (x, y, 0), mat("#c0c4ca"), bevel=0.003)
    for x in (-0.2, 0.04):
        box((0.04, 0.03, 0.1), (x, -0.12, 0), mat("#e8574a"), bevel=0.004)
    car(-0.08, 0.0, "#ffc93c")
    box((0.03, 0.03, 0.4), (0.38, -0.36, 0), mat("#888888"), bevel=0.0)
    box((0.14, 0.03, 0.1), (0.38, -0.36, 0.4), mat("#e8574a", emit=0.3))


def shop_2_c():
    """A cinema: a lit marquee and a tall blade sign."""
    w, d, h = 0.74, 0.6, 0.56
    box((w, d, h), (0, 0.02, 0), mat("#d9c6a0"))
    box((w + 0.02, d + 0.02, 0.06), (0, 0.02, h), mat("#9c4a35"), bevel=0.004)
    box((0.5, 0.16, 0.08), (0, -0.3, 0.22), mat("#2e2a33"), bevel=0.006)
    box((0.52, 0.17, 0.03), (0, -0.3, 0.22), mat("#ffe39a", emit=1.2), bevel=0.004)
    box((0.52, 0.17, 0.03), (0, -0.3, 0.27), mat("#ffe39a", emit=1.2), bevel=0.004)
    box((0.3, 0.02, 0.18), (0, 0.02 - d / 2 - 0.006, 0), g("#8fc3e6"), bevel=0.003)
    blade = box((0.03, 0.1, 0.42), (0.3, -0.3, 0.34), mat("#d94a3d", emit=0.6), bevel=0.006)
    all_windows(w, d, 0.34, 1, 0.18, 4, 3, g(), lit())


def shop_2_d():
    """A market hall with a glass barrel roof."""
    w, d, h = 0.8, 0.5, 0.3
    box((w, d, h), (0, 0, 0), mat("#c9a46a"))
    vault(w, d / 2, (0, 0, h), g("#9cc4e4"), along_x=True)
    for x in (-0.3, -0.1, 0.1, 0.3):
        box((0.014, d + 0.01, 0.02), (x, 0, h), mat("#5a5f66"), bevel=0.0, name="rib")
    storefront(w, d, 0.2, "#4f9a46")
    for (x, c) in ((-0.28, "#e8574a"), (0.0, "#ffc93c"), (0.28, "#4f8fd6")):
        stall = box((0.14, 0.08, 0.06), (x, -0.36, 0), mat("#8a5a36"), bevel=0.004)
        roof = box((0.16, 0.1, 0.015), (x, -0.36, 0.12), mat(c, 0.7), bevel=0.003)
        for dx in (-0.06, 0.06):
            box((0.01, 0.01, 0.12), (x + dx, -0.36, 0), mat("#ffffff"), bevel=0.0)


def shop_2_e():
    """Shops below, brick offices above, a rooftop sign."""
    w, d, floors = 0.64, 0.56, 3
    h = 0.26 + (floors - 1) * FLOOR
    box((w, d, h), (0, 0, 0), mat("#b86a50"))
    storefront(w, d, 0.2, "#2e5f8f", faces=("-y", "-x", "+y", "+x"))
    all_windows(w, d, 0.26, floors - 1, FLOOR, 3, 3, g(), lit(), frac=0.45)
    cornice(w, d, h, "#e8dcc8")
    for x in (-0.16, 0.16):
        box((0.012, 0.012, 0.12), (x, 0.0, h), mat("#5a5f66"), bevel=0.0)
    box((0.42, 0.02, 0.1), (0, 0.0, h + 0.1), mat("#4fb0e0", emit=0.5), bevel=0.003)


def shop_3_c():
    """An art-deco tower: three set-back tiers and a spire."""
    z = 0.0
    for (w, floors, colour) in ((0.7, 4, "#efe0c0"), (0.52, 4, "#efe0c0"), (0.34, 3, "#efe0c0")):
        h = floors * FLOOR
        box((w, w, h), (0, 0, z), mat(colour))
        for cx in (-1, 1):
            for cy in (-1, 1):
                box((0.03, 0.03, h), (cx * (w / 2 - 0.01), cy * (w / 2 - 0.01), z), mat("#c9a46a"), bevel=0.003)
        all_windows(w, w, z, floors, FLOOR, max(2, int(w * 6)), max(2, int(w * 6)), g("#4f7fa8"), lit(), frac=0.4, height_frac=0.65)
        z += h
        cornice(w, w, z, "#c9a46a", h=0.025)
        z += 0.025
    cone(0.06, 0.34, (0, 0, z), mat("#d8dde4", 0.2), segments=8)


def shop_3_d():
    """A dark glass office tower with a helipad."""
    w, d, h = 0.62, 0.62, 2.3
    box((w, d, h), (0, 0, 0), g("#2f4f6f"))
    n = 6
    for i in range(n + 1):
        t = -w / 2 + w * i / n
        for (sx, sy, x, y) in ((0.012, 0.012, t, -d / 2), (0.012, 0.012, t, d / 2), (0.012, 0.012, -w / 2, t), (0.012, 0.012, w / 2, t)):
            box((sx, sy, h), (x, y, 0), mat("#c0c8d2", 0.3), bevel=0.0, name="mullion")
    for fl in range(1, 9):
        box((w + 0.012, d + 0.012, 0.01), (0, 0, fl * h / 9), mat("#c0c8d2", 0.3), bevel=0.0, name="band")
    box((w, d, 0.04), (0, 0, h), mat("#5a5f66"))
    pad = cylinder(0.2, 0.012, (0, 0, h + 0.04), mat("#3a3f46"), segments=24)
    box((0.02, 0.12, 0.004), (-0.04, 0, h + 0.052), mat("#ffffff"), bevel=0.0)
    box((0.02, 0.12, 0.004), (0.04, 0, h + 0.052), mat("#ffffff"), bevel=0.0)
    box((0.1, 0.02, 0.004), (0, 0, h + 0.052), mat("#ffffff"), bevel=0.0)


def shop_3_e():
    """A round office tower in bands of glass and stone."""
    r, floors = 0.3, 9
    for fl in range(floors):
        z = fl * 0.24
        cylinder(r, 0.08, (0, 0, z), mat("#e8e4dc"), segments=32, name="band")
        cylinder(r * 0.97, 0.16, (0, 0, z + 0.08), g("#5b8fc2"), segments=32, name="glass")
    h = floors * 0.24
    cylinder(r * 1.04, 0.04, (0, 0, h), mat("#c0c4ca"), segments=32)
    cylinder(r * 0.5, 0.1, (0, 0, h + 0.04), mat("#c0c4ca"), segments=24)
    cylinder(0.008, 0.3, (0, 0, h + 0.14), mat("#888888"))
    sphere(0.02, (0, 0, h + 0.45), mat("#ff4a3a", emit=2.0), name="beacon")
    storefront(0.5, 0.2, 0.18, "#2e5f8f", cy=-0.28, faces=("-y",))


# --- more factories --------------------------------------------------------------------------

def factory_1_c():
    """A brick workshop with a sawtooth roof and a yard of crates."""
    w, d, h = 0.6, 0.5, 0.28
    box((w, d, h), (-0.08, 0.08, 0), mat("#a5523c"))
    for i in range(4):
        x = -0.08 - w / 2 + w / 8 + i * w / 4
        tooth = gable((w / 4, d, 0.12), (x, 0.08, h), mat("#8c9097", 0.5), along_x=False)
        box((0.012, d - 0.02, 0.1), (x + w / 8 - 0.01, 0.08, h), g("#9cc4e4"), bevel=0.0)
    all_windows(w, d, 0.06, 1, 0.16, 3, 2, g(), lit(), cx=-0.08, cy=0.08)
    for (x, y, c) in ((0.32, -0.3, "#c9a46a"), (0.36, -0.2, "#c9a46a"), (0.3, -0.24, "#8a5a36")):
        box((0.07, 0.07, 0.07), (x, y, 0 if c != "#8a5a36" else 0.07), mat(c), bevel=0.004, name="crate")
    chimney(-0.3, 0.26, h, 0.24, 0.035)


def factory_1_d():
    """A warehouse with a barrel roof, loading bays and a lorry."""
    w, d, h = 0.72, 0.46, 0.24
    box((w, d, h), (0, 0.08, 0), mat("#d6d2c8"))
    vault(w, d / 2, (0, 0.08, h), mat("#7f8a96", 0.45), along_x=True)
    for x in (-0.2, 0.0, 0.2):
        box((0.14, 0.02, 0.16), (x, 0.08 - d / 2 - 0.006, 0), mat("#e0b13a"), bevel=0.003)
    box((0.3, 0.12, 0.1), (0.1, -0.32, 0.02), mat("#ffffff"), bevel=0.008, name="lorry")
    box((0.08, 0.11, 0.08), (-0.1, -0.32, 0.02), mat("#4f8fd6"), bevel=0.008, name="cab")
    marker("smoke", (0.3, 0.2, h + 0.2))


def factory_1_e():
    """A small mill with a water tank on stilts."""
    w, d, h = 0.5, 0.44, 0.34
    box((w, d, h), (-0.1, 0.06, 0), mat("#dcc79f"))
    gable((w + 0.05, d + 0.05, 0.16), (-0.1, 0.06, h), mat("#6b6f75", 0.5), along_x=True)
    all_windows(w, d, 0.06, 1, 0.22, 3, 2, g(), lit(), cx=-0.1, cy=0.06)
    water_tower(0.3, -0.2, 0.0, r=0.08, h=0.12)
    box((0.04, 0.04, 0.3), (0.3, -0.2, 0.2), mat("#5a4a3c"), bevel=0.0)
    chimney(-0.26, 0.2, h, 0.26, 0.035)


def factory_2_c():
    """A grain works: three tall silos and a conveyor to the shed."""
    box((0.36, 0.3, 0.3), (-0.22, -0.18, 0), mat("#c7c2b8"))
    gable((0.4, 0.34, 0.1), (-0.22, -0.18, 0.3), mat("#7f9a8c", 0.5), along_x=True)
    all_windows(0.36, 0.3, 0.06, 1, 0.18, 2, 2, g(), lit(), cx=-0.22, cy=-0.18)
    for (x, y) in ((0.1, 0.24), (0.26, 0.24), (0.26, 0.06)):
        cylinder(0.08, 0.7, (x, y, 0), mat("#e8e6df", 0.5), segments=24)
        cone(0.085, 0.07, (x, y, 0.7), mat("#c0c4ca"), segments=24)
    conv = box((0.5, 0.04, 0.03), (-0.02, 0.0, 0.5), mat("#9aa0a8"), bevel=0.003)
    tilt(conv, (0, math.radians(-20), math.radians(30)), (-0.02, 0.0, 0.515))
    marker("smoke", (-0.3, -0.1, 0.5))


def factory_2_d():
    """A long brick factory with a sawtooth roof and two stacks."""
    w, d, h = 0.8, 0.56, 0.38
    box((w, d, h), (0, 0.02, 0), mat("#9c4a35"))
    for i in range(5):
        x = -w / 2 + w / 10 + i * w / 5
        gable((w / 5, d, 0.12), (x, 0.02, h), mat("#5a5f66", 0.5), along_x=False)
    all_windows(w, d, 0.06, 1, 0.26, 5, 3, g(), lit(), cy=0.02)
    chimney(-0.2, 0.2, h, 0.5, 0.045)
    chimney(0.24, 0.2, h, 0.42, 0.045)


def factory_2_e():
    """A steel shed with a gantry crane over the yard."""
    box((0.5, 0.5, 0.42), (-0.14, 0.06, 0), mat("#4f7fa8"))
    gable((0.54, 0.54, 0.1), (-0.14, 0.06, 0.42), mat("#c0c4ca", 0.45), along_x=False)
    box((0.3, 0.02, 0.3), (-0.14, 0.06 - 0.256, 0), mat("#c0c4ca"), bevel=0.003)
    all_windows(0.5, 0.5, 0.32, 1, 0.08, 4, 4, g(), lit(), cx=-0.14, cy=0.06, frac=0.7, height_frac=0.6)
    for y in (-0.36, 0.3):
        box((0.03, 0.03, 0.4), (0.34, y, 0), mat("#e0b13a"), bevel=0.0)
    box((0.04, 0.72, 0.04), (0.34, -0.03, 0.4), mat("#e0b13a"), bevel=0.003)
    box((0.06, 0.08, 0.05), (0.34, -0.1, 0.35), mat("#3a3f46"), bevel=0.004)
    for (x, y) in ((0.2, -0.3), (0.26, -0.18)):
        box((0.1, 0.08, 0.06), (x, y, 0), mat("#c96a4a"), bevel=0.004, name="steel")
    marker("smoke", (-0.14, 0.06, 0.6))


def factory_3_c():
    """A refinery: columns, tanks, pipes and a flare stack."""
    for (x, y, r, hh) in ((-0.26, 0.2, 0.06, 1.0), (-0.08, 0.26, 0.05, 0.8), (0.08, 0.24, 0.045, 0.66)):
        cylinder(r, hh, (x, y, 0), mat("#d8dde4", 0.35), segments=20)
        for k in range(1, 4):
            cylinder(r * 1.25, 0.012, (x, y, hh * k / 4), mat("#5a5f66"), segments=20)
    for (x, y) in ((0.24, -0.16), (-0.1, -0.24)):
        tank = cylinder(0.14, 0.2, (x, y, 0), mat("#f1f1f1"), segments=28)
        cone(0.145, 0.04, (x, y, 0.2), mat("#d8d8d8"), segments=28)
    for z in (0.12, 0.2):
        box((0.7, 0.025, 0.025), (0.0, 0.04, z), mat("#e0b13a"), bevel=0.003, name="pipe")
    cylinder(0.025, 1.2, (0.34, 0.32, 0), mat("#c96a4a"))
    sphere(0.04, (0.34, 0.32, 1.24), mat("#ffb040", emit=3.0), name="flare")
    marker("smoke", (0.34, 0.32, 1.28))
    marker("smoke", (-0.26, 0.2, 1.04))


def factory_3_d():
    """A heavy plant: a big hall, tanks and three striped stacks."""
    w, d, h = 0.6, 0.6, 0.6
    box((w, d, h), (-0.1, 0, 0), mat("#c7c2b8"))
    box((w + 0.02, d + 0.02, 0.04), (-0.1, 0, h), mat("#7f8a96"))
    all_windows(w, d, 0.1, 2, 0.22, 4, 4, g(), lit(), cx=-0.1)
    for (x, y, hh) in ((-0.3, 0.2, 0.7), (-0.1, 0.2, 0.8), (0.1, 0.2, 0.7)):
        chimney(x, y, h, hh, 0.045, stripes=["#e8574a", "#ffffff"])
    for y in (-0.24, 0.0, 0.24):
        cylinder(0.07, 0.3, (0.34, y, 0), mat("#e0b13a"), segments=20)


def factory_3_e():
    """A clean modern works: white hall, blue panels, solar roof, one tall stack."""
    w, d, h = 0.74, 0.56, 0.5
    box((w, d, h), (0, 0.04, 0), mat("#f4f6f8", 0.4))
    for i in range(5):
        x = -w / 2 + w / 10 + i * w / 5
        box((w / 5 - 0.03, 0.012, h * 0.5), (x, 0.04 - d / 2 - 0.004, h * 0.3), mat("#3a78c0", 0.3), bevel=0.0, name="panel")
    for i in range(3):
        for j in range(2):
            x, y = -0.22 + i * 0.22, -0.06 + j * 0.22
            p = box((0.18, 0.18, 0.01), (x, y, h + 0.04), g("#24406a"), bevel=0.0, name="solar")
            tilt(p, (math.radians(-20), 0, 0), (x, y, h + 0.045))
    cylinder(0.04, 1.2, (0.32, 0.26, 0), mat("#d8dde4", 0.3))
    cylinder(0.046, 0.05, (0.32, 0.26, 1.0), mat("#3a78c0"))
    marker("smoke", (0.32, 0.26, 1.24))


# --- more power and parks --------------------------------------------------------------------

def power_1_c():
    """A coal plant: a boiler house, a coal heap on a conveyor and one tall stack."""
    box((0.44, 0.36, 0.42), (0.1, 0.12, 0), mat("#8c8f96"))
    gable((0.48, 0.4, 0.1), (0.1, 0.12, 0.42), mat("#5a5f66", 0.5), along_x=True)
    all_windows(0.44, 0.36, 0.1, 1, 0.24, 3, 2, g(), lit(), cx=0.1, cy=0.12)
    heap = cone(0.17, 0.12, (-0.22, -0.24, 0), mat("#2e2f33", 0.95), segments=18)
    conv = box((0.42, 0.04, 0.03), (-0.04, -0.08, 0.2), mat("#9aa0a8"), bevel=0.003)
    tilt(conv, (0, math.radians(-22), math.radians(35)), (-0.04, -0.08, 0.215))
    chimney(-0.28, 0.26, 0.0, 1.15, 0.06, stripes=["#e8574a", "#ffffff"])
    for x in (0.3, 0.38):
        box((0.06, 0.06, 0.09), (x, -0.32, 0), mat("#9aa0a8"))


def power_1_d():
    """A gas plant: a white turbine hall, twin stacks and a transformer yard."""
    box((0.6, 0.3, 0.3), (0, 0.18, 0), mat("#eef0f2", 0.4))
    box((0.62, 0.32, 0.03), (0, 0.18, 0.3), mat("#3a78c0"))
    all_windows(0.6, 0.3, 0.12, 1, 0.12, 4, 2, g(), lit(), cy=0.18, frac=0.7, height_frac=0.6)
    chimney(-0.12, 0.24, 0.3, 0.5, 0.05, colour="#c0c4ca")
    chimney(0.12, 0.24, 0.3, 0.5, 0.05, colour="#c0c4ca")
    box((0.6, 0.34, 0.012), (0, -0.2, 0), mat("#b8b2a6", 0.9), bevel=0.0)
    for x in (-0.2, 0.0, 0.2):
        box((0.1, 0.08, 0.1), (x, -0.22, 0.012), mat("#7f8a96"), bevel=0.006)
        for dx in (-0.03, 0.03):
            cylinder(0.008, 0.06, (x + dx, -0.22, 0.112), mat("#d8d0c0"), segments=8)
    for x in (-0.3, 0.3):
        box((0.02, 0.02, 0.28), (x, -0.36, 0), mat("#6b6f75"), bevel=0.0)
        box((0.14, 0.015, 0.015), (x, -0.36, 0.26), mat("#6b6f75"), bevel=0.0)


def park_1_c():
    """A playground: a slide, swings and a sandpit."""
    _plinth()
    sand = box((0.3, 0.26, 0.012), (0.18, -0.18, 0.025), mat("#e6d3a8", 0.95), bevel=0.003)
    box((0.1, 0.1, 0.16), (-0.2, -0.16, 0.025), mat("#e8574a"), bevel=0.006)
    slide = box((0.06, 0.28, 0.012), (-0.2, 0.0, 0.1), mat("#ffc93c", 0.4), bevel=0.003)
    tilt(slide, (math.radians(-28), 0, 0), (-0.2, 0.0, 0.106))
    for x in (0.04, 0.32):
        for y in (0.16, 0.3):
            leg = box((0.012, 0.012, 0.2), (x, y, 0.025), mat("#4f8fd6"), bevel=0.0)
    box((0.3, 0.012, 0.012), (0.18, 0.23, 0.22), mat("#4f8fd6"), bevel=0.0)
    for x in (0.12, 0.24):
        box((0.05, 0.03, 0.008), (x, 0.23, 0.08), mat("#e8574a"), bevel=0.0)
    tree(-0.32, 0.3, 0.12, 0.1)
    tree(0.34, -0.36, 0.1, 0.08)


def park_1_d():
    """A paved plaza with a fountain, a statue and trees around the edge."""
    _plinth("#d8d0c0")
    cylinder(0.2, 0.04, (0, 0, 0.025), mat("#c0b8a8"), segments=32)
    cylinder(0.17, 0.02, (0, 0, 0.05), mat("#4fa3d9", 0.1), segments=32)
    cylinder(0.03, 0.12, (0, 0, 0.05), mat("#c0b8a8"))
    sphere(0.03, (0, 0, 0.18), mat("#bfe3f5", 0.1), name="spray")
    box((0.06, 0.06, 0.08), (0.28, -0.28, 0.025), mat("#c0b8a8"))
    cylinder(0.022, 0.12, (0.28, -0.28, 0.105), mat("#6a8f7a", 0.4))
    sphere(0.022, (0.28, -0.28, 0.24), mat("#6a8f7a", 0.4), name="statue")
    for (x, y) in ((-0.34, -0.34), (0.34, 0.34), (-0.34, 0.34), (0.34, -0.0), (-0.34, 0.0)):
        tree(x, y, 0.1, 0.07)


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
