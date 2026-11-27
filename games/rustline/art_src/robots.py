"""Rustline's robots: the nine unit types (the generic commander is Vell for the player
and Grist for the enemy) and each commander's own model (commander_<id>: Vell, Mira,
Okon, Brann, Grist, Sable, Marrow), all in both sides' colours, rendered from four headings into art/units/,
plus art/units/manifest.json for scripts/board.gd.

    B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'C:\\dev\\game-studio\\games\\rustline\\art_src\\robots.py' [-- types...]

With names (types, or commander_<id>), only those are rendered (the manifest keeps the others).

A tile is 256 px wide here (HALF_TILE_PX 128); the board scales sprites to its tiles.
A robot faces Blender +X, centred on the origin, feet on z = 0, and fits inside about
0.6 of a tile. Heading k (0-3) is the board direction k x 90 degrees from board +x toward
board +y (board (x, y) is Blender (x, -y)), so the model turns -k x 90 degrees. Team
colour is on the armour panels; the side is also told by the flag the board draws on
each unit (never colour alone).
"""

import json
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import kit as K  # noqa: E402
from kit import box, cylinder, mat, rod, sphere  # noqa: E402

K.HALF_TILE_PX = 128
K.PX_PER_UNIT = 2 * K.HALF_TILE_PX / math.sqrt(2)
K.CANVAS = (240, 288)
K.ANCHOR = (120, 216)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "units")
HEADINGS = 4
TEAMS = ["#38c4b0", "#e8563b"]   # Style.TEAM

METAL = "#5a5e66"
LIGHT = "#8d929b"
DARK = "#2a2c30"
RUST = "#8e4f2c"
RUST_LIGHT = "#a8653a"
OLIVE = "#6b6247"
EYE = "#ffd25a"
GOLD = "#ffc93c"


def team(side):
    """Team paint, a little worn (rougher and less saturated than fresh)."""
    return mat(TEAMS[side], 0.7)


def wear(at, size, n, seed):
    """Rust patches and bolts on the faces of a panel: a box of `size` (x, y, z) standing
    with its base centre at `at`. Thin plates sit just proud of the front and side faces."""
    rng = random.Random(seed)
    x, y, z = at
    sx, sy, sz = size
    for i in range(n):
        face = rng.choice(["front", "left", "right"])
        w = rng.uniform(0.2, 0.45)
        h = rng.uniform(0.15, 0.4)
        pz = z + rng.uniform(0.05, 0.95 - h) * sz
        colour = rng.choice([RUST, RUST, "#6e3b22", "#a8653a"])
        if face == "front":
            box((0.006, sy * w, sz * h), (x + sx / 2 + 0.002, y + rng.uniform(-0.3, 0.3) * sy, pz), mat(colour, 0.95), 0.0, name="rust")
        else:
            sign = -1 if face == "left" else 1
            box((sx * w, 0.006, sz * h), (x + rng.uniform(-0.3, 0.3) * sx, y + sign * (sy / 2 + 0.002), pz), mat(colour, 0.95), 0.0, name="rust")
    # A row of bolts along the top of the front face.
    for k in (-0.3, 0.0, 0.3):
        sphere(0.008, (x + sx / 2 + 0.003, y + k * sy, z + sz * 0.88), mat(DARK, 0.5), name="bolt")


def glow(hex_colour, strength=4.0):
    return mat(hex_colour, 0.4, strength)


def wheel(x, y, r, width, material):
    """A wheel on an axle along y."""
    rod((x, y - width / 2, r), (x, y + width / 2, r), r, material, name="wheel")
    rod((x, y - width / 2 - 0.004, r), (x, y + width / 2 + 0.004, r), r * 0.4, mat(LIGHT, 0.4), name="hub")


def leg(y, hip_z, knee, foot_size, thick, material):
    """A two-part leg: hip down to a knee a little forward, then down to the foot."""
    rod((0, y, hip_z), (knee, y, hip_z * 0.5), thick, material, name="thigh")
    rod((knee, y, hip_z * 0.5), (0.0, y, foot_size[2]), thick * 0.9, material, name="shin")
    sphere(thick * 1.25, (knee, y, hip_z * 0.5), mat(DARK), name="knee")
    box(foot_size, (0.015, y, 0), mat(DARK, 0.7), name="foot")


def scavenger(side):
    """Cheap salvage crew: a small walker with a scrap pack and a grabbing claw."""
    leg(-0.05, 0.17, 0.03, (0.08, 0.05, 0.025), 0.018, mat(METAL))
    leg(0.05, 0.17, 0.03, (0.08, 0.05, 0.025), 0.018, mat(METAL))
    box((0.14, 0.16, 0.13), (0.0, 0, 0.16), team(side), 0.02, name="torso")
    wear((0.0, 0, 0.16), (0.14, 0.16, 0.13), 3, 11 + side)
    box((0.1, 0.12, 0.03), (0.0, 0, 0.29), mat(METAL), name="collar")
    sphere(0.058, (0.01, 0, 0.37), mat(LIGHT, 0.4), name="head")
    sphere(0.022, (0.06, 0, 0.375), glow(EYE), name="eye")
    # The scrap pack on its back, with a little crane.
    box((0.08, 0.14, 0.13), (-0.11, 0, 0.15), mat(RUST, 0.8), 0.015, name="pack")
    box((0.05, 0.1, 0.04), (-0.12, 0.01, 0.28), mat(OLIVE, 0.8), name="scrap")
    rod((-0.12, -0.05, 0.28), (-0.06, -0.06, 0.44), 0.01, mat(DARK), name="crane")
    # The claw arm reaching forward and the plain arm.
    rod((0.0, 0.1, 0.26), (0.09, 0.12, 0.2), 0.016, mat(METAL), name="arm")
    rod((0.09, 0.12, 0.2), (0.16, 0.12, 0.16), 0.014, mat(METAL), name="forearm")
    box((0.03, 0.012, 0.05), (0.18, 0.105, 0.13), mat(DARK), name="claw")
    box((0.03, 0.012, 0.05), (0.18, 0.135, 0.13), mat(DARK), name="claw")
    rod((0.0, -0.1, 0.26), (0.04, -0.11, 0.15), 0.016, mat(METAL), name="arm")


