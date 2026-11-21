"""Mine layer: an old orchard tractor that now seeds mines instead of seed. Big
lugged rear wheels, little front wheels, a long faded-red hood with a grille and
two red headlamp eyes, a smoking exhaust stack, nobody in the seat but a sensor
mast, and a seeder hopper on the back heaped with mine discs, dropping one
through its chute."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=410)
RED, RED_HI, RED_LO, IRON = "#9c4630", "#b45a3c", "#753322", "#2e2c28"
TYRE, HUB, STEEL, MINE, MINE_HI = "#232220", "#c9a24f", "#8d8f84", "#55603e", "#6b7650"
MUD, SMOKE, EYE = "#4e3f2c", "#9a958a", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
chassis = pivot("chassis", (0, 0, 0.5), root)


def wheel(name, x, y, r, w, lugs):
    p = pivot(name, (x, y, r), chassis)
    cyl(name + "_tyre", r, w, (x, y, r), M(TYRE), p, rot=(math.pi / 2, 0, 0), verts=28)
    side = -1 if y < 0 else 1
    cyl(name + "_rim", r * 0.6, w + 0.01, (x, y, r), M(RED_LO), p, rot=(math.pi / 2, 0, 0), verts=20)
    cyl(name + "_hub", r * 0.22, w + 0.04, (x, y, r), M(HUB), p, rot=(math.pi / 2, 0, 0))
    for k in range(lugs):
        a = k * 2 * math.pi / lugs
        box(name + "_lug", (r * 0.22, w * 1.02, 0.05), (x + r * math.cos(a), y, r + r * math.sin(a)), M(TYRE), p,
            rot=(0, -a + math.pi / 2, 0))
    for k in range(5):
        a = k * 2 * math.pi / 5
        box(name + "_spoke", (r * 0.45, 0.012, 0.035), (x + r * 0.3 * math.cos(a), y + side * (w / 2 + 0.006),
                                                        r + r * 0.3 * math.sin(a)), M(RED), p, rot=(0, -a, 0))
    return p


rear_n = wheel("rear_n", -0.45, -0.42, 0.52, 0.26, 14)
rear_f = wheel("rear_f", -0.45, 0.42, 0.52, 0.26, 14)
front_n = wheel("front_n", 0.75, -0.3, 0.26, 0.12, 9)
front_f = wheel("front_f", 0.75, 0.3, 0.26, 0.12, 9)
for x, y in [(-0.2, -0.56), (-0.7, -0.56)]:
    sphere("mud", 0.06, (x, y, 0.2), M(MUD), rear_n, scale=(1.4, 0.3, 0.8))

body = pivot("body", (0, 0, 0.5), chassis)
# mudguards over the big wheels
for y in (-0.42, 0.42):
    rig.prism("fender", [(-0.95, 0.55), (-0.85, 0.9), (-0.6, 1.08), (-0.3, 1.08), (-0.05, 0.9), (0.0, 0.8),
                         (-0.08, 0.8), (-0.32, 1.0), (-0.58, 1.0), (-0.82, 0.84), (-0.88, 0.55)], 0.3,
              (0, y, 0), M(RED), body)
# frame, engine block and hood
box("frame", (1.5, 0.36, 0.12), (0.2, 0, 0.42), M(IRON), body, bevel=0.02)
hood = box("hood", (0.82, 0.38, 0.36), (0.42, 0, 0.72), M(RED_HI), body, bevel=0.06)
box("hood_top", (0.8, 0.3, 0.04), (0.42, 0, 0.91), M(RED), body, bevel=0.015)
box("engine", (0.6, 0.34, 0.2), (0.4, 0, 0.47), M("#3c3a34"), body, bevel=0.02)
for k in range(5):
    box("louvre", (0.08, 0.01, 0.02), (0.4 + 0.08 * (k % 3) - 0.08, -0.195, 0.66 + 0.06 * (k // 3)), M(RED_LO), body)
rig.weather(hood, body, faces=("-Y",), rust=4, base="#c76c4a", scuffs=3, scale=0.7, inset=0.08)
rig.streaks(hood, body, "-Y", n=3, length=0.2)
grille = box("grille", (0.04, 0.34, 0.32), (0.84, 0, 0.7), M(IRON), body, bevel=0.015)
for k in range(5):
    box("grille_bar", (0.02, 0.3, 0.02), (0.865, 0, 0.58 + 0.055 * k), M(STEEL), body)
eyes = []
for y in (-0.15, 0.15):
    cyl("lamp", 0.07, 0.08, (0.8, y, 0.95), M(IRON), body, rot=(0, math.pi / 2, 0))
    eyes.append(cyl("lamp_eye", 0.052, 0.02, (0.845, y, 0.95), G(EYE, 3.5), body, rot=(0, math.pi / 2, 0)))
    box("lamp_lid", (0.1, 0.12, 0.03), (0.82, y, 1.0), M(IRON), body, rot=(0, 0.25, 0))    # a scowl
# a ram bar with teeth, for clearing hedges once
box("ram", (0.06, 0.6, 0.08), (0.98, 0, 0.42), M(IRON), body, bevel=0.015)
for k in range(5):
    cone("ram_tooth", 0.025, 0.0, 0.1, (1.04, -0.24 + 0.12 * k, 0.42), M(STEEL), body, rot=(0, math.pi / 2, 0), verts=6)
for y in (-0.15, 0.15):
    tube("ram_arm", (0.98, y, 0.42), (0.8, y, 0.5), 0.02, M(IRON), body)
# exhaust stack
exhaust = pivot("exhaust", (0.62, -0.08, 0.92), body)
tube("stack", (0.62, -0.08, 0.92), (0.62, -0.08, 1.42), 0.04, M(IRON), exhaust)
cyl("stack_cap", 0.055, 0.03, (0.62, -0.08, 1.43), M(RED_LO), exhaust, rot=(0, 0.4, 0))
puffs = []
for k in range(3):
    p = sphere("smoke", 0.08 + 0.04 * k, (0.58 - 0.12 * k, -0.08, 1.55 + 0.14 * k), M(SMOKE), root)
    puffs.append(p)

# the empty seat and the sensor mast that drives
box("seat_pan", (0.26, 0.3, 0.05), (-0.32, 0, 0.98), M(IRON), body, bevel=0.015)
box("seat_back", (0.05, 0.3, 0.28), (-0.46, 0, 1.12), M(IRON), body, bevel=0.015)
tube("wheel_column", (0.05, 0, 0.9), (-0.12, 0, 1.18), 0.02, M(IRON), body)
torus("steering_wheel", 0.11, 0.015, (-0.13, 0, 1.2), M(IRON), body, rot=(0, -0.9, 0))
mast = pivot("mast", (-0.3, 0, 1.0), body)
tube("mast_pole", (-0.3, 0, 1.0), (-0.3, 0, 1.42), 0.025, M(STEEL), mast)
box("mast_head", (0.16, 0.16, 0.12), (-0.28, 0, 1.48), M(RED_LO), mast, bevel=0.02)
mast_eye = box("mast_eye", (0.02, 0.12, 0.035), (-0.2, 0, 1.49), G(EYE, 4.0), mast)
tube("mast_whip", (-0.32, 0.05, 1.54), (-0.38, 0.06, 1.8), 0.006, M(STEEL), mast)

# --- the seeder hopper on the back ---
hopper = pivot("hopper", (-0.95, 0, 0.8), body)
rig.prism("hopper_box", [(-1.25, 0.95), (-0.8, 0.95), (-0.88, 0.6), (-1.17, 0.6)], 0.5, (0, 0, 0), M(RED_LO), hopper,
          bevel=0.02)
box("hopper_rim", (0.48, 0.52, 0.04), (-1.025, 0, 0.96), M(IRON), hopper, bevel=0.01)
for k, (x, y, z) in enumerate([(-1.12, -0.12, 0.98), (-0.95, -0.14, 1.0), (-1.05, 0.08, 1.02), (-0.9, 0.12, 0.98),
                                (-1.18, 0.1, 0.97)]):
    cyl("hopper_mine", 0.075, 0.04, (x, y, z), M(MINE if k % 2 else MINE_HI), hopper, rot=(0.3 * (k - 2), 0.2, 0))
    cyl("hopper_fuse", 0.02, 0.03, (x, y, z + 0.03), M(STEEL), hopper)
box("chute", (0.1, 0.12, 0.3), (-1.03, -0.05, 0.45), M(IRON), hopper, bevel=0.01, rot=(0, 0.2, 0))
tube("hitch", (-0.8, 0, 0.5), (-0.6, 0, 0.45), 0.03, M(IRON), body)
rig.warning("hopper_warn", (-1.02, -0.252, 0.8), 0.14, M("#d9a92a"), M("#1c1b17"), hopper)
drop = pivot("drop", (-1.05, -0.08, 0.2), root)
cyl("drop_mine", 0.075, 0.04, (-1.05, -0.08, 0.2), M(MINE_HI), drop, rot=(0.3, 0.2, 0))
cyl("drop_fuse", 0.02, 0.03, (-1.05, -0.08, 0.23), M(STEEL), drop, rot=(0.3, 0.2, 0))
lobbed = pivot("lobbed", (0.9, -0.1, 1.3), root)
cyl("lob_mine", 0.075, 0.04, (0.9, -0.1, 1.3), M(MINE_HI), lobbed, rot=(0.6, 0.3, 0))
cyl("lob_fuse", 0.02, 0.03, (0.9, -0.1, 1.33), M(STEEL), lobbed, rot=(0.6, 0.3, 0))
lobbed.scale = (0, 0, 0)


def spin(a):
    for w, r in ((rear_n, 0.52), (rear_f, 0.52), (front_n, 0.26), (front_f, 0.26)):
        w.rotation_euler.y = a * 0.52 / r


def smoke(i, n, rise=0.08):
    for k, p in enumerate(puffs):
        u = ((i / n) + k / 3) % 1.0
        p.location.z += rise * 3 * u
        p.location.x -= 0.15 * u
        s = 0.6 + 0.6 * u
        p.scale = (s, s, s)


def idle(i, n):
    # engine idling: a shudder, smoke, the mast looking about
    t = rig.phase(i, n)
    body.location.z += 0.012 * (1 if i % 2 else -1)
    smoke(i, n)
    mast.rotation_euler.z = [0.0, 0.3, 0.3, -0.25, -0.25, 0.0][i]
    drop.location.z += 0.15 * (1 - i / n)
    if i == 4:
        for e in eyes:
            e.scale = (1, 1, 0.3)


def walk(i, n):
    t = rig.phase(i, n)
    spin(t / 2)
    body.location.z += 0.02 * abs(math.sin(2 * t))
    body.rotation_euler.y = 0.02 * math.sin(2 * t)
    smoke(i, n, 0.12)
    for p in puffs:
        p.location.x -= 0.2
    drop.location.z += 0.2 * (1 - i / n)
    drop.location.x -= 0.25 * (i / n)


def attack(i, n):
    # rev, rear up on the big wheels, and lob a mine from the hopper over the hood
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.1), (0.6, 0.35), (1, 0.1)])
    chassis.rotation_euler.y = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.04), (1, 0)])
    spin(L(t, [(0, 0), (1, 1.6)]))
    hopper.rotation_euler.y = L(t, [(0, 0), (0.3, 0.2), (0.5, -0.35), (1, 0)])
    smoke(i, n, 0.15)
    if i >= 2:
        lobbed.scale = (1, 1, 1)
        u = (i - 2) / 2
        lobbed.location = (-0.9 + 2.2 * u, -0.1, 1.2 + 0.5 * math.sin(math.pi * min(1.0, u + 0.25)))
        lobbed.rotation_euler.y = 2 * u
    for e in eyes:
        e.scale = (1.2, 1.2, 1.2)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    chassis.rotation_euler.x = 0.08 * k
    chassis.rotation_euler.y = 0.08 * k
    root.location.x = -0.1 * k
    mast.rotation_euler.y = -0.4 * k
    for e in eyes:
        e.scale = (1, 1, 0.3)
    smoke(0, 1, 0.1)


def ko(i, n):
    chassis.rotation_euler.x = 0.12
    chassis.rotation_euler.y = 0.1
    chassis.location.z -= 0.12
    front_n.rotation_euler.x = 0.5
    front_n.location.z -= 0.08
    mast.rotation_euler.y = 1.0
    exhaust.rotation_euler.y = 0.5
    hopper.rotation_euler.y = 0.3
    for e in eyes:
        e.scale = (0, 0, 0)
    mast_eye.scale = (0, 0, 0)
    for k, p in enumerate(puffs):
        p.scale = (1.1 + 0.3 * k,) * 3
        p.location = (0.15 + 0.3 * k, -0.1, 0.6 + 0.3 * k)


rig.render_character("mine_layer", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                     ("hurt", 2, hurt), ("ko", 1, ko)], fps=12, height_px=384)
