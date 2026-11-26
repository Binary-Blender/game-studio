"""Rustline's robots: the scavenger, scout, brawler, artillery and the two commanders
(Vell and Grist), in each side's colours, rendered from four headings into art/units/,
plus art/units/manifest.json for scripts/board.gd.

    B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'C:\\dev\\game-studio\\games\\rustline\\art_src\\robots.py' [-- types...]

With types, only those are rendered (the manifest keeps the others).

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


def commander(side):
    """The commander: tall, armoured, a gold star on the chest. Vell wears a crest and
    a shoulder cannon; Grist is spikier, with horns and a cleaver arm."""
    leg(-0.07, 0.25, 0.05, (0.1, 0.06, 0.03), 0.024, mat(METAL))
    leg(0.07, 0.25, 0.05, (0.1, 0.06, 0.03), 0.024, mat(METAL))
    box((0.1, 0.18, 0.05), (0, 0, 0.24), mat(DARK), name="hips")
    box((0.17, 0.22, 0.2), (0.0, 0, 0.28), team(side), 0.025, name="chest")
    wear((0.0, 0, 0.28), (0.17, 0.22, 0.2), 4, 51 + side)
    box((0.02, 0.07, 0.07), (0.088, 0, 0.36), glow(GOLD, 2.5), name="star")
    box((0.12, 0.2, 0.04), (-0.01, 0, 0.48), mat(METAL), 0.015, name="collar")
    # A back plate, like a short cape.
    box((0.03, 0.22, 0.26), (-0.11, 0, 0.22), team(side), 0.01, name="cape")
    box((0.1, 0.11, 0.09), (0.02, 0, 0.53), mat(LIGHT, 0.45), 0.02, name="head")
    box((0.012, 0.08, 0.018), (0.072, 0, 0.575), glow(EYE), name="visor")
    for y in (-0.15, 0.15):
        box((0.13, 0.08, 0.06), (0.0, y, 0.43), team(side), 0.02, name="pauldron")
        rod((0.0, y, 0.43), (0.05, y * 1.05, 0.31), 0.022, mat(METAL), name="arm")
        rod((0.05, y * 1.05, 0.31), (0.13, y, 0.27), 0.02, mat(METAL), name="forearm")
    if side == 0:
        # Vell: a swept crest, an antenna and a shoulder cannon.
        box((0.14, 0.02, 0.05), (-0.01, 0, 0.62), team(side), 0.008, name="crest")
        rod((-0.03, 0.05, 0.6), (-0.07, 0.06, 0.76), 0.006, mat(DARK), name="antenna")
        rod((-0.02, 0.15, 0.48), (0.17, 0.15, 0.5), 0.022, mat(DARK), name="cannon")
        box((0.1, 0.07, 0.06), (-0.03, 0.15, 0.46), mat(METAL), 0.01, name="cannon_body")
    else:
        # Grist: horns, a spiked back and a cleaver.
        for y in (-0.045, 0.045):
            rod((0.0, y, 0.61), (-0.05, y * 2.2, 0.72), 0.014, mat(DARK), name="horn")
        for y in (-0.08, 0.0, 0.08):
            rod((-0.12, y, 0.34), (-0.18, y, 0.5), 0.014, mat(DARK), name="spike")
        box((0.16, 0.02, 0.06), (0.2, 0.15, 0.26), mat(LIGHT, 0.3), 0.004, name="cleaver")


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
