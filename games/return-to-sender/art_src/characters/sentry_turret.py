"""Sentry turret K-4: a tripod gun post still guarding a checkpoint. Twin
barrels, red sensor eye, ammo box and belt, hazard stripes. It doesn't walk."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, tube  # noqa: E402

rig.begin(seed=37)
GUN, DARK, OLIVE = "#4c5257", "#25292c", "#55603e"
root = pivot("root", (0, 0, 0))

for k in range(3):
    a = math.radians(-90 + k * 120 + 30)
    tube("tripod", (0, 0, 0.62), (0.48 * math.cos(a), 0.48 * math.sin(a), 0.04), 0.03, M(DARK), root)
    cyl("pad", 0.06, 0.03, (0.48 * math.cos(a), 0.48 * math.sin(a), 0.02), M(GUN), root)
cyl("hub", 0.09, 0.14, (0, 0, 0.62), M(GUN), root)
cyl("column", 0.06, 0.12, (0, 0, 0.72), M("#8d9396"), root)
box("ammo_box", (0.26, 0.16, 0.2), (-0.05, -0.28, 0.52), M(OLIVE), root, bevel=0.02)
rig.bars("ammo_marks", (-0.05, -0.363, 0.52), 3, 0.08, M("#d8d2bc"), root)

head = pivot("head", (0, 0, 0.78), root)
housing = box("housing", (0.52, 0.44, 0.36), (0.04, 0, 0.92), M(GUN), head, bevel=0.04)
rig.prism("armor", [(0.3, 0.76), (0.42, 0.82), (0.42, 1.04), (0.3, 1.1)], 0.48, (0, 0, 0), M("#3f4549"), head, bevel=0.01)
rig.hazard("hazard", (0.42, 0.06), (0.02, -0.224, 0.8), head, n=6)
rig.target("sight", (-0.08, -0.226, 0.96), 0.065, M("#d8d2bc"), M(GUN), head)
rig.weather(housing, head, faces=("-Y",), rust=3, base="#6a7175", scuffs=3, scale=0.7)
rig.rivets(housing, head, "-Y", nu=4, nv=2, r=0.01, inset=0.06)
box("sensor_box", (0.12, 0.14, 0.1), (0.36, 0, 1.14), M(DARK), head, bevel=0.02)
eye = sphere("eye", 0.035, (0.42, 0, 1.14), G("#ff3a2a", 4.0), head)
tube("antenna", (-0.15, 0.1, 1.1), (-0.2, 0.1, 1.45), 0.008, M("#b9c0c3"), head)
sphere("antenna_tip", 0.018, (-0.2, 0.1, 1.45), G("#ff3a2a", 2.0), head)
guns = pivot("guns", (0.42, 0, 0.92), head)
flashes = []
for y in (-0.09, 0.09):
    tube("barrel", (0.42, y, 0.92), (0.85, y, 0.92), 0.034, M(DARK), guns)
    cyl("barrel_sleeve", 0.05, 0.16, (0.5, y, 0.92), M("#3f4549"), guns, rot=(0, math.pi / 2, 0))
    cyl("muzzle", 0.045, 0.06, (0.85, y, 0.92), M("#1a1c1e"), guns, rot=(0, math.pi / 2, 0))
    f = cone("flash", 0.09, 0.0, 0.22, (0.98, y, 0.92), G("#ffd36a", 5.0), guns, rot=(0, math.pi / 2, 0), verts=8)
    f.scale = (0, 0, 0)
    flashes.append(f)
for k in range(6):
    box("belt", (0.03, 0.05, 0.06), (-0.02 + 0.045 * k, -0.24 - 0.01 * k, 0.68 + 0.04 * k), M("#c9a24f"), root,
        rot=(0, 0.6, 0))

L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    head.rotation_euler.z = 0.2 * math.sin(t)
    eye.scale = (1, 1, 1) if i != 3 else (1, 1, 0.3)


def attack(i, n):
    t = i / (n - 1)
    head.rotation_euler.y = L(t, [(0, 0), (0.25, 0.05), (0.5, -0.06), (0.75, 0.04), (1, 0)])
    guns.location.x = -0.07 if i in (2, 3) else 0.0
    for f in flashes:
        s = 1.0 if i in (2, 3) else 0.0
        f.scale = (s, s * (1.3 if i == 2 else 0.8), s)
    eye.scale = (1.3, 1.3, 1.3)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    head.rotation_euler.y = -0.2 * k
    head.rotation_euler.x = 0.12 * k
    root.location.x = -0.04 * k
    eye.scale = (1, 1, 0.3)


def ko(i, n):
    head.rotation_euler.y = 0.55
    head.rotation_euler.z = -0.4
    eye.scale = (0, 0, 0)


rig.render_character("sentry_turret", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt), ("ko", 1, ko)],
                     fps=12, height_px=448)