def scout(side):
    """A fast buggy with a light gun."""
    for x in (-0.12, 0.12):
        for y in (-0.12, 0.12):
            wheel(x, y, 0.055, 0.05, mat(DARK, 0.9))
    box((0.36, 0.2, 0.05), (0, 0, 0.05), mat(METAL), name="frame")
    box((0.3, 0.17, 0.06), (0.02, 0, 0.09), team(side), 0.02, name="body")
    wear((0.02, 0, 0.09), (0.3, 0.17, 0.06), 4, 21 + side)
    box((0.1, 0.18, 0.02), (0.14, 0, 0.11), mat(DARK), name="bumper")
    box((0.12, 0.13, 0.08), (-0.05, 0, 0.15), mat(LIGHT, 0.5), 0.015, name="cab")
    box((0.02, 0.11, 0.05), (0.012, 0, 0.165), glow("#7fd8ff", 1.2), name="windscreen")
    # Roll cage and the gun on top.
    rod((-0.11, -0.07, 0.15), (-0.06, -0.07, 0.26), 0.009, mat(DARK), name="cage")
    rod((-0.11, 0.07, 0.15), (-0.06, 0.07, 0.26), 0.009, mat(DARK), name="cage")
    rod((-0.06, -0.07, 0.26), (-0.06, 0.07, 0.26), 0.009, mat(DARK), name="cage")
    cylinder(0.03, 0.03, (-0.06, 0, 0.23), mat(METAL), name="mount")
    rod((-0.06, 0, 0.27), (0.12, 0, 0.29), 0.014, mat(DARK), name="gun")
    rod((-0.14, 0.05, 0.12), (-0.18, 0.05, 0.34), 0.006, mat(DARK), name="aerial")
    sphere(0.014, (-0.18, 0.05, 0.345), glow("#ff4a3a" if side else "#7fffe0", 2.0), name="tip")
    # Headlights.
    sphere(0.016, (0.17, -0.06, 0.1), glow(EYE, 3.0), name="lamp")
    sphere(0.016, (0.17, 0.06, 0.1), glow(EYE, 3.0), name="lamp")


def brawler(side):
    """A heavy walker for the front line: a big chest, heavy fists, stubby legs."""
    leg(-0.09, 0.2, 0.04, (0.12, 0.08, 0.035), 0.032, mat(METAL))
    leg(0.09, 0.2, 0.04, (0.12, 0.08, 0.035), 0.032, mat(METAL))
    box((0.1, 0.22, 0.05), (0, 0, 0.19), mat(DARK), name="hips")
    box((0.24, 0.3, 0.2), (0.0, 0, 0.24), team(side), 0.03, name="chest")
    wear((0.0, 0, 0.24), (0.24, 0.3, 0.2), 6, 31 + side)
    box((0.18, 0.26, 0.05), (-0.01, 0, 0.44), mat(METAL), 0.02, name="shoulders")
    box((0.03, 0.18, 0.08), (0.115, 0, 0.31), mat(LIGHT, 0.5), 0.01, name="plate")
    box((0.09, 0.11, 0.07), (0.07, 0, 0.47), mat(LIGHT, 0.5), 0.015, name="head")
    box((0.012, 0.08, 0.016), (0.118, 0, 0.505), glow(EYE), name="visor")
    # Exhausts on its back.
    for y in (-0.06, 0.06):
        rod((-0.12, y, 0.32), (-0.13, y, 0.55), 0.018, mat(DARK), name="exhaust")
    # Arms and fists.
    for y in (-0.19, 0.19):
        sphere(0.05, (0.0, y, 0.42), mat(METAL), name="shoulder")
        rod((0.0, y, 0.42), (0.06, y * 1.05, 0.3), 0.028, mat(METAL), name="arm")
        rod((0.06, y * 1.05, 0.3), (0.16, y * 1.02, 0.24), 0.026, mat(METAL), name="forearm")
        box((0.09, 0.09, 0.09), (0.19, y * 1.02, 0.19), mat(DARK, 0.6), 0.02, name="fist")


def tread(y, length, height, width):
    box((length, width, height), (0, y, 0.0), mat(DARK, 0.9), 0.025, name="tread")
    for x in (-length / 2 + 0.04, 0.0, length / 2 - 0.04):
        rod((x, y - width / 2 - 0.004, height / 2), (x, y + width / 2 + 0.004, height / 2), height * 0.32, mat(LIGHT, 0.4), name="wheel")


def artillery(side):
    """A tracked gun: long barrel up and forward. Fires far, but not after moving."""
    tread(-0.11, 0.34, 0.08, 0.07)
    tread(0.11, 0.34, 0.08, 0.07)
    box((0.28, 0.16, 0.07), (0, 0, 0.06), team(side), 0.02, name="hull")
    wear((0, 0, 0.06), (0.28, 0.16, 0.07), 4, 41 + side)
    box((0.06, 0.18, 0.03), (-0.13, 0, 0.1), mat(RUST, 0.8), name="crate")
    cylinder(0.075, 0.05, (-0.02, 0, 0.13), mat(METAL), name="ring")
    box((0.17, 0.14, 0.08), (-0.02, 0, 0.16), team(side), 0.02, name="turret")
    box((0.05, 0.15, 0.03), (-0.1, 0, 0.21), mat(DARK), name="vents")
    # The barrel, raised, with a recoil sleeve and muzzle brake.
    rod((0.02, 0, 0.21), (0.16, 0, 0.32), 0.035, mat(METAL), name="sleeve")
    rod((0.02, 0, 0.21), (0.31, 0, 0.44), 0.022, mat(LIGHT, 0.45), name="barrel")
    rod((0.29, 0, 0.425), (0.33, 0, 0.455), 0.032, mat(DARK), name="muzzle")
    sphere(0.016, (0.07, -0.07, 0.24), glow(EYE, 2.5), name="sight")


