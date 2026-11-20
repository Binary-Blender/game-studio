"""Lollipop: a school crossing-guard bot still holding up its STOP paddle for
children who left 38 years ago. Bus-yellow body, orange reflective vest, cap."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=53)
YEL, VEST, NAVY, WHITE, DARK = "#e8b830", "#ef7d2a", "#2c3e66", "#efede4", "#202326"
root = pivot("root", (0, 0, 0))


def leg(side):
    y = -0.1 if side == "n" else 0.1
    hip = pivot(f"hip_{side}", (0, y, 0.78), root)
    tube(f"leg_{side}", (0, y, 0.78), (0.02, y, 0.12), 0.035, M("#b9c0c3"), hip)
    sphere(f"knee_{side}", 0.04, (0.01, y, 0.45), M(NAVY), hip)
    box(f"boot_{side}", (0.2, 0.1, 0.1), (0.05, y, 0.05), M(DARK), hip, bevel=0.03)
    return hip


hip_f = leg("f")
hip_n = leg("n")
body = pivot("body", (0, 0, 0.8), root)
torso = sphere("torso", 0.22, (0, 0, 1.08), M(YEL), body, scale=(0.9, 0.85, 1.35))
vest = sphere("vest", 0.225, (0, 0, 1.06), M(VEST), body, scale=(0.92, 0.88, 1.0))
for z in (0.98, 1.12):
    torus("reflect", 0.2 * (1 - abs(z - 1.05) * 0.8), 0.012, (0, 0, z), M("#e3e6e8", shadow=0.8), body)
rig.oval("vest_badge", (0.0, -0.212, 1.05), 0.075, 0.075, M(WHITE), body)
rig.oval("vest_badge_in", (0.0, -0.215, 1.05), 0.045, 0.045, M(NAVY), body)
tube("lanyard", (0.1, -0.08, 1.3), (0.17, -0.06, 1.05), 0.006, M("#b8432f"), body)
whistle = box("whistle", (0.06, 0.03, 0.03), (0.19, -0.06, 1.03), M("#c9c9c0"), body, bevel=0.008)
cyl("neck", 0.05, 0.08, (0, 0, 1.38), M("#b9c0c3"), body)

head = pivot("head", (0, 0, 1.4), body)
sphere("head_shell", 0.17, (0, 0, 1.55), M(WHITE, shadow=0.62), head, scale=(1, 0.95, 0.95))
box("face_plate", (0.05, 0.22, 0.14), (0.14, 0, 1.53), M("#1d2a33"), head, bevel=0.04)
eyes = []
for y in (-0.05, 0.05):
    eyes.append(sphere("eye", 0.026, (0.165, y, 1.545), G("#bfe9ff", 2.5), head))
box("smile", (0.01, 0.06, 0.012), (0.168, 0, 1.495), G("#bfe9ff", 2.0), head)
cyl("cap", 0.17, 0.08, (0, 0, 1.69), M(NAVY), head)
box("brim", (0.14, 0.24, 0.02), (0.12, 0, 1.655), M(NAVY), head, bevel=0.008)
cyl("badge", 0.025, 0.01, (0.165, 0, 1.7), M("#c9a24f"), head, rot=(0, math.pi / 2, 0))

arm_n = pivot("arm_n", (0.0, -0.21, 1.25), body)
tube("upper_n", (0.0, -0.21, 1.25), (0.16, -0.25, 1.3), 0.03, M(YEL), arm_n)
tube("fore_n", (0.16, -0.25, 1.3), (0.32, -0.27, 1.45), 0.028, M(YEL), arm_n)
sphere("hand_n", 0.04, (0.33, -0.27, 1.47), M(WHITE), arm_n)
tube("pole", (0.34, -0.29, 1.15), (0.34, -0.29, 1.98), 0.015, M("#b9c0c3"), arm_n)
octo = [(math.cos(math.pi / 8 + k * math.pi / 4) * 0.19, math.sin(math.pi / 8 + k * math.pi / 4) * 0.19) for k in range(8)]
rig.prism("sign_rim", [(x * 1.12, z * 1.12) for x, z in octo], 0.012, (0.34, -0.305, 2.12), M(WHITE), arm_n)
rig.prism("sign", octo, 0.014, (0.34, -0.31, 2.12), M("#c8302a"), arm_n)
rig.flat("stop_bar", rig.rect_pts(0.24, 0.065), (0.34, -0.32, 2.12), M(WHITE), arm_n)   # no-entry bar: reads both ways
arm_f = pivot("arm_f", (0.0, 0.21, 1.25), body)
tube("upper_f", (0.0, 0.21, 1.25), (0.05, 0.24, 1.02), 0.03, M(YEL), arm_f)
sphere("hand_f", 0.04, (0.07, 0.25, 0.98), M(WHITE), arm_f)


def idle(i, n):
    t = rig.phase(i, n)
    body.rotation_euler.y = 0.02 * math.sin(t)
    arm_n.rotation_euler.y = 0.04 * math.sin(t)
    head.rotation_euler.z = 0.1 * math.sin(t)
    if i == 3:
        for e in eyes:
            e.scale = (1, 1, 0.2)


def walk(i, n):
    t = rig.phase(i, n)
    hip_n.rotation_euler.y = 0.4 * math.sin(t)
    hip_f.rotation_euler.y = -0.4 * math.sin(t)
    body.location.z += 0.02 * abs(math.sin(t))
    arm_f.rotation_euler.y = 0.3 * math.sin(t)
    arm_n.rotation_euler.y = 0.05 * math.sin(2 * t)


def talk(i, n):
    idle(i, n)
    arm_f.rotation_euler.y = -1.6 + 0.3 * (i % 2)       # waves
    arm_f.rotation_euler.x = 0.3
    head.rotation_euler.y = 0.05 * (i % 2)


rig.render_character("lollipop", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=10,
                     portrait=rig.above(1.25, exclude=("pole", "sign", "stop", "upper_n", "fore_n", "hand_n")))
