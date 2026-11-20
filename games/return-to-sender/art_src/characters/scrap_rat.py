"""Scrap rat: a scavenger bot built from a bean tin, wire legs, a cable tail,
sheet-metal ears and two red LED eyes."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=21)
TIN, DARK = "#8f9590", "#3e4346"
root = pivot("root", (0, 0, 0))
body = pivot("body", (0, 0, 0.27), root)

can = cyl("can", 0.15, 0.46, (0, 0, 0.27), M(TIN), body, rot=(0, math.pi / 2, 0))
for x in (-0.16, 0.0, 0.16):
    torus("rib", 0.152, 0.01, (x, 0, 0.27), M("#a3a9a4"), body, rot=(0, math.pi / 2, 0))
rig.box("label", (0.22, 0.004, 0.13), (-0.03, -0.153, 0.28), M("#d8c9a3"), body)
rig.box("label_red", (0.22, 0.005, 0.035), (-0.03, -0.154, 0.33), M("#a2463a"), body)
for dx in (-0.035, 0.035):
    rig.oval("bean", (-0.03 + dx, -0.158, 0.27), 0.055, 0.032, M("#7a3a26"), body)
rig.box("patch", (0.1, 0.004, 0.07), (0.12, -0.152, 0.22), M("#8a4a2b"), body)
rig.box("patch2", (0.07, 0.004, 0.05), (-0.17, -0.151, 0.32), M("#6e3a20"), body)
for x in (-0.12, 0.05):
    sphere("bolt", 0.012, (x, -0.155, 0.2), M("#c9c2b0"), body)
tube("nail", (-0.05, 0.0, 0.41), (-0.12, 0.02, 0.52), 0.008, M("#b9c0c3"), body)

head = pivot("head", (0.23, 0, 0.29), body)
cone("snout", 0.12, 0.035, 0.24, (0.34, 0, 0.29), M(DARK), head, rot=(0, math.pi / 2, 0), verts=8)
jaw = pivot("jaw", (0.25, 0, 0.24), head)
rig.prism("jaw_plate", [(0.25, 0.24), (0.46, 0.25), (0.44, 0.22), (0.26, 0.19)], 0.12, (0, 0, 0), M("#2c3032"), jaw)
for k in range(3):
    rig.prism("tooth", [(0.3 + k * 0.05, 0.25), (0.32 + k * 0.05, 0.25), (0.31 + k * 0.05, 0.28)], 0.1, (0, 0, 0),
              M("#d8d2bc"), jaw)
eyes = []
for y in (-0.065, 0.065):
    sphere("eye_socket", 0.034, (0.3, y, 0.35), M("#151515"), head)
    eyes.append(sphere("eye", 0.024, (0.31, y * 1.05, 0.355), G("#ff3a2a", 3.5), head))
for y in (-0.08, 0.08):
    rig.prism("ear", [(0.0, 0.0), (0.09, 0.02), (0.02, 0.13)], 0.012, (0.2, y, 0.38), M("#9a9fa0"), head,
              rot=(0, 0, 0.3 if y < 0 else -0.3))
    for k in (-1, 1):
        tube("whisker", (0.42, y * 0.6, 0.3), (0.5, y * 1.8, 0.3 + 0.03 * k), 0.004, M("#c9c2b0"), head)

legs = []
for x in (0.13, -0.13):
    for y in (-0.1, 0.1):
        hip = pivot("hip", (x, y, 0.16), body)
        tube("leg", (x, y, 0.16), (x + 0.04, y * 1.3, 0.09), 0.013, M("#2a2d2f"), hip)
        tube("leg2", (x + 0.04, y * 1.3, 0.09), (x + 0.02, y * 1.3, 0.025), 0.011, M("#2a2d2f"), hip)
        sphere("foot", 0.024, (x + 0.02, y * 1.3, 0.024), M("#5a5f62"), hip)
        legs.append(hip)

tail = pivot("tail", (-0.23, 0, 0.27), body)
pts = [(-0.23 - 0.09 * k, 0, 0.27 + 0.05 * math.sin(k * 0.8) + 0.02 * k) for k in range(7)]
for a, b in zip(pts, pts[1:]):
    tube("tail_seg", a, b, 0.016, M("#1f2224"), tail)
    sphere("tail_link", 0.019, b, M("#5a5f62"), tail)
sphere("plug", 0.028, pts[-1], M("#c9a24f"), tail)

L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    body.location.z += 0.008 * math.sin(2 * t)
    head.rotation_euler.y = 0.08 * math.sin(t)
    tail.rotation_euler.y = 0.15 * math.sin(t)
    jaw.rotation_euler.y = 0.08 * max(0, math.sin(2 * t))
    if i == 4:
        for e in eyes:
            e.scale = (1, 1, 0.2)


def walk(i, n):
    t = rig.phase(i, n)
    for k, hip in enumerate(legs):
        sgn = 1 if k in (0, 3) else -1          # diagonal pairs
        hip.rotation_euler.y = 0.55 * sgn * math.sin(t)
    body.location.z += 0.02 * abs(math.sin(2 * t))
    body.rotation_euler.y = 0.05 * math.sin(2 * t)
    tail.rotation_euler.y = 0.25 * math.sin(t)
    head.rotation_euler.y = 0.05


def attack(i, n):
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.06), (0.6, 0.3), (1, 0.12)])
    body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.15), (0.6, 0.2), (1, 0.05)])
    root.location.z = L(t, [(0, 0), (0.45, 0.12), (0.7, 0.02), (1, 0)])
    jaw.rotation_euler.y = L(t, [(0, 0), (0.4, 0.55), (0.65, -0.05), (1, 0.1)])
    tail.rotation_euler.y = L(t, [(0, 0), (0.3, 0.4), (0.6, -0.3), (1, 0)])
    for k, hip in enumerate(legs):
        hip.rotation_euler.y = L(t, [(0, 0), (0.45, -0.6 if k < 2 else 0.6), (1, 0)])


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.08 * k
    body.rotation_euler.y = -0.3 * k
    for e in eyes:
        e.scale = (1, 1, 0.3)
    jaw.rotation_euler.y = 0.3 * k


def ko(i, n):
    body.rotation_euler.x = 2.6
    root.location.z = 0.12
    for e in eyes:
        e.scale = (0.2, 0.2, 0.2)
    for hip in legs:
        hip.rotation_euler.y = 0.4


rig.render_character("scrap_rat", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                    ("hurt", 2, hurt), ("ko", 1, ko)], fps=14, height_px=384)
