"""Mortar bot: a small automated mortar gone feral in no-man's land. A fat stubby
tube on a round base plate, a little domed sensor cupola with one red periscope
eye, four short crab legs to scuttle between holes, and a rack of rounds. Dun
paint, mud and rust (neither Line's colours: nobody owns these any more)."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=407)
DUN, DUN_HI, DUN_LO, IRON = "#7d6a4c", "#927d5a", "#5e4f38", "#2e2c28"
MUD, STEEL, SHELL, TIP, EYE = "#4e3f2c", "#8d8f84", "#8a8a6a", "#b08a3a", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
body = pivot("body", (0, 0, 0.22), root)

# --- base plate and legs ---
plate = cyl("base_plate", 0.3, 0.06, (0, 0, 0.24), M(DUN_LO), body, verts=20)
torus("plate_rim", 0.3, 0.02, (0, 0, 0.24), M(IRON), body)
for k in range(8):
    a = k * math.pi / 4
    box("plate_rib", (0.08, 0.02, 0.04), (0.26 * math.cos(a), 0.26 * math.sin(a), 0.28), M(DUN_LO), body, rot=(0, 0, a))
legs = []
for k, deg in enumerate((-45, -135, 45, 135)):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    p = pivot(f"leg{k}", (0.24 * ca, 0.24 * sa, 0.22), body)
    knee = (0.36 * ca, 0.36 * sa, 0.3)
    tube("leg_upper", (0.24 * ca, 0.24 * sa, 0.22), knee, 0.025, M(IRON), p)
    sphere("leg_knee", 0.032, knee, M(STEEL), p)
    tube("leg_lower", knee, (0.42 * ca, 0.42 * sa, 0.02), 0.02, M(IRON), p)
    cone("leg_foot", 0.035, 0.01, 0.04, (0.42 * ca, 0.42 * sa, 0.02), M(MUD), p, verts=8)
    legs.append((p, k % 2, a))

# --- the tube ---
gun = pivot("gun", (0.0, 0, 0.3), body)
tube_obj = tube("tube", (-0.06, 0, 0.3), (0.2, 0, 0.82), 0.1, M(DUN), gun)
cyl("tube_band", 0.108, 0.05, (0.02, 0, 0.46), M(IRON), gun, rot=(0, 0.46, 0))
cyl("tube_band2", 0.108, 0.04, (0.14, 0, 0.7), M(IRON), gun, rot=(0, 0.46, 0))
cyl("muzzle", 0.12, 0.06, (0.2, 0, 0.82), M(DUN_HI), gun, rot=(0, 0.46, 0))
cyl("bore", 0.075, 0.07, (0.205, 0, 0.83), M("#0d0c0b"), gun, rot=(0, 0.46, 0))
rig.weather(tube_obj, gun, faces=("-Y",), rust=3, base=DUN_HI, scuffs=2, scale=0.6, inset=0.1)
for x, z in [(0.0, 0.42), (0.1, 0.6)]:
    sphere("mud", 0.05, (x, -0.09, z), M(MUD), gun, scale=(1.2, 0.4, 0.7))
flash = cone("flash", 0.1, 0.0, 0.24, (0.27, 0, 0.96), G("#ffb347", 2.2), gun, rot=(0, 0.46, 0), verts=8)
flash.scale = (0, 0, 0)
puffs = []
for k in range(3):
    s = sphere("smoke", 0.08 + 0.04 * k, (0.26 + 0.05 * k, 0, 0.98 + 0.12 * k), M("#bdb6a4"), gun)
    s.scale = (0, 0, 0)
    puffs.append(s)
shell = pivot("shell", (0.3, 0, 1.1), root)
cyl("shell_body", 0.045, 0.14, (0.3, 0, 1.1), M(SHELL), shell, rot=(0, 0.46, 0))
cone("shell_tip", 0.045, 0.0, 0.07, (0.335, 0, 1.17), M(TIP), shell, rot=(0, 0.46, 0), verts=12)
shell.scale = (0, 0, 0)

# --- sensor cupola with a periscope eye ---
head = pivot("head", (0.04, -0.17, 0.32), body)
sphere("cupola", 0.12, (0.04, -0.17, 0.34), M(DUN_HI), head, scale=(1.0, 1.0, 0.75))
torus("cupola_ring", 0.115, 0.016, (0.04, -0.17, 0.31), M(IRON), head)
periscope = pivot("periscope", (0.04, -0.17, 0.4), head)
box("scope_stalk", (0.05, 0.05, 0.14), (0.04, -0.17, 0.47), M(IRON), periscope)
box("scope_head", (0.14, 0.08, 0.08), (0.07, -0.17, 0.56), M(IRON), periscope, bevel=0.012)
box("scope_hood", (0.04, 0.09, 0.02), (0.14, -0.17, 0.605), M(IRON), periscope)
eye = box("eye", (0.012, 0.065, 0.045), (0.142, -0.17, 0.56), G(EYE, 4.0), periscope)
# a little rack of rounds on the back
for k in range(3):
    cyl("rack_round", 0.03, 0.12, (-0.26, -0.08 + 0.07 * k, 0.36), M(SHELL), body)
    cone("rack_tip", 0.03, 0.0, 0.04, (-0.26, -0.08 + 0.07 * k, 0.44), M(TIP), body, verts=10)
box("rack", (0.08, 0.24, 0.05), (-0.26, 0.0, 0.32), M(IRON), body)


def set_legs(t, lift=0.25, swing=0.2):
    for p, grp, a in legs:
        ph = t + (math.pi if grp else 0)
        p.rotation_euler.z = swing * math.cos(ph) * (1 if a < 0 else -1)
        p.location.z += 0.04 * lift / 0.25 * max(0.0, math.sin(ph))


def idle(i, n):
    t = rig.phase(i, n)
    body.location.z += 0.01 * math.sin(t)
    periscope.rotation_euler.z = [0.0, 0.4, 0.4, -0.3, -0.3, 0.0][i]       # sweeping for targets
    gun.rotation_euler.y = 0.03 * math.sin(t)
    if i == 3:
        eye.scale = (1, 1, 0.3)


def walk(i, n):
    t = rig.phase(i, n)
    set_legs(t)
    body.location.z += 0.02 * abs(math.sin(t))
    body.rotation_euler.x = 0.04 * math.sin(t)
    gun.rotation_euler.y = 0.05 * math.sin(2 * t)
    periscope.rotation_euler.z = 0.1 * math.sin(t)


def attack(i, n):
    # squat, THUMP: the tube kicks down into the plate, a round goes up
    t = i / (n - 1)
    body.location.z += L(t, [(0, 0), (0.25, -0.05), (0.5, -0.08), (0.75, -0.02), (1, 0)])
    gun.rotation_euler.y = L(t, [(0, 0), (0.25, 0.08), (0.5, 0.14), (1, 0.03)])
    gun.location.z += L(t, [(0, 0), (0.25, 0.0), (0.5, -0.06), (1, 0)])
    if i == 2:
        flash.scale = (1, 1, 1)
    for k, pf in enumerate(puffs):
        if i >= 2 + (k > 0):
            pf.scale = (1, 1, 1)
            pf.location.z += 0.08 * (i - 2)
    if i >= 2:
        shell.scale = (1, 1, 1)
        shell.location = (0.3 + 0.12 * (i - 2), 0, 1.1 + 0.35 * (i - 2))
    periscope.rotation_euler.z = 0.0


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    body.rotation_euler.y = -0.25 * k
    body.rotation_euler.x = 0.1 * k
    root.location.x = -0.08 * k
    periscope.rotation_euler.y = 0.4 * k
    eye.scale = (1, 1, 0.3)


def ko(i, n):
    body.location.z -= 0.16
    body.rotation_euler.y = -0.3
    body.rotation_euler.x = 0.15
    gun.rotation_euler.y = 0.7
    periscope.rotation_euler.y = 1.1
    eye.scale = (0, 0, 0)
    puffs[0].scale = (0.8, 0.8, 0.8)
    for p, grp, a in legs:
        p.rotation_euler.y = 0.3 if math.cos(a) > 0 else -0.3


rig.render_character("mortar_bot", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                     ("hurt", 2, hurt), ("ko", 1, ko)], fps=12, height_px=384)
