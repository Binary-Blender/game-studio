"""Grader: an old road-paving bot that has paved the same kilometre for 38
years. School-bus yellow, treads, a grader blade, a friendly headlight face,
a smokestack, and a traffic cone worn like a hat."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, tube  # noqa: E402

rig.begin(seed=43)
YEL, YEL_LO, DARK, CHROME = "#e3b23c", "#c8962a", "#2a2a28", "#b9c0c3"
root = pivot("root", (0, 0, 0))

wheels = []
for y in (-0.42, 0.42):
    box("track", (1.5, 0.26, 0.42), (0, y, 0.23), M(DARK), root, bevel=0.15)
    for k in range(4):
        w = pivot("wheel", (-0.5 + k * 0.33, y - 0.12 * (1 if y < 0 else -1), 0.23), root)
        cyl("roadwheel", 0.12, 0.04, (-0.5 + k * 0.33, y - 0.135 * (1 if y < 0 else -1), 0.23), M("#4a4d4b"), w,
            rot=(math.pi / 2, 0, 0))
        box("spoke", (0.2, 0.045, 0.03), (-0.5 + k * 0.33, y - 0.16 * (1 if y < 0 else -1), 0.23), M(CHROME), w)
        wheels.append(w)
    for k in range(12):
        box("cleat", (0.05, 0.27, 0.025), (-0.66 + k * 0.12, y, 0.012), M("#3c3c39"), root)

body = pivot("body", (0, 0, 0.45), root)
chassis = box("chassis", (1.6, 0.9, 0.5), (0, 0, 0.7), M(YEL), body, bevel=0.07)
box("hood", (0.55, 0.8, 0.3), (0.55, 0, 1.08), M(YEL), body, bevel=0.08)
rig.diamond("road_sign", (-0.25, -0.456, 0.68), 0.22, M("#2a2a28"), body)
rig.diamond("road_sign_in", (-0.25, -0.459, 0.68), 0.16, M("#e3b23c"), body)
rig.bars("road_lane", (-0.25, -0.462, 0.68), 1, 0.11, M("#2a2a28"), body)
rig.bars("unit_no", (0.12, -0.456, 0.66), 3, 0.12, M("#2a2a28"), body)   # No. III
rig.weather(chassis, body, faces=("-Y",), rust=4, base="#f0c860", scuffs=4)
rig.streaks(chassis, body, "-Y", n=3, length=0.25)
rig.rivets(chassis, body, "-Y", nu=6, nv=2, r=0.014, color="#8a6a20", inset=0.05)
# the face: grille mouth and headlight eyes on the front
box("grille", (0.04, 0.5, 0.22), (0.81, 0, 0.66), M("#2c2c2a"), body, bevel=0.02)
for k in range(5):
    box("grille_bar", (0.045, 0.46, 0.018), (0.815, 0, 0.58 + k * 0.04), M(CHROME), body)
lids = []
for y in (-0.24, 0.24):
    cyl("lamp_rim", 0.11, 0.06, (0.81, y, 0.92), M(CHROME), body, rot=(0, math.pi / 2, 0))
    sphere("lamp", 0.085, (0.83, y, 0.92), G("#ffe2a0", 2.6), body, scale=(0.5, 1, 1))
    lid = pivot("lid", (0.84, y, 1.01), body)
    box("lid_plate", (0.05, 0.23, 0.07), (0.85, y, 0.99), M(YEL_LO), lid, bevel=0.01, rot=(0, 0, 0))
    lids.append(lid)
# blade
blade = pivot("blade", (0.85, 0, 0.42), body)
rig.prism("blade_plate", [(0.9, 0.0), (1.08, 0.04), (1.12, 0.3), (1.02, 0.42), (0.98, 0.3), (0.98, 0.06)], 1.3,
          (0, 0, 0), M("#5a5d5f"), blade, bevel=0.01)
rig.hazard("blade_stripes", (1.0, 0.07), (1.065, -0.66, 0.26), blade, n=9)
tube("blade_arm", (0.7, -0.35, 0.55), (1.0, -0.35, 0.3), 0.04, M(DARK), blade)
tube("blade_arm2", (0.7, 0.35, 0.55), (1.0, 0.35, 0.3), 0.04, M(DARK), blade)
# cab with cone hat and stack
cab = box("cab", (0.6, 0.7, 0.55), (-0.3, 0, 1.22), M(YEL), body, bevel=0.06)
box("cab_window", (0.02, 0.5, 0.25), (0.005, 0, 1.3), M("#25323a"), body)
box("cab_window_side", (0.4, 0.02, 0.22), (-0.3, -0.355, 1.3), M("#25323a"), body)
box("glint", (0.08, 0.025, 0.12), (-0.38, -0.36, 1.33), M("#7d97a5"), body, rot=(0, 0.4, 0))
box("roof", (0.68, 0.78, 0.05), (-0.3, 0, 1.52), M(YEL_LO), body, bevel=0.02)
cone("cone_hat", 0.13, 0.025, 0.32, (-0.3, 0, 1.71), M("#e86a2a"), body)
for z in (1.65, 1.76):
    cyl("cone_band", 0.13 - (z - 1.55) * 0.33, 0.035, (-0.3, 0, z), M("#f3efe2"), body)
cyl("stack", 0.05, 0.4, (-0.62, 0.25, 1.45), M("#3a3a38"), body)
cyl("stack_cap", 0.065, 0.04, (-0.62, 0.25, 1.66), M("#2a2a28"), body)
puffs = [sphere("puff", 0.07 + 0.03 * k, (-0.62 - 0.05 * k, 0.25, 1.78 + 0.13 * k), M("#a9a59c", shadow=0.8), body)
         for k in range(3)]
puff_rest = [p.location.copy() for p in puffs]

L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    body.location.z += 0.008 * math.sin(4 * t)
    for k, p in enumerate(puffs):
        p.location.z += 0.05 * ((i + k) % n)
        s = 0.7 + 0.15 * ((i + k) % n)
        p.scale = (s, s, s)
    for lid in lids:
        lid.location.z -= 0.07 if i == 3 else 0.0


def walk(i, n):
    t = rig.phase(i, n)
    for w in wheels:
        w.rotation_euler.y = i * math.pi / 8
    body.location.z += 0.01 * abs(math.sin(2 * t))
    body.rotation_euler.y = 0.01 * math.sin(2 * t)
    for k, p in enumerate(puffs):
        p.location.x -= 0.08 * ((i + k) % n) / 2
        p.location.z += 0.04 * ((i + k) % n)


def talk(i, n):
    idle(i, n)
    body.location.z += 0.02 * (i % 2)
    for lid in lids:
        lid.location.z += 0.02 * (i % 2)


rig.render_character("grader", [("idle", 6, idle), ("walk", 8, walk), ("talk", 2, talk)], fps=10, yaw=28,
                     portrait=rig.above(0.5, exclude=("track", "cleat", "roadwheel", "spoke", "puff", "stack")),
                     portrait_yaw=50)
