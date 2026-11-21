"""Gun battery: one of Fire Control's gun pods. A squat armoured pod on a concrete
footing with two stubby howitzer barrels, a round green fire-direction scope for an
eye, a red alert lamp, ammunition hoppers, and a thick cable running back to Fire
Control. Bunker concrete and grey-green steel, like its master. It doesn't walk."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=411)
CONC, CONC_LO, STEEL, STEEL_HI, STEEL_LO = "#8f8b7e", "#706c61", "#5a6052", "#6d7463", "#454a3f"
IRON, BRASS, CRT, RED = "#262826", "#c9a24f", "#7dff9a", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
footing = box("footing", (0.9, 0.8, 0.26), (0, 0, 0.13), M(CONC), root, bevel=0.04)
box("footing_lip", (0.96, 0.86, 0.06), (0, 0, 0.27), M(CONC_LO), root, bevel=0.02)
for x, y in [(0.25, -0.3), (-0.3, -0.25), (0.1, -0.38)]:
    box("chip", (0.08, 0.01, 0.05), (x, -0.405, 0.12 + 0.05 * (x > 0)), M(CONC_LO), root)
tube("cable", (-0.3, 0.1, 0.4), (-0.6, 0.15, 0.12), 0.045, M(IRON), root)
tube("cable2", (-0.6, 0.15, 0.12), (-1.0, 0.2, 0.05), 0.045, M(IRON), root)

pod = pivot("pod", (0, 0, 0.3), root)
shell = box("pod_shell", (0.7, 0.62, 0.46), (0.0, 0, 0.56), M(STEEL), pod, bevel=0.1)
rig.prism("pod_glacis", [(0.2, 0.34), (0.42, 0.42), (0.42, 0.7), (0.2, 0.82)], 0.6, (0, 0, 0), M(STEEL_HI), pod,
          bevel=0.015)
box("pod_roof", (0.5, 0.5, 0.06), (-0.04, 0, 0.82), M(STEEL_LO), pod, bevel=0.02)
rig.rivets(shell, pod, "-Y", nu=5, nv=2, r=0.012, inset=0.06)
rig.weather(shell, pod, faces=("-Y",), rust=3, base="#7a8170", scuffs=2, scale=0.6, inset=0.1)
rig.hazard("pod_hazard", (0.56, 0.05), (0.0, -0.315, 0.38), pod, n=7)
rig.bars("tally", (-0.18, -0.316, 0.62), 2, 0.1, M("#d8d2bc"), pod)
# eye: a round fire-direction scope with a sweep line
cyl("scope_ring", 0.11, 0.05, (0.06, -0.31, 0.62), M(IRON), pod, rot=(math.pi / 2, 0, 0))
cyl("scope_glass", 0.085, 0.02, (0.06, -0.336, 0.62), G(CRT, 1.6), pod, rot=(math.pi / 2, 0, 0))
sweep = pivot("sweep", (0.06, -0.35, 0.62), pod)
box("sweep_line", (0.08, 0.006, 0.012), (0.1, -0.35, 0.62), G("#eaffef", 3.0), sweep)
for r in (0.04, 0.07):
    torus("scope_grid", r, 0.003, (0.06, -0.348, 0.62), M("#2f7a46"), pod, rot=(math.pi / 2, 0, 0))
lamp = sphere("alert_lamp", 0.05, (-0.2, 0.0, 0.88), G(RED, 3.0), pod)
cyl("lamp_cage", 0.055, 0.03, (-0.2, 0.0, 0.85), M(IRON), pod)
# ammunition hopper behind
box("hopper", (0.22, 0.4, 0.3), (-0.42, 0.0, 0.62), M(STEEL_LO), pod, bevel=0.03)
for k in range(3):
    cyl("hopper_round", 0.035, 0.1, (-0.42, -0.12 + 0.12 * k, 0.8), M(BRASS), pod)

# the guns
guns = pivot("guns", (0.3, 0, 0.6), pod)
for y in (-0.14, 0.14):
    tube("barrel", (0.3, y, 0.62), (0.98, y, 0.82), 0.055, M(IRON), guns)
    cyl("barrel_sleeve", 0.08, 0.22, (0.42, y, 0.655), M(STEEL_LO), guns, rot=(0, math.pi / 2 - 0.285, 0))
    cyl("muzzle_brake", 0.075, 0.1, (0.98, y, 0.82), M(STEEL_LO), guns, rot=(0, math.pi / 2 - 0.285, 0))
mantlet = box("mantlet", (0.14, 0.5, 0.26), (0.36, 0, 0.62), M(STEEL_HI), guns, bevel=0.04)
flashes = []
for y in (-0.14, 0.14):
    f = cone("flash", 0.11, 0.0, 0.3, (1.12, y, 0.86), G("#ffb347", 2.4), guns, rot=(0, math.pi / 2 - 0.285, 0), verts=8)
    f.scale = (0, 0, 0)
    flashes.append(f)
puffs = []
for k in range(3):
    p = sphere("smoke", 0.1 + 0.05 * k, (1.1 + 0.1 * k, 0.0, 0.95 + 0.12 * k), M("#bdb6a4"), guns)
    p.scale = (0, 0, 0)
    puffs.append(p)
sparks = []
for k in range(4):
    s = box("spark", (0.05, 0.05, 0.05), (0.0, -0.3, 0.7), G("#ffd36a", 3.0), root, rot=(k, k * 0.7, 0))
    s.scale = (0, 0, 0)
    sparks.append(s)


def idle(i, n):
    t = rig.phase(i, n)
    sweep.rotation_euler.y = -t
    guns.rotation_euler.y = -0.06 - 0.04 * math.sin(t)      # elevating, ranging
    lamp.scale = (1, 1, 1) if i % 3 != 2 else (0.5, 0.5, 0.5)


def attack(i, n):
    t = i / (n - 1)
    sweep.rotation_euler.y = -1.2 * i
    guns.rotation_euler.y = L(t, [(0, -0.12), (0.25, -0.16), (0.5, -0.05), (1, -0.1)])
    guns.location.x = -0.08 if i in (2, 3) else 0.0
    pod.location.x = -0.02 if i == 2 else 0.0
    for k, f in enumerate(flashes):
        on = (i == 2 and k == 0) or (i == 3 and k == 1)
        f.scale = (1, 1, 1) if on else (0, 0, 0)
    for k, p in enumerate(puffs):
        if i >= 3:
            p.scale = (1, 1, 1)
            p.location.z += 0.1 * (i - 3)
    lamp.scale = (1.3, 1.3, 1.3)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    pod.rotation_euler.x = 0.1 * k
    pod.rotation_euler.y = -0.08 * k
    guns.rotation_euler.y = 0.15 * k
    lamp.scale = (0.4, 0.4, 0.4)
    for j, s in enumerate(sparks):
        s.scale = (k, k, k)
        s.location = (0.1 + 0.15 * j - 0.2, -0.45, 0.75 + 0.12 * (j % 2))


def ko(i, n):
    pod.rotation_euler.x = 0.18
    pod.rotation_euler.y = 0.08
    pod.location.z -= 0.04
    guns.rotation_euler.y = 0.4
    lamp.scale = (0, 0, 0)
    sweep.scale = (0, 0, 0)
    for k, p in enumerate(puffs):
        p.scale = (1.1,) * 3
        p.location = (-0.3 + 0.12 * k, 0.0, 0.5 + 0.15 * k)


rig.render_character("gun_battery", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt), ("ko", 1, ko)],
                     fps=12, height_px=384)
