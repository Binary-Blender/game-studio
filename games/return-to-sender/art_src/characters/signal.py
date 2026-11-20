"""Signal: the radio-relay AI at the tower. An equipment cabinet of dials and
meters on a mast with insulators and a dish, crowned by a cream CRT whose
green screen is its face. It doesn't walk."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=47)
CAB, CAB_LO, CREAM, DARK = "#6f7d72", "#59665c", "#d8d2bc", "#232825"
SCREEN = "#7dff9a"
root = pivot("root", (0, 0, 0))

cabinet = box("cabinet", (0.6, 0.5, 0.9), (0, 0, 0.47), M(CAB), root, bevel=0.03)
box("plinth", (0.7, 0.6, 0.06), (0, 0, 0.03), M(DARK), root)
for k in range(3):
    cyl("dial", 0.05, 0.02, (-0.15 + k * 0.15, -0.255, 0.7), M(CREAM), root, rot=(math.pi / 2, 0, 0))
    box("needle", (0.006, 0.004, 0.04), (-0.15 + k * 0.15, -0.267, 0.71), M("#b8432f"), root, rot=(0, 0.4 * (k - 1), 0))
for k in range(6):
    box("vent", (0.4, 0.004, 0.015), (0, -0.252, 0.3 + k * 0.04), M(DARK), root)
lights = [sphere("lamp", 0.018, (-0.18 + k * 0.09, -0.256, 0.86), G(["#ff4a36", "#ffd36a", "#7dff9a", "#7dff9a", "#ffd36a"][k], 3.0),
                 root) for k in range(5)]
text("tag", "RELAY 12", (0.0, -0.257, 0.55), 0.05, M(CREAM), root)
rig.weather(cabinet, root, faces=("-Y",), rust=3, base="#839286", scuffs=3, scale=0.8, inset=0.1)
box("cable_conduit", (0.06, 0.06, 0.6), (-0.22, 0.18, 1.2), M(DARK), root)

tube("mast", (0, 0, 0.9), (0, 0, 2.05), 0.045, M("#8d9396"), root)
for z in (1.35, 1.7):
    box("crossarm", (0.05, 0.7, 0.04), (0, 0, z), M("#55595d"), root)
    for y in (-0.3, 0.3):
        for dz in (0.03, 0.07):
            cyl("insulator", 0.022, 0.03, (0, y, z + dz), M("#3f6f8c"), root)
dish = pivot("dish", (-0.06, 0.05, 1.55), root)
sphere("dish_bowl", 0.24, (-0.2, 0.05, 1.55), M("#d6d8d2"), dish, scale=(0.25, 1, 1))
tube("dish_feed", (-0.15, 0.05, 1.55), (0.02, 0.05, 1.55), 0.01, M(DARK), dish)

head = pivot("head", (0, 0, 2.05), root)
crt = box("crt", (0.48, 0.5, 0.42), (0.0, 0, 2.27), M(CREAM), head, bevel=0.06)
box("crt_back", (0.25, 0.36, 0.3), (-0.3, 0, 2.27), M("#c2bba3"), head, bevel=0.05)
box("bezel", (0.03, 0.42, 0.34), (0.245, 0, 2.28), M("#2a2d2b"), head, bevel=0.02)
box("screen", (0.03, 0.36, 0.28), (0.255, 0, 2.28), G(SCREEN, 1.6), head, bevel=0.02)
eyes = [box("eye", (0.01, 0.05, 0.07), (0.272, y, 2.32), M("#173a20"), head) for y in (-0.08, 0.08)]
mouth = pivot("mouth", (0.272, 0, 2.2), head)
for k in range(5):
    a = (k - 2) * 0.35
    box("smile", (0.01, 0.045, 0.014), (0.272, 0.09 * math.sin(a), 2.2 - 0.03 * math.cos(a) + 0.03), M("#173a20"), mouth,
        rot=(a, 0, 0))
mouth_open = box("mouth_open", (0.01, 0.12, 0.06), (0.272, 0, 2.19), M("#173a20"), head)
mouth_open.scale = (0, 0, 0)
for k in range(4):
    box("scanline", (0.005, 0.35, 0.006), (0.272, 0, 2.17 + k * 0.07), M("#5ccf7a"), head)
for y in (-0.12, 0.12):
    knob = cyl("knob", 0.025, 0.03, (0.1, y * 2.1, 2.12), M(DARK), head, rot=(math.pi / 2, 0, 0))
tube("rabbit_ear", (-0.05, -0.05, 2.47), (-0.1, -0.25, 2.75), 0.008, M("#b9c0c3"), head)
tube("rabbit_ear2", (-0.05, 0.05, 2.47), (-0.15, 0.2, 2.78), 0.008, M("#b9c0c3"), head)
beacon = sphere("beacon", 0.035, (-0.1, -0.25, 2.77), G("#ff3a2a", 4.0), head)
head.rotation_euler.z = math.radians(-35)          # turned to face whoever's talking to it


def idle(i, n):
    t = rig.phase(i, n)
    dish.rotation_euler.z = 0.25 * math.sin(t)
    beacon.scale = (1, 1, 1) if i % 2 == 0 else (0.3, 0.3, 0.3)
    if i == 3:
        for e in eyes:
            e.scale = (1, 1, 0.15)
    for k, lmp in enumerate(lights):
        lmp.scale = (1, 1, 1) if (i + k) % 3 else (0.3, 0.3, 0.3)


def talk(i, n):
    idle(i, n)
    if i % 2 == 0:
        mouth.scale = (0, 0, 0)
        mouth_open.scale = (1, 1, 1)
    head.location.z += 0.01 * (i % 2)


rig.render_character("signal", [("idle", 4, idle), ("talk", 4, talk)], fps=8, yaw=25,
                     portrait=rig.above(2.0), portrait_yaw=40)
