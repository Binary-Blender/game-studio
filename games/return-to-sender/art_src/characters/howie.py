"""Howie (H-9): an olive siege walker whose targeting broke. Drooping cannon with a
yellow wildflower growing out of the muzzle, one red slit eye, moss on his back."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, tube  # noqa: E402

rig.begin(seed=9)
OLIVE, OLIVE_HI, OLIVE_LO, IRON = "#5f6a43", "#6c774c", "#4b5436", "#3a3e2b"
CREAM = "#d8d2bc"

root = pivot("root", (0, 0, 0))

# --- legs (on the root, so the hull can bob without lifting the feet) ---
def leg(side):
    y = -0.4 if side == "n" else 0.4
    hip = pivot(f"hip_{side}", (0, y, 1.2), root)
    tube(f"thigh_{side}", (0, y, 1.2), (0.12, y, 0.66), 0.13, M(OLIVE_LO), hip)
    tube(f"piston_{side}", (-0.1, y - 0.1 * (1 if y < 0 else -1), 1.12), (0.05, y - 0.1 * (1 if y < 0 else -1), 0.72),
         0.03, M("#a9aea6"), hip)
    sphere(f"knee_{side}", 0.15, (0.12, y, 0.66), M(IRON), hip)
    cyl(f"knee_bolt_{side}", 0.05, 0.32, (0.12, y, 0.66), M("#8d8f74"), hip, rot=(math.pi / 2, 0, 0))
    knee = pivot(f"knee_{side}", (0.12, y, 0.66), hip)
    tube(f"shin_{side}", (0.12, y, 0.66), (0.02, y, 0.2), 0.11, M(OLIVE), knee)
    ankle = pivot(f"ankle_{side}", (0.02, y, 0.18), knee)
    box(f"foot_{side}", (0.58, 0.34, 0.14), (0.06, y, 0.08), M(IRON), ankle, bevel=0.04)
    box(f"toe_{side}", (0.16, 0.36, 0.1), (0.36, y, 0.06), M("#33372a"), ankle, bevel=0.03)
    sphere(f"ankle_ball_{side}", 0.09, (0.02, y, 0.18), M(IRON), ankle)
    return hip, knee, ankle


hip_f, knee_f, ankle_f = leg("f")
hip_n, knee_n, ankle_n = leg("n")

# --- hull ---
hull = pivot("hull", (0, 0, 1.25), root)
body = box("hull_box", (1.5, 1.1, 0.85), (0, 0, 1.6), M(OLIVE), hull, bevel=0.1)
for y in (-0.42, 0.42):
    sphere("hip_cover", 0.2, (0, y, 1.22), M(IRON), hull)
box("belly", (1.2, 0.9, 0.12), (0, 0, 1.17), M(IRON), hull, bevel=0.04)
front = box("front_plate", (0.06, 0.95, 0.62), (0.77, 0, 1.58), M(OLIVE_LO), hull, bevel=0.03)
side = box("side_plate", (1.12, 0.06, 0.56), (-0.05, -0.575, 1.6), M(OLIVE_HI), hull, bevel=0.025)
rig.rivets(side, hull, "-Y", nu=6, nv=2, r=0.016, color="#8d8f74", inset=0.05)
rig.seams(side, hull, "-Y", us=(0.36, 0.7))
rig.star("star", (0.12, -0.607, 1.65), 0.15, M("#cfc9b0"), hull)
text("stencil", "H", (-0.36, -0.608, 1.69), 0.2, M(CREAM), hull)   # H is symmetric, so it survives mirroring
rig.chevrons("rank", (-0.36, -0.608, 1.55), 0.17, 3, M(CREAM), hull)
rig.hazard("hazard", (1.1, 0.09), (-0.05, -0.61, 1.38), hull, n=11)
for x, z in [(0.33, 1.52), (0.41, 1.7), (-0.6, 1.75), (0.25, 1.82)]:
    cyl("hole", 0.022, 0.02, (x, -0.61, z), M("#151510"), hull, rot=(math.pi / 2, 0, 0))
    cyl("hole_rim", 0.034, 0.012, (x, -0.606, z), M("#8d8f74"), hull, rot=(math.pi / 2, 0, 0))
rig.weather(side, hull, faces=("-Y",), rust=4, base="#7b8558", scuffs=4, inset=0.08)
rig.weather(front, hull, faces=("+X",), rust=3, base="#7b8558", scuffs=2)
rig.streaks(side, hull, "-Y", n=4, length=0.35)
rig.streaks(front, hull, "+X", n=2, length=0.3)
# vents and a tool box on the back
for k in range(4):
    box("vent", (0.03, 0.4, 0.04), (-0.77, 0, 1.45 + k * 0.08), M("#2b2e22"), hull)
box("toolbox", (0.3, 0.5, 0.22), (-0.55, 0, 2.12), M(OLIVE_LO), hull, bevel=0.03)
# moss and grass on his back
for x, y, r in [(-0.2, -0.2, 0.18), (0.1, 0.25, 0.14), (-0.45, 0.1, 0.12), (0.3, -0.3, 0.1)]:
    sphere("moss", r, (x, y, 2.02), M("#6f8f3a"), hull, scale=(1, 1, 0.35))
for x, y in [(-0.25, -0.25), (-0.15, -0.3), (0.05, 0.2), (-0.4, 0.05)]:
    cone("grass", 0.025, 0.0, 0.14, (x, y, 2.1), M("#86a94a"), hull, verts=6)

# --- turret head ---
head = pivot("head", (0.35, 0, 2.0), hull)
turret = box("turret", (0.62, 0.56, 0.32), (0.35, 0, 2.15), M(OLIVE_LO), head, bevel=0.06)
box("brow", (0.12, 0.6, 0.06), (0.66, 0, 2.27), M(IRON), head, bevel=0.02)
box("slit", (0.03, 0.38, 0.075), (0.665, 0, 2.15), M("#1c0806"), head)
eye = box("eye", (0.035, 0.26, 0.038), (0.672, 0, 2.15), G("#ff4a36", 3.0), head)
cyl("hatch", 0.14, 0.05, (0.25, 0, 2.33), M(IRON), head)
rig.weather(turret, head, faces=("-Y",), rust=2, base="#62704a", scuffs=1, scale=0.8)
tube("antenna", (0.15, 0.16, 2.3), (0.08, 0.16, 2.6), 0.014, M("#5a5e48"), head)
tube("antenna_bent", (0.08, 0.16, 2.6), (-0.12, 0.16, 2.66), 0.014, M("#5a5e48"), head)

# --- the broken cannon and its flower ---
gun = pivot("gun", (0.78, 0, 1.62), hull)
box("mantlet", (0.16, 0.38, 0.32), (0.84, 0, 1.62), M(IRON), gun, bevel=0.04)
tip = (1.56, 0, 1.15)
tube("barrel", (0.84, 0, 1.62), tip, 0.08, M("#3d4130"), gun)
for k in (0.25, 0.5, 0.75):
    p = [0.84 + (tip[0] - 0.84) * k, 0, 1.62 + (tip[2] - 1.62) * k]
    tube("band", (p[0] - 0.02, 0, p[2] + 0.012), (p[0] + 0.02, 0, p[2] - 0.012), 0.092, M("#2b2e22"), gun)
tube("muzzle", (1.5, 0, 1.187), (1.62, 0, 1.11), 0.11, M("#2b2e22"), gun)
flower = pivot("flower", (1.62, 0, 1.13), gun)
tube("stem1", (1.62, 0, 1.13), (1.68, -0.01, 1.3), 0.012, M("#4f7f2e"), flower)
tube("stem2", (1.68, -0.01, 1.3), (1.65, -0.02, 1.46), 0.012, M("#4f7f2e"), flower)
sphere("leaf", 0.05, (1.72, -0.02, 1.27), M("#6fa043"), flower, scale=(1, 0.25, 0.45))
sphere("leaf2", 0.04, (1.6, -0.02, 1.36), M("#6fa043"), flower, scale=(1, 0.25, 0.45))
bloom = pivot("bloom", (1.65, -0.03, 1.49), flower)
for k in range(6):
    a = k * math.pi / 3
    sphere("petal", 0.046, (1.65 + 0.066 * math.cos(a), -0.03, 1.49 + 0.066 * math.sin(a)), M("#f2c94c", shadow=0.75),
           bloom, scale=(1, 0.35, 1))
sphere("bloom_core", 0.036, (1.65, -0.05, 1.49), M("#8a5a2b"), bloom)

# --- little claw arm under the near side ---
claw = pivot("claw", (0.45, -0.5, 1.3), hull)
tube("claw_arm", (0.45, -0.5, 1.3), (0.72, -0.56, 1.05), 0.045, M(OLIVE_LO), claw)
sphere("claw_joint", 0.06, (0.72, -0.56, 1.05), M(IRON), claw)
rig.prism("claw_a", [(0.7, 1.05), (0.86, 1.0), (0.9, 0.92), (0.8, 0.98)], 0.05, (0, -0.56, 0), M("#8d8f74"), claw)
rig.prism("claw_b", [(0.7, 1.03), (0.8, 0.9), (0.76, 0.86), (0.68, 0.98)], 0.05, (0, -0.56, 0), M("#8d8f74"), claw)

# --- animation -------------------------------------------------------------------
L = rig.keys


def legs(t, swing=0.3):
    hip_n.rotation_euler.y = swing * math.sin(t)
    hip_f.rotation_euler.y = -swing * math.sin(t)
    kn = 0.55 * max(0.0, -math.cos(t))
    kf = 0.55 * max(0.0, math.cos(t))
    knee_n.rotation_euler.y = kn
    knee_f.rotation_euler.y = kf
    ankle_n.rotation_euler.y = -(hip_n.rotation_euler.y + kn)
    ankle_f.rotation_euler.y = -(hip_f.rotation_euler.y + kf)


def idle(i, n):
    t = rig.phase(i, n)
    hull.location.z += 0.015 * math.sin(t)
    flower.rotation_euler.x = 0.0
    bloom.rotation_euler.y = 0.12 * math.sin(t)
    flower.rotation_euler.y = 0.05 * math.sin(t + 1)
    head.rotation_euler.y = 0.02 * math.sin(t)
    eye.scale = (1, 1, 1 if i != 2 else 0.25)


def walk(i, n):
    t = rig.phase(i, n)
    legs(t)
    hull.location.z -= 0.05 * abs(math.sin(t))
    hull.rotation_euler.x = 0.025 * math.sin(t)
    hull.rotation_euler.y = 0.04
    flower.rotation_euler.y = -0.15 + 0.08 * math.sin(2 * t)
    bloom.rotation_euler.y = 0.15 * math.sin(2 * t)
    claw.rotation_euler.y = 0.1 * math.sin(t)


def attack(i, n):
    # He can't aim any more, so he leans in and stomps.
    t = i / (n - 1)
    hull.rotation_euler.y = L(t, [(0, 0), (0.3, -0.14), (0.6, 0.2), (1, 0.06)])
    root.location.x = L(t, [(0, 0), (0.3, -0.06), (0.6, 0.38), (1, 0.18)])
    hip_n.rotation_euler.y = L(t, [(0, 0), (0.3, -0.55), (0.6, -0.2), (1, -0.1)])
    knee_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.75), (0.6, 0.05), (1, 0.0)])
    ankle_n.rotation_euler.y = -(hip_n.rotation_euler.y + knee_n.rotation_euler.y)
    hip_f.rotation_euler.y = L(t, [(0, 0), (0.6, 0.25), (1, 0.12)])
    ankle_f.rotation_euler.y = -hip_f.rotation_euler.y
    hull.location.z -= L(t, [(0, 0), (0.3, -0.06), (0.6, 0.08), (1, 0.03)])
    flower.rotation_euler.y = L(t, [(0, 0), (0.3, 0.25), (0.6, -0.35), (1, -0.1)])
    eye.scale = (1, 1.15, 1.6 if 0.3 <= t <= 0.6 else 1)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    hull.rotation_euler.y = -0.12 * k
    hull.rotation_euler.x = 0.05 * k
    root.location.x = -0.1 * k
    eye.scale = (1, 1, 0.3)
    flower.rotation_euler.y = 0.4 * k
    head.rotation_euler.y = -0.1 * k


def skill(i, n):
    # Brace: plants his feet, drops low, eye flares — he takes the hit for the party
    t = i / (n - 1)
    d = L(t, [(0, 0), (0.5, 1), (1, 1)])
    hip_n.rotation_euler.y = -0.3 * d
    hip_f.rotation_euler.y = 0.3 * d
    knee_n.rotation_euler.y = 0.35 * d
    knee_f.rotation_euler.y = 0.35 * d
    ankle_n.rotation_euler.y = -(hip_n.rotation_euler.y + knee_n.rotation_euler.y)
    ankle_f.rotation_euler.y = -(hip_f.rotation_euler.y + knee_f.rotation_euler.y)
    hull.location.z -= 0.12 * d
    eye.scale = (1, 1.2, 1 + 0.8 * d)
    claw.rotation_euler.y = -0.6 * d


def ko(i, n):
    hip_n.rotation_euler.y = -0.6
    hip_f.rotation_euler.y = -0.6
    knee_n.rotation_euler.y = 1.3
    knee_f.rotation_euler.y = 1.3
    ankle_n.rotation_euler.y = -0.7
    ankle_f.rotation_euler.y = -0.7
    hull.location.z -= 0.42
    hull.rotation_euler.y = 0.12
    eye.scale = (0.2, 0.2, 0.2)
    flower.rotation_euler.y = 0.7


rig.render_character("howie", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                ("hurt", 2, hurt), ("skill", 3, skill), ("ko", 1, ko)],
                     fps=10, portrait=lambda o: (rig.above(1.42, exclude=("hip", "claw", "vent", "rivet", "hole"))(o)
                                                 or o.name.startswith(("barrel", "band", "muzzle", "stem", "leaf",
                                                                       "petal", "bloom"))))
