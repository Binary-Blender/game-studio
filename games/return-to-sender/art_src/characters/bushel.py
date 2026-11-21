"""Bushel: an old orchard bot on long stilt legs that has never stepped on a mine in
38 years. A slatted apple basket for a body (always full), a little tin head under
a wide straw hat with a leaf sprouting from the band, big soft lamp eyes, thin
picker arms with three-finger hands, and a hand tally-counter for the apples.
Stilts end in small rubber pegs, so it can step exactly between the mines."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=401)
TIN, TIN_LO, WOOD, WOOD_LO, HOOP = "#9dbdb5", "#76968f", "#b98a52", "#8f6a3c", "#4f4a40"
STRAW, STRAW_LO, BAND, APPLE, APPLE_HI = "#dcc27e", "#b99f5e", "#a8402f", "#c3352b", "#d9553f"
STILT, BRASS, DARK, LEAF = "#8a6a44", "#c9a24f", "#23251f", "#6f9a3a"
EYE = "#ffd98a"
L = rig.keys

root = pivot("root", (0, 0, 0))
HIP = 1.72


# --- stilts: long wooden poles, brass knees, rubber pegs ---
def stilt(side):
    y = -0.13 if side == "n" else 0.13
    col = STILT if side == "n" else "#6f5536"
    hip = pivot(f"hip_{side}", (0, y, HIP), root)
    sphere(f"hip_ball_{side}", 0.06, (0, y, HIP), M(BRASS), hip)
    tube(f"thigh_{side}", (0, y, HIP), (0.05, y, 0.92), 0.032, M(col), hip)
    knee = pivot(f"knee_{side}", (0.05, y, 0.92), hip)
    sphere(f"knee_ball_{side}", 0.048, (0.05, y, 0.92), M(BRASS), knee)
    tube(f"shin_{side}", (0.05, y, 0.92), (0.0, y, 0.09), 0.028, M(col), knee)
    for z in (0.6, 0.32):
        torus(f"shin_band_{side}", 0.031, 0.008, (0.05 - 0.05 * (0.92 - z) / 0.83, y, z), M(HOOP), knee)
    cone(f"peg_{side}", 0.045, 0.028, 0.09, (0.0, y, 0.045), M(DARK), knee, verts=12)
    return hip, knee


hip_f, knee_f = stilt("f")
hip_n, knee_n = stilt("n")

# --- the basket body ---
body = pivot("body", (0, 0, HIP), root)
cyl("pelvis", 0.12, 0.1, (0, 0, HIP + 0.02), M(TIN_LO), body)
basket = cyl("basket", 0.33, 0.46, (0, 0, HIP + 0.3), M(WOOD), body, verts=20)
cyl("basket_rim", 0.345, 0.05, (0, 0, HIP + 0.52), M(WOOD_LO), body, verts=20)
for z in (HIP + 0.13, HIP + 0.42):
    torus("hoop", 0.335, 0.016, (0, 0, z), M(HOOP), body)
for k in range(10):
    a = math.radians(-160 + k * 18)
    box("slat_gap", (0.012, 0.012, 0.4), (0.333 * math.cos(a), 0.333 * math.sin(a), HIP + 0.3), M(WOOD_LO), body,
        rot=(0, 0, a))
# apples heaped in the basket
for x, y, z, r in [(0.12, -0.12, 0.6, 0.1), (-0.1, -0.15, 0.6, 0.1), (0.0, 0.08, 0.62, 0.11), (0.16, 0.12, 0.58, 0.09),
                   (-0.16, 0.1, 0.58, 0.1), (0.02, -0.02, 0.7, 0.1), (-0.04, -0.2, 0.55, 0.09)]:
    sphere("apple", r, (x, y, HIP + z), M(APPLE if (x + y) < 0.1 else APPLE_HI), body, scale=(1, 1, 0.9))
    tube("apple_stalk", (x, y, HIP + z + r * 0.8), (x + 0.02, y, HIP + z + r * 1.25), 0.008, M("#4a3a22"), body)
cone("apple_leaf", 0.03, 0.0, 0.09, (0.04, -0.04, HIP + 0.82), M(LEAF), body, rot=(0, 1.0, 0), verts=6)
# a painted apple on the side, like an old crate label
rig.oval("label", (-0.06, -0.338, HIP + 0.27), 0.16, 0.14, M("#e8dcc0"), body)
rig.oval("label_apple", (-0.06, -0.344, HIP + 0.26), 0.08, 0.075, M(APPLE), body)
rig.flat("label_leaf", [(0, 0), (0.03, 0.02), (0.05, 0.0), (0.02, -0.01)], (-0.055, -0.348, HIP + 0.31), M(LEAF), body)

# --- neck and head ---
tube("neck", (-0.05, 0, HIP + 0.5), (-0.02, 0, HIP + 0.82), 0.035, M(TIN_LO), body)
torus("neck_ring", 0.04, 0.012, (-0.035, 0, HIP + 0.66), M(BRASS), body)
head = pivot("head", (-0.02, 0, HIP + 0.82), body)
skull = sphere("head_shell", 0.17, (0.0, 0, HIP + 0.95), M(TIN), head, scale=(1.1, 1.0, 0.82))
box("chin", (0.16, 0.2, 0.06), (0.06, 0, HIP + 0.86), M(TIN_LO), head, bevel=0.025)
FACE = math.radians(-28)
eyes = []
for d in (-0.075, 0.075):
    ex = 0.15 * math.cos(FACE) - d * math.sin(FACE)
    ey = 0.15 * math.sin(FACE) + d * math.cos(FACE)
    torus("eye_rim", 0.045, 0.012, (ex, ey, HIP + 0.96), M(BRASS), head, rot=(0, math.pi / 2, FACE))
    cyl("eye_back", 0.042, 0.02, (ex - 0.004, ey, HIP + 0.96), M(DARK), head, rot=(0, math.pi / 2, FACE))
    eyes.append(sphere("eye", 0.032, (ex + 0.01 * math.cos(FACE), ey + 0.01 * math.sin(FACE), HIP + 0.96),
                       G(EYE, 3.0), head))
sphere("glint", 0.01, (0.17 * math.cos(FACE) + 0.09, 0.17 * math.sin(FACE) - 0.06, HIP + 0.98), G("#fffbe8", 3.0), head)
box("mouth", (0.01, 0.07, 0.012), (0.17, -0.05, HIP + 0.885), M(DARK), head, rot=(0, 0, FACE))
# the wide straw hat, a red band, and a leaf growing out of it
hat = pivot("hat", (0.0, 0, HIP + 1.05), head)
cyl("hat_brim", 0.36, 0.025, (0.0, 0, HIP + 1.06), M(STRAW), hat, rot=(0, -0.08, 0.0), verts=28)
torus("hat_brim_edge", 0.355, 0.014, (0.0, 0, HIP + 1.06), M(STRAW_LO), hat, rot=(0, -0.08, 0.0))
cyl("hat_crown", 0.17, 0.16, (-0.01, 0, HIP + 1.14), M(STRAW), hat, rot=(0, -0.08, 0.0))
cyl("hat_top", 0.15, 0.03, (-0.02, 0, HIP + 1.22), M(STRAW_LO), hat, rot=(0, -0.08, 0.0))
cyl("hat_band", 0.174, 0.04, (-0.01, 0, HIP + 1.09), M(BAND), hat, rot=(0, -0.08, 0.0))
twig = pivot("twig", (-0.08, -0.12, HIP + 1.12), hat)
tube("twig", (-0.08, -0.12, HIP + 1.12), (-0.12, -0.16, HIP + 1.34), 0.01, M("#5a4126"), twig)
rig.prism("leaf", [(0, 0), (0.06, 0.03), (0.13, 0.0), (0.06, -0.025)], 0.008, (-0.12, -0.16, HIP + 1.33), M(LEAF), twig,
          rot=(0, -0.5, 0.2))
for k in range(5):
    a = math.radians(-120 + 25 * k)
    box("straw_fray", (0.05, 0.01, 0.008), (0.37 * math.cos(a), 0.37 * math.sin(a), HIP + 1.05), M(STRAW_LO), hat,
        rot=(0, 0, a))


# --- picker arms ---
def arm(side):
    y = -0.36 if side == "n" else 0.36
    sx = 0.14 if side == "n" else 0.0
    sh = pivot(f"arm_{side}", (sx, y, HIP + 0.42), body)
    sphere(f"shoulder_{side}", 0.05, (sx, y, HIP + 0.42), M(BRASS), sh)
    elbow = (0.2, y * 1.14, HIP + 0.14) if side == "n" else (0.08, y * 1.08, HIP + 0.12)
    tube(f"upper_{side}", (sx, y, HIP + 0.42), elbow, 0.024, M(TIN_LO), sh)
    fore = pivot(f"fore_{side}", elbow, sh)
    sphere(f"elbow_{side}", 0.035, elbow, M(BRASS), fore)
    hand = (0.44, y * 1.12, HIP + 0.3) if side == "n" else (0.36, y * 1.0, HIP + 0.2)
    tube(f"forearm_{side}", elbow, hand, 0.022, M(TIN_LO), fore)
    sphere(f"palm_{side}", 0.04, hand, M(TIN), fore)
    for k, (dz, dy) in enumerate([(0.03, 0.0), (-0.02, -0.03), (-0.02, 0.03)]):
        tube(f"finger_{side}", hand, (hand[0] + 0.08, hand[1] + dy, hand[2] + dz), 0.01, M(DARK), fore)
    return sh, fore, hand


arm_f, fore_f, hand_f = arm("f")
arm_n, fore_n, hand_n = arm("n")
held = sphere("held_apple", 0.075, (hand_n[0] + 0.07, hand_n[1], hand_n[2] + 0.05), M(APPLE_HI), fore_n,
              scale=(1, 1, 0.9))
tube("held_stalk", (hand_n[0] + 0.07, hand_n[1], hand_n[2] + 0.11), (hand_n[0] + 0.09, hand_n[1], hand_n[2] + 0.15),
     0.007, M("#4a3a22"), fore_n)
rig.weather(basket, body, faces=("-Y",), rust=0, base="#cf9f63", scuffs=3, scale=0.8)


# --- animation -------------------------------------------------------------------
def blink():
    for e in eyes:
        e.scale = (1, 1, 0.15)


def idle(i, n):
    # a gentle sway on the stilts, turning the apple over to look at it
    t = rig.phase(i, n)
    body.rotation_euler.x = 0.025 * math.sin(t)
    body.location.z += 0.01 * math.sin(2 * t)
    head.rotation_euler.y = 0.08 + 0.04 * math.sin(t)
    head.rotation_euler.x = 0.06 * math.sin(t)
    arm_n.rotation_euler.y = -0.05 * math.sin(t)
    fore_n.rotation_euler.y = -0.12 - 0.12 * math.sin(t)
    held.rotation_euler.z = t
    arm_f.rotation_euler.y = 0.04 * math.sin(t + 1)
    twig.rotation_euler.x = 0.15 * math.sin(t)
    if i == 4:
        blink()


def walk(i, n):
    # slow, careful stilt steps: each peg lifted high and set down exactly
    t = rig.phase(i, n)
    for hp, kn, sgn in ((hip_n, knee_n, 1), (hip_f, knee_f, -1)):
        s = sgn * math.sin(t)
        hp.rotation_euler.y = -0.22 * s
        kn.rotation_euler.y = 0.45 * max(0.0, sgn * math.cos(t))
    body.location.z += 0.025 * abs(math.cos(t))
    body.rotation_euler.x = 0.04 * math.sin(t)
    head.rotation_euler.y = 0.18            # always watching the ground
    arm_n.rotation_euler.y = 0.05 * math.sin(t)
    arm_f.rotation_euler.y = -0.1 * math.sin(t)
    twig.rotation_euler.x = 0.2 * math.sin(2 * t)


def talk(i, n):
    t = rig.phase(i, n)
    head.rotation_euler.y = 0.05 * math.sin(2 * t)
    head.rotation_euler.x = -0.06 + 0.06 * math.sin(t)
    arm_n.rotation_euler.y = -0.3 + 0.08 * math.sin(2 * t)     # offers the apple
    fore_n.rotation_euler.y = -0.25
    arm_f.rotation_euler.y = -0.15 * abs(math.sin(t))
    body.location.z += 0.012 * abs(math.sin(2 * t))
    for e in eyes:
        e.scale = (1, 1, 1.0 if i % 2 else 0.8)


rig.render_character("bushel", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=8,
                     portrait=rig.above(HIP + 0.72, exclude=("neck", "apple", "arm", "fore", "upper", "palm", "finger", "held",
                                                             "shoulder", "elbow")),
                     portrait_yaw=40)
