"""Rustler: a scavenger built around an oil drum, in a tarp poncho, with a
welding-mask head and headlamp, a horseshoe magnet for a right arm, and a sack
of loot on its back."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=31)
PIPE, DRUM, TARP, DARK = "#7c5a3e", "#3d5a73", "#6b6a45", "#2f2a26"
root = pivot("root", (0, 0, 0))


def leg(side):
    y = -0.13 if side == "n" else 0.13
    hip = pivot(f"hip_{side}", (0, y, 0.86), root)
    tube(f"thigh_{side}", (0, y, 0.86), (0.06, y, 0.46), 0.045, M(PIPE), hip)
    sphere(f"knee_{side}", 0.06, (0.06, y, 0.46), M("#5b4a3a"), hip)
    knee = pivot(f"kneep_{side}", (0.06, y, 0.46), hip)
    tube(f"shin_{side}", (0.06, y, 0.46), (0.0, y, 0.08), 0.04, M(PIPE), knee)
    tube(f"spring_{side}", (0.0, y - 0.05 * (1 if y < 0 else -1), 0.8), (0.05, y - 0.05 * (1 if y < 0 else -1), 0.5),
         0.015, M("#b9c0c3"), hip)
    foot = pivot(f"foot_{side}", (0.0, y, 0.06), knee)
    box(f"boot_{side}", (0.24, 0.13, 0.09), (0.05, y, 0.045), M(DARK), foot, bevel=0.025)
    return hip, knee, foot


hip_f, knee_f, foot_f = leg("f")
hip_n, knee_n, foot_n = leg("n")

torso = pivot("torso", (0, 0, 0.88), root)
drum = cyl("drum", 0.22, 0.5, (0, 0, 1.13), M(DRUM), torso, verts=32)
for z in (0.96, 1.13, 1.3):
    torus("drum_rib", 0.222, 0.012, (0, 0, z), M("#4a6a85"), torso)
rig.drop("oil", (0.02, -0.228, 1.07), 0.14, M("#d8d2bc"), torso)
for x, z, w in [(-0.08, 1.2, 0.09), (0.1, 0.98, 0.07), (0.05, 1.25, 0.05)]:
    box("rust", (w, 0.004, w * 0.6), (x, -0.215, z), M(rig.rng.choice(rig.RUST)), torso)
cone("poncho", 0.34, 0.12, 0.3, (0, 0, 1.33), M(TARP), torso, verts=9)
for k in range(5):
    a = math.radians(-150 + k * 30)
    box("fringe", (0.06, 0.02, 0.08), (0.33 * math.cos(a), 0.33 * math.sin(a), 1.17), M("#5a5939"), torso,
        rot=(0, 0.3, a))
box("belt", (0.46, 0.46, 0.05), (0, 0, 0.9), M("#3b2f25"), torso, bevel=0.02)
box("buckle", (0.02, 0.07, 0.05), (0.23, 0, 0.9), M("#c9a24f"), torso)
# sack of loot on the back
sphere("sack", 0.2, (-0.3, 0.05, 1.22), M("#8a7350"), torso, scale=(0.8, 1, 1.15))
for k in range(3):
    box("loot", (0.03, 0.03, 0.18), (-0.33 + k * 0.05, 0.05, 1.45), M(rig.rng.choice(["#b9c0c3", "#8a4a2b", "#c9a24f"])),
        torso, rot=(0.2 * k, -0.4 + 0.3 * k, 0))
tube("strap", (0.1, -0.2, 1.38), (-0.2, -0.12, 1.05), 0.018, M("#3b2f25"), torso)

head = pivot("head", (0.02, 0, 1.46), torso)
cyl("neck", 0.06, 0.08, (0.02, 0, 1.48), M("#5b4a3a"), head)
mask = box("mask", (0.25, 0.23, 0.26), (0.04, 0, 1.63), M("#3e4245"), head, bevel=0.05)
box("visor", (0.04, 0.18, 0.08), (0.17, 0, 1.63), M("#141617"), head, bevel=0.015)
eyes = []
for y in (-0.045, 0.045):
    eyes.append(sphere("eye", 0.016, (0.19, y, 1.635), G("#ff9a2a", 3.5), head))
cyl("lamp", 0.045, 0.05, (0.15, 0, 1.75), M("#5d6468"), head, rot=(0, math.pi / 2, 0))
lamp = sphere("lamp_glow", 0.035, (0.18, 0, 1.75), G("#fff1b0", 3.0), head)
for k in range(3):
    rig.prism("fin", [(0, 0), (0.06, 0.0), (0.0, 0.1 + 0.03 * k)], 0.01, (-0.05 - 0.05 * k, 0, 1.76), M("#8a4a2b"), head)
rig.weather(mask, head, faces=("-Y",), rust=2, scale=0.6)

# magnet arm (near side) and claw arm (far side)
arm_n = pivot("arm_n", (0.02, -0.27, 1.32), torso)
sphere("shoulder_n", 0.07, (0.02, -0.27, 1.32), M("#5b4a3a"), arm_n)
tube("upper_n", (0.02, -0.27, 1.32), (0.1, -0.3, 1.08), 0.04, M(PIPE), arm_n)
fore_n = pivot("fore_n", (0.1, -0.3, 1.08), arm_n)
tube("forearm_n", (0.1, -0.3, 1.08), (0.25, -0.3, 0.98), 0.038, M(PIPE), fore_n)
box("magnet_base", (0.08, 0.1, 0.32), (0.28, -0.3, 0.98), M("#b8322a"), fore_n, bevel=0.02)
for z in (1.1, 0.86):
    box("magnet_prong", (0.22, 0.1, 0.08), (0.42, -0.3, z), M("#b8322a"), fore_n, bevel=0.02)
    box("magnet_tip", (0.06, 0.104, 0.084), (0.55, -0.3, z), M("#d8dcdd"), fore_n, bevel=0.01)
spark = sphere("spark", 0.09, (0.62, -0.3, 0.98), G("#9fd6ff", 4.0), fore_n)
spark.scale = (0, 0, 0)
arm_f = pivot("arm_f", (0.02, 0.27, 1.32), torso)
tube("upper_f", (0.02, 0.27, 1.32), (0.12, 0.3, 1.08), 0.035, M(PIPE), arm_f)
tube("forearm_f", (0.12, 0.3, 1.08), (0.28, 0.3, 1.05), 0.032, M(PIPE), arm_f)
for dz in (0.03, -0.03):
    box("claw_f", (0.1, 0.03, 0.02), (0.33, 0.3, 1.05 + dz), M("#8d8f74"), arm_f, rot=(0, -dz * 8, 0))

L = rig.keys


def legs(t, swing=0.42):
    hip_n.rotation_euler.y = swing * math.sin(t)
    hip_f.rotation_euler.y = -swing * math.sin(t)
    kn = 0.7 * max(0.0, -math.cos(t))
    kf = 0.7 * max(0.0, math.cos(t))
    knee_n.rotation_euler.y = kn
    knee_f.rotation_euler.y = kf
    foot_n.rotation_euler.y = -(hip_n.rotation_euler.y + kn)
    foot_f.rotation_euler.y = -(hip_f.rotation_euler.y + kf)


def idle(i, n):
    t = rig.phase(i, n)
    torso.location.z += 0.012 * math.sin(t)
    head.rotation_euler.z = 0.15 * math.sin(t)
    arm_n.rotation_euler.y = 0.06 * math.sin(t)
    lamp.scale = (1, 1, 1) if i != 2 else (0.6, 0.6, 0.6)
    if i == 4:
        for e in eyes:
            e.scale = (1, 1, 0.2)


def walk(i, n):
    t = rig.phase(i, n)
    legs(t)
    torso.location.z += 0.03 * abs(math.sin(t)) - 0.02
    torso.rotation_euler.y = 0.08
    arm_n.rotation_euler.y = -0.3 * math.sin(t)
    arm_f.rotation_euler.y = 0.3 * math.sin(t)
    head.rotation_euler.y = -0.06


def attack(i, n):
    # swings the magnet up and brings it down on the target
    t = i / (n - 1)
    arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, 2.2), (0.6, -0.6), (1, -0.2)])
    fore_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.6), (0.6, -0.2), (1, 0)])
    torso.rotation_euler.y = L(t, [(0, 0), (0.3, -0.18), (0.6, 0.25), (1, 0.08)])
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.25), (1, 0.1)])
    hip_n.rotation_euler.y = L(t, [(0, 0), (0.6, -0.4), (1, -0.15)])
    foot_n.rotation_euler.y = -hip_n.rotation_euler.y
    s = 1.0 if 0.55 <= t <= 0.8 else 0.0
    spark.scale = (s, s, s)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    torso.rotation_euler.y = -0.25 * k
    root.location.x = -0.1 * k
    head.rotation_euler.y = -0.2 * k
    for e in eyes:
        e.scale = (1, 1, 0.3)
    arm_n.rotation_euler.y = 0.5 * k


def ko(i, n):
    hip_n.rotation_euler.y = -1.2
    hip_f.rotation_euler.y = -1.0
    knee_n.rotation_euler.y = 1.6
    knee_f.rotation_euler.y = 1.5
    torso.location.z -= 0.45
    torso.rotation_euler.y = -0.35
    head.rotation_euler.y = 0.5
    for e in eyes:
        e.scale = (0.1, 0.1, 0.1)
    lamp.scale = (0, 0, 0)
    arm_n.rotation_euler.y = -0.3


rig.render_character("rustler", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                  ("hurt", 2, hurt), ("ko", 1, ko)], fps=12)