def _officer(side, seed):
    """The officers' shared frame (Vell's and Grist's): tall, armoured, a back plate like
    a short cape, the gold star on the chest."""
    leg(-0.07, 0.25, 0.05, (0.1, 0.06, 0.03), 0.024, mat(METAL))
    leg(0.07, 0.25, 0.05, (0.1, 0.06, 0.03), 0.024, mat(METAL))
    box((0.1, 0.18, 0.05), (0, 0, 0.24), mat(DARK), name="hips")
    box((0.17, 0.22, 0.2), (0.0, 0, 0.28), team(side), 0.025, name="chest")
    wear((0.0, 0, 0.28), (0.17, 0.22, 0.2), 4, seed)
    star(0.088, 0.36, 0.07)
    box((0.12, 0.2, 0.04), (-0.01, 0, 0.48), mat(METAL), 0.015, name="collar")
    box((0.03, 0.22, 0.26), (-0.11, 0, 0.22), team(side), 0.01, name="cape")
    box((0.1, 0.11, 0.09), (0.02, 0, 0.53), mat(LIGHT, 0.45), 0.02, name="head")
    box((0.012, 0.08, 0.018), (0.072, 0, 0.575), glow(EYE), name="visor")
    for y in (-0.15, 0.15):
        box((0.13, 0.08, 0.06), (0.0, y, 0.43), team(side), 0.02, name="pauldron")
        rod((0.0, y, 0.43), (0.05, y * 1.05, 0.31), 0.022, mat(METAL), name="arm")
        rod((0.05, y * 1.05, 0.31), (0.13, y, 0.27), 0.02, mat(METAL), name="forearm")


def star(x, z, size):
    """The commander's gold star on the chest front (the board's star is the same gold)."""
    box((0.02, size, size), (x, 0, z), glow(GOLD, 2.5), name="star")


def placed(build, at, turn_deg):
    """Builds a part around the origin with `build()`, then moves it to `at` and turns
    it `turn_deg` about z (a shield held at an angle)."""
    before = set(bpy.data.objects)
    build()
    pivot = bpy.data.objects.new("pivot", None)
    bpy.context.scene.collection.objects.link(pivot)
    for obj in set(bpy.data.objects) - before:
        if obj.parent is None and obj is not pivot:
            obj.parent = pivot
    pivot.location = at
    pivot.rotation_euler = (0, 0, math.radians(turn_deg))


def commander_vell(side):
    """Vell: the officer with a swept crest, an antenna and a shoulder cannon."""
    _officer(side, 51 + side)
    box((0.14, 0.02, 0.05), (-0.01, 0, 0.62), team(side), 0.008, name="crest")
    rod((-0.03, 0.05, 0.6), (-0.07, 0.06, 0.76), 0.006, mat(DARK), name="antenna")
    rod((-0.02, 0.15, 0.48), (0.17, 0.15, 0.5), 0.022, mat(DARK), name="cannon")
    box((0.1, 0.07, 0.06), (-0.03, 0.15, 0.46), mat(METAL), 0.01, name="cannon_body")


def commander_grist(side):
    """Grist: the officer gone feral, with horns, a spiked back and a cleaver."""
    _officer(side, 51 + side)
    for y in (-0.045, 0.045):
        rod((0.0, y, 0.61), (-0.05, y * 2.2, 0.72), 0.014, mat(DARK), name="horn")
    for y in (-0.08, 0.0, 0.08):
        rod((-0.12, y, 0.34), (-0.18, y, 0.5), 0.014, mat(DARK), name="spike")
    box((0.16, 0.02, 0.06), (0.2, 0.15, 0.26), mat(LIGHT, 0.3), 0.004, name="cleaver")


def commander(side):
    """The generic commander, for a commander without its own model: Vell's look for
    the player, Grist's for the enemy."""
    (commander_vell if side == 0 else commander_grist)(side)


WORK_LIGHT = "#3ddc6e"


def commander_mira(side):
    """Mira, the field engineer: a light frame, gas tanks and a parts pack on her back,
    a green work light on a boom over her head, a welding arm and a wrench."""
    leg(-0.05, 0.25, 0.04, (0.08, 0.05, 0.025), 0.016, mat(METAL))
    leg(0.05, 0.25, 0.04, (0.08, 0.05, 0.025), 0.016, mat(METAL))
    box((0.08, 0.14, 0.04), (0, 0, 0.24), mat(DARK), name="hips")
    # A tool belt with pouches.
    for y in (-0.075, 0.075):
        box((0.06, 0.03, 0.05), (0.02, y, 0.22), mat(OLIVE, 0.8), 0.006, name="pouch")
    box((0.13, 0.16, 0.17), (0.0, 0, 0.27), team(side), 0.03, name="chest")
    wear((0.0, 0, 0.27), (0.13, 0.16, 0.17), 3, 91 + side)
    star(0.068, 0.35, 0.055)
    box((0.09, 0.14, 0.03), (0.0, 0, 0.44), mat(METAL), 0.01, name="collar")
    sphere(0.055, (0.015, 0, 0.52), mat(LIGHT, 0.45), name="head")
    box((0.02, 0.075, 0.022), (0.06, 0, 0.52), glow(EYE), 0.006, name="goggles")
    for y in (-0.1, 0.1):
        box((0.07, 0.05, 0.035), (0.0, y, 0.415), team(side), 0.012, name="pauldron")
    # The pack: a frame of salvaged parts and two gas tanks.
    box((0.07, 0.15, 0.15), (-0.1, 0, 0.27), mat(RUST, 0.8), 0.012, name="pack")
    box((0.05, 0.08, 0.04), (-0.105, -0.03, 0.42), mat(OLIVE, 0.8), 0.008, name="parts")
    cylinder(0.03, 0.015, (-0.1, 0.045, 0.42), mat(DARK, 0.5), name="reel")
    for y in (-0.06, 0.06):
        cylinder(0.023, 0.19, (-0.15, y, 0.24), mat(RUST_LIGHT, 0.55), name="tank")
        cylinder(0.011, 0.025, (-0.15, y, 0.43), mat(DARK), name="valve")
    rod((-0.155, -0.06, 0.44), (0.0, -0.13, 0.4), 0.006, mat(DARK), name="hose")
    # The work light on its boom, over her head and a little forward.
    rod((-0.12, 0.06, 0.44), (-0.08, 0.07, 0.7), 0.011, mat(DARK), name="boom")
    sphere(0.016, (-0.08, 0.07, 0.7), mat(METAL), name="boom_joint")
    rod((-0.08, 0.07, 0.7), (0.06, 0.06, 0.73), 0.01, mat(DARK), name="boom")
    box((0.05, 0.055, 0.045), (0.07, 0.06, 0.7), mat(METAL), 0.008, name="lamp")
    sphere(0.028, (0.1, 0.06, 0.715), glow(WORK_LIGHT, 1.6), name="light")
    rod((0.08, 0.06, 0.715), (0.098, 0.06, 0.715), 0.034, mat(DARK), name="hood")
    # The welding arm (her right), forward, with the torch lit.
    sphere(0.03, (0.0, -0.105, 0.41), mat(METAL), name="shoulder")
    rod((0.0, -0.105, 0.41), (0.05, -0.12, 0.32), 0.017, mat(METAL), name="arm")
    rod((0.05, -0.12, 0.32), (0.15, -0.12, 0.33), 0.024, team(side), name="welder")
    rod((0.15, -0.12, 0.33), (0.22, -0.12, 0.3), 0.009, mat(DARK), name="torch")
    sphere(0.02, (0.23, -0.12, 0.295), glow("#d8f4ff", 9.0), name="flame")
    for dx, dz in ((0.03, 0.03), (0.04, -0.01), (0.015, -0.04)):
        rod((0.23, -0.12, 0.295), (0.23 + dx, -0.12 - 0.01, 0.295 + dz), 0.003, glow(EYE, 6.0), name="spark")
    # The other arm holds a big wrench.
    sphere(0.03, (0.0, 0.105, 0.41), mat(METAL), name="shoulder")
    rod((0.0, 0.105, 0.41), (0.04, 0.12, 0.31), 0.016, mat(METAL), name="arm")
    rod((0.04, 0.12, 0.31), (0.1, 0.12, 0.25), 0.015, mat(METAL), name="forearm")
    rod((0.08, 0.13, 0.2), (0.13, 0.13, 0.34), 0.01, mat(LIGHT, 0.35), name="wrench")
    box((0.045, 0.02, 0.03), (0.135, 0.13, 0.34), mat(LIGHT, 0.35), 0.004, name="jaw")


