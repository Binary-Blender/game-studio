"""Corporal Hatch, of the Line: a squat mortar bot, gruff and bored, still saluting.
A short olive drum on stumpy legs and wide base-plate feet, a fat mortar tube
on his back aimed over his head, a dome helmet pulled down to a heavy brow over
two squinting lamp eyes, a jaw grille chewing a bolt, a bandolier of mortar
rounds, and two cream chevrons on the arm. The Line's paint is olive with a cream
ring-and-bar mark (the Other Line is slate blue with a cream diamond)."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=402)
OLIVE, OLIVE_HI, OLIVE_LO, IRON = "#6b6a3e", "#7c7a49", "#53522f", "#35352a"
CREAM, BRASS, DARK, STEEL = "#ddd5b8", "#c9a24f", "#1f201b", "#8d8f84"
SHELL, SHELL_TIP = "#8a8a6a", "#b08a3a"
EYE = "#ffb347"
L = rig.keys

root = pivot("root", (0, 0, 0))


# --- stumpy legs, wide base-plate feet ---
def leg(side):
    y = -0.22 if side == "n" else 0.22
    hip = pivot(f"hip_{side}", (0, y, 0.38), root)
    tube(f"leg_{side}", (0, y, 0.38), (0.02, y, 0.1), 0.09, M(IRON), hip)
    torus(f"leg_ring_{side}", 0.092, 0.018, (0.01, y, 0.24), M(OLIVE_LO), hip)
    box(f"foot_{side}", (0.36, 0.24, 0.08), (0.05, y, 0.04), M(OLIVE_LO), hip, bevel=0.025)
    box(f"toe_{side}", (0.08, 0.25, 0.06), (0.22, y, 0.03), M(IRON), hip, bevel=0.015)
    return hip


hip_f = leg("f")
hip_n = leg("n")

# --- the drum body ---
body = pivot("body", (0, 0, 0.38), root)
drum = cyl("drum", 0.4, 0.62, (0, 0, 0.72), M(OLIVE), body, verts=24)
cyl("drum_top", 0.38, 0.06, (0, 0, 1.04), M(OLIVE_HI), body, verts=24)
cyl("drum_skirt", 0.42, 0.1, (0, 0, 0.44), M(OLIVE_LO), body, verts=24)
for z in (0.56, 0.9):
    torus("drum_band", 0.402, 0.014, (0, 0, z), M(IRON), body)
for k in range(6):
    a = math.radians(-150 + 25 * k)
    sphere("rivet", 0.016, (0.405 * math.cos(a), 0.405 * math.sin(a), 0.95), M(STEEL), body)
# the Line's mark: a cream disc on a dark plate bolted to the drum
box("mark_plate", (0.2, 0.04, 0.2), (-0.12, -0.39, 0.74), M(OLIVE_LO), body, bevel=0.015, rot=(0, 0, -0.3))
rig.oval("mark", (-0.122, -0.445, 0.74), 0.12, 0.12, M(CREAM), body, face="-Y")
rig.hazard("hazard", (0.5, 0.05), (0.0, -0.42, 0.47), body, n=7)
# a bandolier with pouches for the rounds
tube("bandolier", (0.06, -0.42, 0.5), (0.36, -0.2, 1.0), 0.025, M("#5a4a30"), body)
for k in range(3):
    f = 0.2 + 0.25 * k
    box("pouch", (0.1, 0.05, 0.09), (0.06 + 0.3 * f, -0.43 + 0.22 * f, 0.5 + 0.5 * f), M("#7a6a44"), body, bevel=0.015,
        rot=(0, 0, 0.55))
rig.weather(drum, body, faces=("-Y",), rust=4, base="#8a8858", scuffs=3, scale=0.9, inset=0.1)
rig.streaks(drum, body, "-Y", n=3, length=0.25)

# --- the mortar on his back ---
mortar = pivot("mortar", (-0.2, 0.0, 1.0), body)
tube("mortar_tube", (-0.25, 0.0, 0.85), (0.02, 0.0, 1.72), 0.12, M(IRON), mortar)
cyl("mortar_muzzle", 0.14, 0.08, (0.0, 0.0, 1.66), M(DARK), mortar, rot=(0, 0.3, 0))
cyl("mortar_bore", 0.09, 0.09, (0.01, 0.0, 1.69), M("#0e0e0c"), mortar, rot=(0, 0.3, 0))
for f in (0.35, 0.6):
    p = (-0.25 + 0.27 * f, 0.0, 0.85 + 0.87 * f)
    cyl("mortar_band", 0.128, 0.05, p, M(OLIVE_LO), mortar, rot=(0, 0.3, 0))
tube("bipod", (-0.06, -0.08, 1.3), (0.2, -0.15, 1.02), 0.02, M(STEEL), mortar)
smoke = []
for k in range(3):
    s = sphere("smoke", 0.1 + 0.05 * k, (0.05 + 0.08 * k, 0.0, 1.82 + 0.16 * k), M("#bdb6a4"), mortar)
    s.scale = (0, 0, 0)
    smoke.append(s)

# --- head: a dome helmet pulled down low ---
head = pivot("head", (0.12, 0, 1.06), body)
cyl("neck", 0.16, 0.08, (0.1, 0, 1.08), M(IRON), head)
face = box("face", (0.3, 0.36, 0.24), (0.16, 0, 1.2), M(OLIVE_HI), head, bevel=0.06)
sphere("helmet", 0.27, (0.12, 0, 1.3), M(OLIVE_LO), head, scale=(1.08, 1.0, 0.62))
torus("helmet_rim", 0.28, 0.025, (0.12, 0, 1.27), M(OLIVE_LO), head, rot=(0, -0.08, 0))
box("brow", (0.08, 0.36, 0.07), (0.34, 0, 1.26), M(IRON), head, bevel=0.02, rot=(0, 0.25, 0))
lids = []
eyes = []
for y in (-0.08, 0.08):
    cyl("socket", 0.045, 0.03, (0.315, y, 1.2), M(DARK), head, rot=(0, math.pi / 2, 0))
    eyes.append(sphere("eye", 0.032, (0.325, y, 1.2), G(EYE, 3.0), head))
    lids.append(box("lid", (0.03, 0.1, 0.035), (0.335, y, 1.232), M(OLIVE_HI), head))     # a permanent squint
jaw = pivot("jaw", (0.2, 0, 1.12), head)
box("jaw", (0.2, 0.3, 0.1), (0.27, 0, 1.1), M(IRON), jaw, bevel=0.02)
for k in range(4):
    box("grille", (0.012, 0.22, 0.012), (0.372, 0, 1.08 + 0.022 * k), M("#8d8f74"), jaw)
bolt = tube("chewed_bolt", (0.36, 0.1, 1.09), (0.47, 0.17, 1.12), 0.016, M(STEEL), jaw)
cyl("bolt_head", 0.026, 0.02, (0.47, 0.17, 1.12), M(STEEL), jaw, rot=(0, 1.3, 0.5), verts=6)
tube("antenna", (-0.05, 0.18, 1.36), (-0.15, 0.2, 1.62), 0.008, M(STEEL), head)
sphere("antenna_tip", 0.016, (-0.15, 0.2, 1.62), M("#b8432f"), head)


# --- arms: short and thick, mitten hands ---
def arm(side):
    y = -0.44 if side == "n" else 0.44
    sh = pivot(f"arm_{side}", (0.0, y, 0.92), body)
    sphere(f"shoulder_{side}", 0.1, (0.0, y, 0.92), M(OLIVE_LO), sh)
    tube(f"upper_{side}", (0.0, y, 0.92), (0.06, y * 1.05, 0.66), 0.065, M(IRON), sh)
    fore = pivot(f"fore_{side}", (0.06, y * 1.05, 0.66), sh)
    sphere(f"elbow_{side}", 0.06, (0.06, y * 1.05, 0.66), M(STEEL), fore)
    tube(f"forearm_{side}", (0.06, y * 1.05, 0.66), (0.22, y * 1.02, 0.52), 0.07, M(OLIVE), fore)
    hand = sphere(f"mitt_{side}", 0.08, (0.26, y * 1.02, 0.5), M(IRON), fore, scale=(1.1, 0.8, 1.0))
    return sh, fore, hand


arm_f, fore_f, _ = arm("f")
arm_n, fore_n, mitt_n = arm("n")
rig.chevrons("rank", (0.02, -0.545, 0.84), 0.09, 2, M(CREAM), arm_n)


# --- animation -------------------------------------------------------------------
def squint(k):
    for lid in lids:
        lid.location.z -= 0.02 * k
    for e in eyes:
        e.scale = (1, 1, 1 - 0.55 * k)


def salute(k):
    """k = 0 (arm down) .. 1 (hand at the brow)."""
    arm_n.rotation_euler.y = -2.35 * k
    arm_n.rotation_euler.x = 0.6 * k
    fore_n.rotation_euler.y = -1.35 * k


def idle(i, n):
    # bored slump, a sigh, and the salute that never quite stopped
    t = rig.phase(i, n)
    body.location.z -= 0.015 * (1 + math.sin(t))
    head.rotation_euler.y = 0.05 + 0.03 * math.sin(t)
    jaw.rotation_euler.z = 0.15 * math.sin(2 * t)          # chewing the bolt
    salute([0.0, 0.3, 0.9, 1.0, 0.9, 0.3][i])
    arm_f.rotation_euler.y = 0.05 * math.sin(t)
    squint(0.3 if i != 3 else 0.9)


def walk(i, n):
    # a short, stomping waddle
    t = rig.phase(i, n)
    for hp, sgn in ((hip_n, 1), (hip_f, -1)):
        hp.rotation_euler.y = 0.4 * sgn * math.sin(t)
    body.rotation_euler.x = 0.06 * math.sin(t)
    body.location.z += 0.03 * abs(math.sin(t))
    arm_n.rotation_euler.y = -0.3 * math.sin(t)
    arm_f.rotation_euler.y = 0.3 * math.sin(t)
    mortar.rotation_euler.y = 0.03 * math.sin(2 * t)
    squint(0.3)


def talk(i, n):
    # gruff: jaw working, a jab of the mitt
    t = rig.phase(i, n)
    jaw.rotation_euler.y = [0.0, 0.25, 0.05, 0.2][i]
    head.rotation_euler.y = -0.06 + 0.04 * math.sin(2 * t)
    arm_n.rotation_euler.y = -0.6 - 0.15 * math.sin(2 * t)
    fore_n.rotation_euler.y = -0.6
    body.rotation_euler.y = 0.03 * math.sin(2 * t)
    squint(0.2 if i % 2 else 0.6)


rig.render_character("corporal_hatch", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=8,
                     portrait=rig.above(0.98, exclude=("arm", "fore", "upper", "mitt", "elbow", "mortar", "bipod",
                                                       "smoke", "pouch", "bandolier", "drum", "mark", "rank", "antenna", "shoulder")),
                     portrait_yaw=40)
