"""Crow drone: a scavenger scout that picks over no-man's land. A black gunmetal
crow body, a long hooked sensor beak, one red lens eye, a camera pod for a crop,
grabber talons, and big tattered wings of black paper stretched on wire spars,
held high and flapping. It hovers."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=406)
BLACK, BLACK_HI, PAPER, PAPER_LO = "#2a2a2c", "#3e3f44", "#262529", "#1a1a1c"
WIRE, RUST, BEAK, EYE = "#8d8f84", "#8a4a2b", "#c27a35", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
rig.ground_marker()
Z = 1.0
core = pivot("core", (0, 0, Z), root)

# --- body ---
sphere("body", 0.2, (0.0, 0, Z), M(BLACK), core, scale=(1.5, 0.8, 0.8))
sphere("breast", 0.16, (0.12, 0, Z - 0.04), M(BLACK_HI), core, scale=(1.1, 0.85, 0.9))
for k in range(3):
    torus("body_band", 0.15 - 0.01 * k, 0.01, (-0.08 - 0.08 * k, 0, Z + 0.01), M(WIRE), core, rot=(0, math.pi / 2, 0))
cyl("crop_cam", 0.06, 0.08, (0.2, 0, Z - 0.15), M(BLACK_HI), core)
sphere("crop_lens", 0.04, (0.22, -0.03, Z - 0.19), M("#3c5a6a", shadow=0.4), core)
# head and beak
head = pivot("head", (0.25, 0, Z + 0.06), core)
sphere("head", 0.12, (0.3, 0, Z + 0.1), M(BLACK), head, scale=(1.15, 0.9, 0.95))
rig.prism("beak_top", [(0.38, 0.13), (0.66, 0.06), (0.7, 0.02), (0.64, 0.03), (0.38, 0.06)], 0.07, (0, 0, Z),
          M(BEAK), head, bevel=0.01)
rig.prism("beak_hook", [(0.64, 0.03), (0.7, 0.02), (0.69, -0.02)], 0.05, (0, 0, Z), M(RUST), head)
jaw = pivot("jaw", (0.38, 0, Z + 0.06), head)
rig.prism("beak_low", [(0.38, 0.05), (0.6, 0.03), (0.38, 0.0)], 0.06, (0, 0, Z), M("#9a5a2a"), jaw)
cyl("eye_socket", 0.042, 0.04, (0.36, -0.085, Z + 0.13), M("#101012"), head, rot=(math.pi / 2, 0, 0))
eye = sphere("eye", 0.03, (0.365, -0.105, Z + 0.13), G(EYE, 4.0), head)
box("brow", (0.1, 0.03, 0.02), (0.36, -0.09, Z + 0.175), M(BLACK_HI), head, rot=(0.2, 0, -0.3))
tube("whisker_aerial", (0.22, 0.04, Z + 0.18), (0.12, 0.06, Z + 0.36), 0.006, M(WIRE), head)
sphere("aerial_tip", 0.014, (0.12, 0.06, Z + 0.36), G(EYE, 2.5), head)

# --- tail: a fan of torn paper strips ---
tail = pivot("tail", (-0.26, 0, Z + 0.02), core)
for k, (dy, ln) in enumerate([(-0.07, 0.36), (-0.025, 0.42), (0.025, 0.38), (0.07, 0.3)]):
    rig.prism("tail_feather", [(0, -0.035), (-ln, -0.05), (-ln + 0.05, 0.0), (-ln, 0.05), (0, 0.035)], 0.012,
              (-0.24, dy, Z + 0.02), M(PAPER if k % 2 else PAPER_LO), tail, rot=(0, 0.12 * (k - 1.5) - 0.1, 0))


# --- wings: wire spars with torn black paper ---
def wing(side):
    s = -1 if side == "n" else 1
    w = pivot(f"wing_{side}", (0.02, 0.1 * s, Z + 0.08), core)
    span = 0.95
    # leading edge in front (+x), torn trailing edge behind (-x); v goes out along the span
    pts = [(0.08, 0.0), (0.1, span * 0.45), (0.0, span * 0.85), (-0.1, span), (-0.16, span * 0.86),
           (-0.26, span * 0.9), (-0.24, span * 0.7), (-0.36, span * 0.72), (-0.3, span * 0.5), (-0.4, span * 0.46),
           (-0.3, span * 0.3), (-0.36, span * 0.18), (-0.22, span * 0.12), (-0.24, 0.0)]
    pts = [(u, v * s) for u, v in pts]
    if s > 0:
        pts = pts[::-1]
    mat = M(PAPER if side == "n" else PAPER_LO, shadow=0.7)
    rig.prism(f"wing_paper_{side}", pts, 0.012, (0.02, 0.1 * s, Z + 0.08), mat, w, plane="XY")
    tube(f"spar_{side}", (0.1, 0.1 * s, Z + 0.09), (0.1, (0.1 + span * 0.45) * s, Z + 0.09), 0.012, M(WIRE), w)
    tube(f"spar2_{side}", (0.1, (0.1 + span * 0.45) * s, Z + 0.09), (-0.08, (0.1 + span) * s, Z + 0.09), 0.01,
         M(WIRE), w)
    for k in range(3):
        v = span * (0.3 + 0.25 * k)
        tube(f"rib_{side}", (0.06, (0.1 + v * 0.8) * s, Z + 0.09), (-0.22, (0.1 + v) * s, Z + 0.09), 0.006, M(WIRE), w)
    return w


wing_f = wing("f")
wing_n = wing("n")


# --- talons ---
claws = pivot("claws", (0.05, 0, Z - 0.12), core)
for y in (-0.06, 0.06):
    tube("leg", (0.05, y, Z - 0.12), (0.08, y, Z - 0.32), 0.016, M(WIRE), claws)
    for dx in (-0.05, 0.0, 0.05):
        tube("talon", (0.08, y, Z - 0.32), (0.08 + dx + 0.02, y + dx * 0.4, Z - 0.4), 0.01, M("#1b1b1b"), claws)
flash = sphere("flash", 0.06, (0.72, -0.02, Z + 0.04), G("#ffd36a", 5.0), head)
flash.scale = (0, 0, 0)
scraps = []
for k in range(3):
    sc = box("scrap", (0.08, 0.06, 0.01), (-0.1 + 0.15 * k, -0.2, Z - 0.4), M(PAPER), root, rot=(0.6 * k, 0.4, k))
    sc.scale = (0, 0, 0)
    scraps.append(sc)


def flap(a):
    """a in -1 (wings low) .. 1 (wings high); the V never fully drops, so the shape reads."""
    up = 0.75 + 0.5 * a
    wing_n.rotation_euler.x = -up
    wing_f.rotation_euler.x = up
    wing_n.rotation_euler.z = 0.1 * a
    wing_f.rotation_euler.z = -0.1 * a


def idle(i, n):
    t = rig.phase(i, n)
    flap(math.cos(t))
    core.location.z += 0.06 * math.sin(t)
    head.rotation_euler.z = [0.0, 0.0, -0.25, -0.25, 0.1, 0.0][i]     # jerky bird head turns
    tail.rotation_euler.y = 0.08 * math.sin(t)
    claws.rotation_euler.y = 0.1 * math.sin(t)


def walk(i, n):
    t = rig.phase(i, n)
    flap(math.cos(t))
    core.location.z += 0.05 * math.sin(t + 0.6)
    core.rotation_euler.y = 0.18
    tail.rotation_euler.y = -0.1
    claws.rotation_euler.y = 0.35


def attack(i, n):
    # rear up, wings high, then dive and stab with the beak
    t = i / (n - 1)
    flap(L(t, [(0, 0), (0.3, 1.0), (0.6, -0.8), (1, 0.2)]))
    root.location.x = L(t, [(0, 0), (0.3, -0.1), (0.6, 0.55), (1, 0.2)])
    core.location.z += L(t, [(0, 0), (0.3, 0.15), (0.6, -0.3), (1, -0.05)])
    core.rotation_euler.y = L(t, [(0, 0), (0.3, -0.3), (0.6, 0.55), (1, 0.1)])
    jaw.rotation_euler.y = L(t, [(0, 0), (0.3, 0.5), (0.6, 0.0), (1, 0.0)])
    claws.rotation_euler.y = L(t, [(0, 0), (0.3, -0.5), (0.6, 0.4), (1, 0.1)])
    s = 1.0 if i == 3 else 0.0
    flash.scale = (s, s, s)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    flap(-0.6 * k + 0.2)
    core.rotation_euler.y = -0.3 * k
    core.rotation_euler.x = 0.35 * k
    root.location.x = -0.12 * k
    eye.scale = (1, 1, 0.3)
    for j, sc in enumerate(scraps[:2]):
        sc.scale = (k, k, k)
        sc.location.z += 0.5 + 0.2 * j


def ko(i, n):
    core.location.z -= Z - 0.42                # talons in the mud
    core.rotation_euler.x = 0.6
    core.rotation_euler.y = 0.15
    wing_n.rotation_euler.x = 0.05
    wing_f.rotation_euler.x = 1.3
    head.rotation_euler.y = 0.4
    eye.scale = (0, 0, 0)
    for sc in scraps:
        sc.scale = (1, 1, 1)


rig.render_character("crow_drone", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                     ("hurt", 2, hurt), ("ko", 1, ko)], fps=14, height_px=384)