def commander_okon(side):
    """Okon, the artillery chief: broad and heavy-shouldered, twin mortar tubes on his
    back and a tall mast with a rangefinder."""
    leg(-0.09, 0.24, 0.04, (0.12, 0.07, 0.03), 0.027, mat(METAL))
    leg(0.09, 0.24, 0.04, (0.12, 0.07, 0.03), 0.027, mat(METAL))
    box((0.12, 0.26, 0.05), (0, 0, 0.23), mat(DARK), name="hips")
    box((0.2, 0.32, 0.2), (0.0, 0, 0.27), team(side), 0.03, name="chest")
    wear((0.0, 0, 0.27), (0.2, 0.32, 0.2), 5, 101 + side)
    star(0.103, 0.36, 0.07)
    box((0.16, 0.3, 0.04), (-0.01, 0, 0.47), mat(METAL), 0.015, name="collar")
    box((0.1, 0.13, 0.07), (0.04, 0, 0.5), mat(LIGHT, 0.45), 0.02, name="head")
    # A big targeting lens over one eye.
    rod((0.085, -0.03, 0.535), (0.105, -0.03, 0.535), 0.024, mat(DARK), name="lens_ring")
    sphere(0.019, (0.105, -0.03, 0.535), glow(EYE, 5.0), name="lens")
    box((0.012, 0.035, 0.012), (0.091, 0.035, 0.53), glow(EYE), name="eye")
    # The mortars on his back: two fat tubes, near upright, on a cradle.
    box((0.1, 0.3, 0.07), (-0.13, 0, 0.32), mat(DARK), 0.01, name="cradle")
    for y in (-0.085, 0.085):
        rod((-0.15, y, 0.34), (-0.1, y, 0.66), 0.045, mat(METAL), name="mortar")
        rod((-0.105, y, 0.63), (-0.098, y, 0.68), 0.052, mat(DARK), name="muzzle")
        rod((-0.155, y, 0.34), (-0.15, y, 0.38), 0.055, mat(RUST, 0.8), name="breech")
    for y in (-0.03, 0.03):
        rod((-0.2, y, 0.3), (-0.2, y, 0.42), 0.017, mat(RUST_LIGHT, 0.6), name="shell")
    # The mast and the rangefinder.
    rod((-0.14, 0.0, 0.39), (-0.14, 0.0, 0.9), 0.011, mat(DARK), name="mast")
    rod((-0.14, -0.11, 0.9), (-0.14, 0.11, 0.9), 0.022, mat(LIGHT, 0.45), name="rangefinder")
    box((0.06, 0.06, 0.05), (-0.14, 0.0, 0.875), team(side), 0.01, name="rf_body")
    for y in (-0.11, 0.11):
        rod((-0.14, y, 0.9), (-0.1, y, 0.9), 0.026, mat(DARK), name="rf_hood")
        sphere(0.016, (-0.095, y, 0.9), glow(EYE, 3.5), name="rf_lens")
    rod((-0.14, 0.03, 0.92), (-0.15, 0.03, 1.02), 0.004, mat(DARK), name="whip")
    sphere(0.011, (-0.15, 0.03, 1.02), glow("#ff4a3a", 3.0), name="tip")
    # Broad arms; one holds a range card (a slate).
    for y in (-0.2, 0.2):
        box((0.15, 0.1, 0.07), (0.0, y, 0.42), team(side), 0.02, name="pauldron")
        rod((0.0, y, 0.42), (0.05, y * 1.04, 0.3), 0.028, mat(METAL), name="arm")
        rod((0.05, y * 1.04, 0.3), (0.13, y, 0.26), 0.025, mat(METAL), name="forearm")
        box((0.06, 0.07, 0.06), (0.15, y, 0.22), mat(DARK, 0.6), 0.015, name="fist")
    box((0.09, 0.015, 0.07), (0.17, 0.235, 0.25), mat(OLIVE, 0.7), 0.004, name="slate")


SHIELD = "#4a4e55"


