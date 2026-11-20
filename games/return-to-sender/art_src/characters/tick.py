"""Tick: a landmine that grew six legs. Olive drum, pressure plate on top,
a blinking red light, stencilled MINE."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, cyl, pivot, sphere, text, tube  # noqa: E402

rig.begin(seed=29)
OLIVE, DARK = "#55603e", "#2b2e22"
root = pivot("root", (0, 0, 0))
body = pivot("body", (0, 0, 0.2), root)

drum = cyl("drum", 0.2, 0.1, (0, 0, 0.2), M(OLIVE), body, verts=32, bevel=0.02)
sphere("dome", 0.17, (0, 0, 0.24), M("#616c47"), body, scale=(1, 1, 0.38))
cyl("plate", 0.075, 0.03, (0, 0, 0.3), M(DARK), body)
for k in range(8):
    a = k * math.pi / 4
    sphere("bolt", 0.012, (0.18 * math.cos(a), 0.18 * math.sin(a), 0.255), M("#8d8f74"), body)
light = sphere("light", 0.03, (0, 0, 0.33), G("#ff3a2a", 4.0), body)
cyl("light_base", 0.035, 0.015, (0, 0, 0.315), M("#b9c0c3"), body)
rig.warning("warn", (0.0, -0.212, 0.205), 0.075, M("#d9a92a"), M("#1c1b17"), body)
rig.box("band", (0.3, 0.004, 0.02), (0, -0.203, 0.165), M("#d9a92a"), body)
rig.box("rust", (0.06, 0.004, 0.03), (0.1, -0.2, 0.23), M("#8a4a2b"), body)

legs = []
for k, a in enumerate([math.radians(d) for d in (-50, -90, -130, 50, 90, 130)]):
    hip = pivot("hip", (0.18 * math.cos(a), 0.18 * math.sin(a), 0.2), body)
    knee = (0.3 * math.cos(a), 0.3 * math.sin(a), 0.32)
    foot = (0.38 * math.cos(a), 0.38 * math.sin(a), 0.01)
    tube("thigh", (0.18 * math.cos(a), 0.18 * math.sin(a), 0.2), knee, 0.014, M(DARK), hip)
    sphere("knee", 0.02, knee, M("#8d8f74"), hip)
    tube("shin", knee, foot, 0.011, M(DARK), hip)
    legs.append(hip)

L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    body.location.z += 0.01 * math.sin(t)
    light.scale = (1, 1, 1) if i % 2 == 0 else (0.2, 0.2, 0.2)


def walk(i, n):
    t = rig.phase(i, n)
    for k, hip in enumerate(legs):
        group = (k % 2) * 2 - 1                    # alternating tripods
        hip.rotation_euler.z = 0.28 * group * math.sin(t)
        hip.location.z += 0.03 * max(0.0, group * math.cos(t))
    body.location.z += 0.012 * abs(math.sin(2 * t))
    light.scale = (1, 1, 1) if i % 2 == 0 else (0.2, 0.2, 0.2)


def attack(i, n):
    t = i / (n - 1)
    root.location.z = L(t, [(0, 0), (0.25, -0.03), (0.55, 0.3), (0.8, 0.05), (1, 0)])
    root.location.x = L(t, [(0, 0), (0.55, 0.22), (1, 0.12)])
    s = L(t, [(0, 1), (0.5, 2.6), (0.8, 3.2), (1, 1)])
    light.scale = (s, s, s)
    for hip in legs:
        hip.rotation_euler.x = 0.0
        hip.location.z += L(t, [(0, 0), (0.55, 0.08), (1, 0)])


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    body.rotation_euler.y = -0.35 * k
    root.location.x = -0.06 * k
    light.scale = (0.3, 0.3, 0.3)


def ko(i, n):
    body.rotation_euler.y = math.pi
    root.location.z = 0.33
    light.scale = (0, 0, 0)


rig.render_character("tick", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                               ("hurt", 2, hurt), ("ko", 1, ko)], fps=14, height_px=320)