def commander_brann(side):
    """Brann, the shield bearer: very heavy and squat, a tower shield on his right arm,
    a piston maul on his left."""
    leg(-0.11, 0.16, 0.03, (0.14, 0.09, 0.04), 0.038, mat(METAL))
    leg(0.11, 0.16, 0.03, (0.14, 0.09, 0.04), 0.038, mat(METAL))
    box((0.14, 0.3, 0.05), (0, 0, 0.15), mat(DARK), name="hips")
    box((0.26, 0.36, 0.2), (0.0, 0, 0.18), team(side), 0.04, name="chest")
    wear((0.0, 0, 0.18), (0.26, 0.36, 0.2), 6, 111 + side)
    star(0.133, 0.27, 0.08)
    box((0.22, 0.4, 0.06), (-0.01, 0, 0.38), mat(METAL), 0.02, name="shoulders")
    # A helm sunk between raised collar plates.
    box((0.1, 0.12, 0.08), (0.04, 0, 0.42), mat(LIGHT, 0.45), 0.02, name="head")
    box((0.012, 0.09, 0.014), (0.092, 0, 0.47), glow(EYE), name="visor")
    box((0.06, 0.02, 0.07), (0.03, 0, 0.5), team(side), 0.006, name="ridge")
    for y in (-0.085, 0.085):
        box((0.12, 0.03, 0.1), (0.0, y, 0.42), mat(METAL), 0.01, name="gorget")
    for y in (-0.08, 0.08):
        rod((-0.13, y, 0.22), (-0.14, y, 0.44), 0.022, mat(DARK), name="exhaust")
    # The maul arm (his left).
    sphere(0.06, (0.0, 0.22, 0.38), team(side), name="shoulder")
    rod((0.0, 0.22, 0.38), (0.05, 0.24, 0.26), 0.034, mat(METAL), name="arm")
    rod((0.05, 0.24, 0.26), (0.14, 0.24, 0.2), 0.03, mat(METAL), name="forearm")
    rod((0.14, 0.24, 0.12), (0.14, 0.24, 0.3), 0.012, mat(DARK), name="haft")
    box((0.08, 0.08, 0.07), (0.14, 0.24, 0.29), mat(DARK, 0.6), 0.015, name="maul")
    # The shield arm (his right), and the tower shield turned to cover his front.
    sphere(0.06, (0.0, -0.22, 0.38), team(side), name="shoulder")
    rod((0.0, -0.22, 0.38), (0.06, -0.25, 0.27), 0.034, mat(METAL), name="arm")

    def shield():
        box((0.04, 0.3, 0.5), (0, 0, 0), mat(SHIELD, 0.55), 0.02, name="shield")
        box((0.008, 0.07, 0.42), (0.022, 0, 0.04), team(side), 0.0, name="band")
        box((0.01, 0.31, 0.03), (0.022, 0, 0.465), mat(DARK, 0.5), 0.004, name="rim")
        box((0.01, 0.31, 0.03), (0.022, 0, 0.005), mat(DARK, 0.5), 0.004, name="rim")
        for z in (0.12, 0.25, 0.38):
            for y in (-0.11, 0.11):
                sphere(0.01, (0.024, y, z), mat(LIGHT, 0.4), name="rivet")
        box((0.006, 0.08, 0.1), (0.022, -0.09, 0.2), mat(RUST, 0.95), 0.0, name="rust")
        box((0.006, 0.06, 0.07), (0.022, 0.1, 0.33), mat(RUST, 0.95), 0.0, name="rust")
    placed(shield, (0.15, -0.27, 0.02), -35)

VISOR_COLD = "#bfeaff"
PLATE_DARK = "#3a3d43"


def commander_sable(side):
    """Sable, the warlord of the Hollow City: tall and armoured, a long coat of plates
    hanging to her knees, a high collar, a smooth helm with one cold visor slit, and a
    heavy rifle held across her (no horns, unlike Grist)."""
    leg(-0.06, 0.3, 0.045, (0.1, 0.055, 0.03), 0.022, mat(METAL))
    leg(0.06, 0.3, 0.045, (0.1, 0.055, 0.03), 0.022, mat(METAL))
    box((0.1, 0.17, 0.05), (0, 0, 0.29), mat(DARK), name="hips")
    box((0.15, 0.2, 0.2), (0.0, 0, 0.33), team(side), 0.025, name="chest")
    wear((0.0, 0, 0.33), (0.15, 0.2, 0.2), 3, 121 + side)
    star(0.078, 0.42, 0.065)
    # The coat: two tiers of plates in her colour hung around her back and sides, open at
    # the front, flaring out toward a dark hem.
    for tier, (z, h, r, w) in enumerate(((0.2, 0.15, 0.11, 0.075), (0.06, 0.17, 0.135, 0.085))):
        for ang in range(75 + tier * 0, 286, 30):

            def plate(h=h, w=w, ang=ang, tier=tier):
                b = box((0.016, w, h), (0, 0, 0), team(side), 0.005, name="coat")
                hem = box((0.02, w, 0.022), (0, 0, 0), mat(PLATE_DARK, 0.6), 0.004, name="hem")
                hem.parent = b
                rivet = sphere(0.006, (0.009, 0, h - 0.018), mat(DARK, 0.5), name="bolt")
                rivet.parent = b
                if (ang // 30 + tier) % 3 == 0:
                    patch = box((0.004, w * 0.45, h * 0.35), (0.009, w * 0.15, h * 0.3), mat(RUST, 0.95), 0.0, name="rust")
                    patch.parent = b
                b.rotation_euler = (0, -0.18, 0)
            placed(plate, (r * math.cos(math.radians(ang)) - 0.015, r * math.sin(math.radians(ang)), z), ang)
    box((0.05, 0.24, 0.035), (-0.02, 0, 0.345), mat(DARK, 0.6), 0.008, name="belt")
    # The high collar, up to the jaw on both sides and behind.
    box((0.12, 0.2, 0.04), (-0.01, 0, 0.53), mat(METAL), 0.012, name="collar")
    for y in (-0.075, 0.075):
        box((0.1, 0.03, 0.09), (-0.01, y, 0.55), team(side), 0.008, name="gorget")
    box((0.03, 0.15, 0.1), (-0.06, 0, 0.55), team(side), 0.008, name="gorget")
    # The helm: tall and smooth, one cold slit across it.
    box((0.095, 0.1, 0.12), (0.015, 0, 0.57), mat(LIGHT, 0.4), 0.025, name="helm")
    box((0.012, 0.085, 0.012), (0.064, 0, 0.63), glow(VISOR_COLD, 5.0), name="visor")
    box((0.1, 0.06, 0.02), (0.0, 0, 0.69), mat(METAL, 0.5), 0.008, name="helm_ridge")
    # Layered pauldrons.
    for y in (-0.14, 0.14):
        box((0.13, 0.08, 0.05), (0.0, y, 0.47), team(side), 0.018, name="pauldron")
        box((0.11, 0.07, 0.04), (0.0, y * 1.07, 0.43), mat(PLATE_DARK, 0.6), 0.012, name="pauldron")
    # The heavy rifle, held across her right side, barrel forward.
    gy = 0.12
    box((0.2, 0.045, 0.055), (0.07, gy, 0.33), mat(DARK, 0.55), 0.01, name="rifle")
    box((0.08, 0.035, 0.045), (-0.06, gy, 0.32), mat(OLIVE, 0.7), 0.008, name="stock")
    rod((0.17, gy, 0.36), (0.36, gy, 0.37), 0.014, mat(METAL, 0.45), name="barrel")
    rod((0.34, gy, 0.37), (0.38, gy, 0.372), 0.02, mat(DARK), name="muzzle")
    box((0.04, 0.03, 0.08), (0.08, gy, 0.25), mat(DARK, 0.6), 0.006, name="magazine")
    rod((0.03, gy, 0.405), (0.13, gy, 0.405), 0.013, mat(DARK), name="scope")
    sphere(0.01, (0.135, gy, 0.405), glow(VISOR_COLD, 3.0), name="scope_lens")
    # Arms: the right on the grip, the left reaching across to the fore-end.
    rod((0.0, 0.14, 0.47), (0.03, 0.15, 0.37), 0.02, mat(METAL), name="arm")
    rod((0.03, 0.15, 0.37), (0.06, gy, 0.33), 0.018, mat(METAL), name="forearm")
    rod((0.0, -0.14, 0.47), (0.06, -0.13, 0.38), 0.02, mat(METAL), name="arm")
    rod((0.06, -0.13, 0.38), (0.17, gy - 0.03, 0.35), 0.018, mat(METAL), name="forearm")


FURNACE = "#ff7a1a"
FROST = "#e4eef5"
ICE = "#b8d6e8"


def cone(r, at, tip, material, name="cone"):
    """A cone from a base of radius r at `at` to a point at `tip` (an icicle, a claw)."""
    from mathutils import Vector
    a, b = Vector(at), Vector(tip)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=0.0, depth=d.length, location=(a + b) / 2, vertices=10)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(material)
    return obj


def slab(size, at, rot, material, bevel=0.006, name="plate"):
    """A box of `size` (its base centre at the origin) moved to `at` and turned by `rot`
    (x, y, z radians): a plate hung at an angle."""
    obj = box(size, (0, 0, 0), material, bevel, name=name)
    obj.location = at
    obj.rotation_euler = rot
    return obj


def commander_marrow(side):
    """Marrow, the siege engine of the Boneyard: bigger than the other commanders, hunched
    and gaunt on long bird-like legs, built of mismatched salvaged plates, a furnace
    glowing through an open ribcage, a frost-rimed hood over a low head with cold eyes,
    and one long claw arm reaching down in front (no horns)."""
    rng = random.Random(131 + side)
    # Long, thin legs: hip, a knee forward, a hock back, a splayed foot with toes.
    for y in (-0.1, 0.1):
        hip, knee, hock, ankle = (-0.1, y, 0.38), (0.02, y * 1.2, 0.24), (-0.09, y * 1.3, 0.1), (-0.05, y * 1.3, 0.03)
        rod(hip, knee, 0.02, mat(METAL), name="thigh")
        rod(knee, hock, 0.017, mat(DARK), name="shin")
        rod(hock, ankle, 0.015, mat(METAL), name="tarsus")
        sphere(0.03, knee, mat(DARK), name="knee")
        sphere(0.022, hock, mat(METAL), name="hock")
        slab((0.1, 0.03, 0.09), (-0.03, y * 1.18, 0.27), (0, -0.9, 0), team(side), name="thigh_plate")
        for dy in (-0.03, 0.0, 0.03):
            cone(0.012, (-0.04, y * 1.3 + dy, 0.02), (0.06, y * 1.3 + dy * 1.6, 0.008), mat(DARK, 0.5), name="toe")
        cone(0.012, (-0.06, y * 1.3, 0.02), (-0.12, y * 1.3, 0.008), mat(DARK, 0.5), name="spur")
    # The pelvis and a spine that bends forward and down: the hunch.
    box((0.12, 0.22, 0.06), (-0.1, 0, 0.35), mat(DARK), 0.012, name="pelvis")
    spine = [(-0.12, 0, 0.38), (-0.1, 0, 0.55), (-0.02, 0, 0.68), (0.1, 0, 0.66), (0.18, 0, 0.58)]
    for a, b in zip(spine, spine[1:]):
        rod(a, b, 0.024, mat(METAL), name="spine")
        sphere(0.03, b, mat(DARK), name="vertebra")
    # The furnace in the chest, and the ribs around it (the glow shows between them).
    sphere(0.08, (-0.01, 0, 0.49), glow(FURNACE, 2.2), name="furnace")
    sphere(0.04, (0.03, 0, 0.49), glow("#ffb04a", 3.5), name="furnace_core")
    for i, z in enumerate((0.62, 0.56, 0.5, 0.44, 0.39)):
        for y in (-1, 1):
            back = (-0.08 + 0.02 * i, 0, z + 0.03)
            mid = (-0.03 + 0.02 * i, y * 0.12, z - 0.01)
            front = (0.07 - 0.005 * i, y * 0.065, z - 0.05)
            rod(back, mid, 0.011, mat(LIGHT if i % 2 else METAL, 0.5), name="rib")
            rod(mid, front, 0.01, mat(LIGHT if i % 2 else METAL, 0.5), name="rib")
    # The breastbone, with the commander's star on it.
    slab((0.03, 0.045, 0.2), (0.08, 0, 0.36), (0, -0.25, 0), mat(PLATE_DARK, 0.6), name="sternum")
    box((0.02, 0.055, 0.055), (0.1, 0, 0.46), glow(GOLD, 2.5), name="star")
    # A dark core behind the furnace gives the body its bulk.
    box((0.08, 0.18, 0.24), (-0.07, 0, 0.39), mat(DARK, 0.7), 0.02, name="core")
    # The carapace: mismatched salvage plates shingled along the hunched spine, the upper
    # ones rimed with frost along their top edges.
    paints = [team(side), mat(RUST, 0.85), team(side), mat(METAL, 0.6), mat(OLIVE, 0.8)]
    for i, (a, b) in enumerate(zip(spine, spine[1:])):
        dx, dz = b[0] - a[0], b[2] - a[2]
        length = math.hypot(dx, dz)
        nx, nz = -dz / length, dx / length
        mid = ((a[0] + b[0]) / 2 + nx * 0.025, (a[2] + b[2]) / 2 + nz * 0.025)
        width = (0.3, 0.32, 0.3, 0.2)[i]
        p = box((length * 1.35, width, 0.03), (0, 0, 0), paints[i], 0.008, name="shingle")
        p.location = (mid[0] - length * 0.12 * dx / length, rng.uniform(-0.012, 0.012), mid[1] - length * 0.12 * dz / length)
        p.rotation_euler = (rng.uniform(-0.06, 0.06), -math.atan2(dz, dx), rng.uniform(-0.08, 0.08))
        if i in (1, 2, 3):
            rime = box((length * 0.35, width * 0.92, 0.01), (length * 0.38, 0, 0.03), mat(FROST, 0.9), 0.003, name="rime")
            rime.parent = p
        for k in range(3):
            bolt = sphere(0.007, (rng.uniform(-0.4, 0.4) * length, rng.uniform(-0.4, 0.4) * width, 0.03), mat(DARK, 0.5), name="bolt")
            bolt.parent = p
    # Flank plates hung down each side, odd sizes and colours, the front left open.
    flanks = [((0.13, 0.025, 0.15), (-0.12, -0.16, 0.42), (0.18, 0, 0.0), team(side)),
              ((0.1, 0.025, 0.12), (-0.02, -0.165, 0.5), (0.22, 0.15, 0.05), mat(OLIVE, 0.8)),
              ((0.12, 0.025, 0.16), (-0.12, 0.16, 0.41), (-0.18, 0, 0.0), mat(RUST_LIGHT, 0.8)),
              ((0.1, 0.025, 0.11), (-0.02, 0.165, 0.51), (-0.22, -0.12, -0.05), team(side))]
    for size, at, rot, m in flanks:
        slab(size, at, rot, m, name="flank")
    # Two flue pipes up out of the hump, the furnace's breath glowing at the tops.
    for y, h in ((-0.05, 0.86), (0.06, 0.8)):
        rod((-0.1, y, 0.62), (-0.13, y, h), 0.02, mat(DARK), name="flue")
        rod((-0.13, y, h - 0.02), (-0.132, y, h + 0.01), 0.026, mat(RUST, 0.8), name="flue_lip")
        sphere(0.016, (-0.132, y, h + 0.005), glow(FURNACE, 6.0), name="ember")
    # The head, low and forward under the hood, with two cold eyes.
    box((0.09, 0.08, 0.06), (0.22, 0, 0.53), mat(DARK, 0.6), 0.015, name="skull")
    box((0.06, 0.07, 0.03), (0.24, 0, 0.5), mat(METAL, 0.5), 0.008, name="jaw")
    for y in (-0.022, 0.022):
        sphere(0.012, (0.265, y, 0.565), glow("#bfeaff", 7.0), name="eye")
    # The hood: a cowl of plates over the head, its top rimed and hung with icicles.
    hood = [((0.17, 0.15, 0.02), (0.16, 0, 0.63), (0, 0.32, 0), mat(PLATE_DARK, 0.6)),
            ((0.15, 0.02, 0.12), (0.2, -0.075, 0.52), (0.15, 0.25, 0), team(side)),
            ((0.15, 0.02, 0.12), (0.2, 0.075, 0.52), (-0.15, 0.25, 0), team(side))]
    for size, at, rot, m in hood:
        slab(size, at, rot, m, name="hood")
    slab((0.15, 0.13, 0.014), (0.165, 0, 0.645), (0, 0.32, 0), mat(FROST, 0.9), name="rime")
    for y in (-0.06, -0.02, 0.03, 0.065):
        cone(0.009, (0.245, y, 0.59), (0.25, y, 0.55 - rng.uniform(0, 0.02)), mat(ICE, 0.2), name="icicle")
    # The long claw arm (its right): shoulder, a long upper arm, a longer forearm reaching
    # forward and down, three hooked fingers near the ground.
    sh, el, wr = (0.06, -0.15, 0.6), (0.16, -0.21, 0.4), (0.33, -0.17, 0.2)
    sphere(0.045, sh, team(side), name="shoulder")
    slab((0.12, 0.09, 0.03), (0.05, -0.16, 0.64), (0.4, 0, 0), mat(RUST, 0.85), name="pauldron")
    rod(sh, el, 0.022, mat(METAL), name="upper_arm")
    sphere(0.028, el, mat(DARK), name="elbow")
    rod(el, wr, 0.019, mat(METAL), name="forearm")
    slab((0.16, 0.025, 0.05), (0.23, -0.21, 0.31), (0.0, 0.85, -0.12), team(side), name="vambrace")
    sphere(0.026, wr, mat(DARK), name="wrist")
    for dy, reach in ((-0.04, 0.0), (0.0, 0.03), (0.04, 0.0)):
        mid = (wr[0] + 0.07 + reach, wr[1] + dy, wr[2] - 0.06)
        rod(wr, mid, 0.009, mat(LIGHT, 0.4), name="finger")
        cone(0.01, mid, (mid[0] + 0.05, mid[1], 0.03), mat(DARK, 0.4), name="talon")
    # The other arm: a short, withered one folded in, ending in a hook.
    rod((0.02, 0.14, 0.58), (0.06, 0.17, 0.46), 0.015, mat(METAL), name="arm")
    rod((0.06, 0.17, 0.46), (0.13, 0.13, 0.43), 0.013, mat(METAL), name="forearm")
    cone(0.012, (0.13, 0.13, 0.43), (0.16, 0.12, 0.37), mat(DARK, 0.4), name="hook")


def lancer(side):
    """Anti-armour infantry: a lean walker shouldering a long shaped-charge lance."""
    leg(-0.05, 0.18, 0.03, (0.08, 0.05, 0.025), 0.017, mat(METAL))
    leg(0.05, 0.18, 0.03, (0.08, 0.05, 0.025), 0.017, mat(METAL))
    box((0.12, 0.15, 0.15), (0.0, 0, 0.17), team(side), 0.02, name="torso")
    wear((0.0, 0, 0.17), (0.12, 0.15, 0.15), 3, 61 + side)
    box((0.09, 0.13, 0.03), (0.0, 0, 0.32), mat(METAL), name="collar")
    box((0.08, 0.08, 0.07), (0.01, 0, 0.35), mat(LIGHT, 0.45), 0.015, name="head")
    box((0.01, 0.06, 0.014), (0.051, 0, 0.385), glow(EYE), name="visor")
    # The lance on its right shoulder, pointing forward and a little up, with a warhead.
    rod((-0.16, 0.1, 0.3), (0.22, 0.1, 0.38), 0.016, mat(OLIVE, 0.7), name="lance")
    sphere(0.03, (0.24, 0.1, 0.385), mat(RUST_LIGHT, 0.6), name="warhead")
    rod((-0.18, 0.1, 0.296), (-0.13, 0.1, 0.306), 0.024, mat(DARK), name="vent")
    rod((0.0, 0.1, 0.28), (0.07, 0.1, 0.3), 0.014, mat(METAL), name="arm")
    rod((0.0, -0.1, 0.28), (0.05, -0.1, 0.17), 0.014, mat(METAL), name="arm")
    box((0.05, 0.1, 0.1), (-0.09, 0, 0.18), mat(RUST, 0.8), 0.01, name="pack")


def flyer(side):
    """A gun drone: a body slung between four rotors, hovering, a gun underneath."""
    z = 0.3
    box((0.24, 0.18, 0.09), (0, 0, z), team(side), 0.03, name="body")
    wear((0, 0, z), (0.24, 0.18, 0.09), 2, 71 + side)
    box((0.09, 0.11, 0.04), (0.07, 0, z + 0.08), mat(LIGHT, 0.45), 0.012, name="dome")
    sphere(0.022, (0.125, 0, z + 0.045), glow(EYE, 4.0), name="eye")
    for x in (-0.15, 0.15):
        for y in (-0.15, 0.15):
            rod((0, 0, z + 0.06), (x, y, z + 0.08), 0.012, mat(METAL), name="strut")
            cylinder(0.024, 0.035, (x, y, z + 0.065), team(side), name="motor")
            cylinder(0.065, 0.005, (x, y, z + 0.1), mat("#3a3d42", 0.4), name="rotor")
    rod((0.02, 0, z - 0.02), (0.18, 0, z - 0.05), 0.014, mat(DARK), name="gun")
    box((0.06, 0.05, 0.03), (0.0, 0, z - 0.04), mat(METAL), name="mount")


def mender(side):
    """A repair drone: a round hovering body with two tool arms and a green work light."""
    z = 0.14
    sphere(0.115, (0, 0, z + 0.09), team(side), name="body")
    cylinder(0.12, 0.03, (0, 0, z + 0.05), mat(METAL), name="skirt")
    cylinder(0.065, 0.02, (0, 0, z + 0.01), glow("#7dffb0", 1.5), name="thruster")
    sphere(0.036, (0.095, 0, z + 0.12), glow("#7dffb0", 3.0), name="lens")
    box((0.08, 0.07, 0.05), (-0.09, 0, z + 0.15), mat(RUST, 0.8), 0.01, name="parts")
    for y in (-0.12, 0.12):
        rod((0.0, y * 0.8, z + 0.1), (0.15, y, z + 0.06), 0.014, mat(METAL), name="arm")
        rod((0.15, y, z + 0.06), (0.2, y, z + 0.0), 0.011, mat(DARK), name="tool")
    rod((-0.02, 0, z + 0.2), (-0.05, 0.02, z + 0.34), 0.006, mat(DARK), name="aerial")
    sphere(0.013, (-0.05, 0.02, z + 0.345), glow("#7dffb0", 3.0), name="tip")


def siege(side):
    """A siege walker: a gun platform on four heavy legs, a very long barrel."""
    for x in (-0.13, 0.13):
        for y in (-0.13, 0.13):
            rod((x * 0.6, y * 0.6, 0.27), (x * 1.3, y * 1.3, 0.2), 0.028, mat(METAL), name="thigh")
            rod((x * 1.3, y * 1.3, 0.2), (x * 1.25, y * 1.25, 0.03), 0.026, mat(METAL), name="shin")
            sphere(0.034, (x * 1.3, y * 1.3, 0.2), mat(DARK), name="knee")
            box((0.08, 0.08, 0.03), (x * 1.25, y * 1.25, 0.0), mat(DARK, 0.7), name="foot")
    box((0.34, 0.26, 0.13), (0, 0, 0.24), team(side), 0.03, name="hull")
    wear((0, 0, 0.24), (0.34, 0.26, 0.13), 5, 81 + side)
    box((0.22, 0.2, 0.1), (-0.04, 0, 0.37), mat(METAL), 0.02, name="turret")
    box((0.06, 0.22, 0.04), (-0.16, 0, 0.4), mat(RUST, 0.8), name="ammo")
    sphere(0.02, (0.075, -0.07, 0.43), glow(EYE, 3.0), name="sight")
    rod((0.0, 0, 0.42), (0.2, 0, 0.5), 0.045, mat(METAL), name="sleeve")
    rod((0.0, 0, 0.42), (0.46, 0, 0.6), 0.028, mat(LIGHT, 0.45), name="barrel")
    rod((0.43, 0, 0.59), (0.49, 0, 0.615), 0.04, mat(DARK), name="muzzle")


MODELS = {
    "scavenger": scavenger,
    "scout": scout,
    "brawler": brawler,
    "artillery": artillery,
    "commander": commander,
    "lancer": lancer,
    "flyer": flyer,
    "mender": mender,
    "siege": siege,
    # Each commander's own model, in both sides' colours (units["commander_<id>"]).
    "commander_vell": commander_vell,
    "commander_mira": commander_mira,
    "commander_okon": commander_okon,
    "commander_brann": commander_brann,
    "commander_grist": commander_grist,
    "commander_sable": commander_sable,
    "commander_marrow": commander_marrow,
}


def render_headings(name):
    """Renders the current model at the four headings: <name>_0.png .. <name>_3.png."""
    root = K._group()
    entry = {"files": [], "top": []}
    for k in range(HEADINGS):
        root.rotation_euler = (0, 0, -math.pi / 2 * k)
        bpy.context.view_layer.update()
        path = os.path.join(OUT, f"{name}_{k}.png")
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        entry["files"].append(os.path.basename(path))
        entry["top"].append(K._top_px(path))
    return entry


def main():
    os.makedirs(OUT, exist_ok=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    manifest_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    manifest.update({
        "_comment": "Made by art_src/robots.py. canvas/anchor/half_tile_px place each sprite on the board (the anchor is the point under the robot's centre, on the tile top). units[type][side].files[k] faces heading k (k x 90 degrees from board +x toward board +y); top[k] is how far above the anchor the highest pixel is.",
        "canvas": list(K.CANVAS), "anchor": list(K.ANCHOR), "half_tile_px": K.HALF_TILE_PX})
    units = manifest.setdefault("units", {})
    for name, build in MODELS.items():
        if argv and name not in argv:
            continue
        units[name] = []
        for side in (0, 1):
            K.reset()
            bpy.context.scene.cycles.samples = 32
            build(side)
            units[name].append(render_headings(f"{name}_{side}"))
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)


main()
