"""Mercy (MED-4): a field-hospital orderly drone. White enamel egg, red bands,
a heart emblem, soft cyan visor, a rooftop beacon, two med-arms, hover jet."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=11)
WHITE, WHITE_LO, RED, CHROME, DARK = "#eceee9", "#c9ccc6", "#c8423a", "#b9c0c3", "#1b1f22"

root = pivot("root", (0, 0, 0))
rig.ground_marker()
core = pivot("core", (0, 0, 0.88), root)

shell = sphere("shell", 0.3, (0, 0, 0.88), M(WHITE, shadow=0.62), core, scale=(1.05, 0.92, 1.15))
torus("band", 0.3, 0.028, (0, 0, 0.8), M(RED), core)
torus("band2", 0.25, 0.018, (0, 0, 1.06), M(RED), core)
# heart emblem with a pulse line, on the near side
heart = [(0.5 * 16 * math.sin(t) ** 3 / 16, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 32)
         for t in [k * 2 * math.pi / 40 for k in range(40)]]
heart = [(x * 0.2, z * 0.2) for x, z in heart]
rig.prism("heart", heart, 0.012, (0.02, -0.29, 0.92), M(RED), core)
rig.prism("pulse", [(-0.06, 0.0), (-0.022, 0.0), (0.0, 0.045), (0.022, 0.0), (0.06, 0.0), (0.06, 0.009),
                   (0.027, 0.009), (0.0, 0.06), (-0.027, 0.009), (-0.06, 0.009)],
          0.006, (0.02, -0.298, 0.915), M(WHITE), core)   # a symmetric beat
for k in (-1, 0, 1):
    rig.oval("pip", (0.02 + k * 0.05, -0.292, 0.73), 0.028, 0.028, M("#c8423a"), core)
for z in (0.65, 1.12):
    for x in (-0.12, 0.12):
        sphere("rivet", 0.01, (x, -0.255 if z < 1 else -0.2, z), M(CHROME), core)
for x, z in [(-0.15, 0.95), (0.18, 0.7), (-0.05, 0.6)]:
    box("scuff", (0.05, 0.004, 0.015), (x, -0.27, z), M(WHITE_LO), core)
box("dent", (0.04, 0.004, 0.03), (-0.17, -0.262, 0.78), M("#a9aca6"), core)

# head dome and visor
cyl("collar", 0.13, 0.06, (0, 0, 1.2), M(CHROME), core)
head = pivot("head", (0, 0, 1.22), core)
sphere("dome", 0.17, (0, 0, 1.3), M(WHITE, shadow=0.62), head, scale=(1.1, 1, 0.85))
box("visor_back", (0.07, 0.24, 0.1), (0.135, 0, 1.31), M(DARK), head, bevel=0.04)
visor = pivot("visor", (0.17, 0, 1.31), head)
for y in (-0.06, 0.06):
    torus("lens_ring", 0.036, 0.008, (0.172, y, 1.31), M(CHROME), visor, rot=(0, math.pi / 2, 0))
    sphere("lens", 0.03, (0.168, y, 1.31), G("#7fe8e0", 3.0), visor)
sphere("lens_glint", 0.008, (0.2, -0.07, 1.322), G("#ffffff", 3.0), visor)
cyl("beacon_base", 0.05, 0.03, (0, 0, 1.44), M(CHROME), head)
beacon = cyl("beacon", 0.04, 0.07, (0, 0, 1.49), G("#ff6b4a", 2.5), head)
sphere("beacon_cap", 0.04, (0, 0, 1.525), M(CHROME), head, scale=(1, 1, 0.4))

# hover jet underneath
cyl("jet_ring", 0.15, 0.08, (0, 0, 0.56), M("#5d6468"), core)
jet = cyl("jet_glow", 0.11, 0.03, (0, 0, 0.51), G("#9fe9ff", 2.5), core)
for k in range(3):
    a = k * 2 * math.pi / 3 + 0.4
    box("fin", (0.12, 0.02, 0.1), (0.2 * math.cos(a), 0.2 * math.sin(a), 0.6), M(WHITE_LO), core, rot=(0, 0, a))

# med-arms
def arm(side):
    y = -0.3 if side == "n" else 0.3
    sh = pivot(f"arm_{side}", (0.05, y, 0.86), core)
    sphere(f"shoulder_{side}", 0.05, (0.05, y, 0.86), M(CHROME), sh)
    tube(f"upper_{side}", (0.05, y, 0.86), (0.2, y * 1.07, 0.72), 0.028, M(WHITE_LO), sh)
    fore = pivot(f"fore_{side}", (0.2, y * 1.07, 0.72), sh)
    sphere(f"elbow_{side}", 0.035, (0.2, y * 1.07, 0.72), M(CHROME), fore)
    tube(f"forearm_{side}", (0.2, y * 1.07, 0.72), (0.36, y * 1.07, 0.8), 0.024, M(WHITE), fore)
    if side == "n":
        cone("scanner", 0.04, 0.02, 0.08, (0.41, y * 1.07, 0.81), M(CHROME), fore, rot=(0, math.pi / 2, 0))
        tip = sphere("scan_tip", 0.022, (0.46, y * 1.07, 0.81), G("#7fe8e0", 3.0), fore)
    else:
        box("kit", (0.1, 0.06, 0.08), (0.4, y * 1.07, 0.8), M(RED), fore, bevel=0.012)
        box("kit_strap", (0.02, 0.065, 0.085), (0.4, y * 1.07, 0.8), M(WHITE), fore)
        tip = None
    return sh, fore, tip


arm_n, fore_n, tip = arm("n")
arm_f, fore_f, _ = arm("f")
zap = sphere("zap", 0.11, (0.55, -0.33, 0.81), G("#bff6ff", 4.0), fore_n)
halo = torus("heal_ring", 0.42, 0.02, (0, 0, 0.88), G("#9df0b0", 3.0), core)
zap.scale = (0, 0, 0)
halo.scale = (0, 0, 0)

# --- animation -------------------------------------------------------------------
L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    core.location.z += 0.035 * math.sin(t)
    arm_n.rotation_euler.y = 0.08 * math.sin(t + 0.6)
    arm_f.rotation_euler.y = 0.08 * math.sin(t + 1.4)
    head.rotation_euler.y = 0.04 * math.sin(t)
    beacon.scale = (1, 1, 1 + 0.25 * (i % 2))
    jet.scale = (1 + 0.1 * math.sin(2 * t),) * 2 + (1,)
    if i == 4:
        visor.scale = (1, 1, 0.15)


def walk(i, n):
    t = rig.phase(i, n)
    core.location.z += 0.03 * math.sin(2 * t)
    core.rotation_euler.y = 0.16
    head.rotation_euler.y = -0.1
    arm_n.rotation_euler.y = 0.35 + 0.1 * math.sin(t)
    arm_f.rotation_euler.y = 0.35 + 0.1 * math.sin(t + 1)
    fore_n.rotation_euler.y = 0.3
    fore_f.rotation_euler.y = 0.3
    beacon.scale = (1, 1, 1 + 0.25 * (i % 2))


def attack(i, n):
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.22), (1, 0.1)])
    core.rotation_euler.y = L(t, [(0, 0), (0.3, -0.1), (0.6, 0.18), (1, 0.05)])
    arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.5), (0.6, -0.9), (1, -0.3)])
    fore_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.6), (0.6, -0.1), (1, 0)])
    s = 1.0 if abs(t - 0.75) < 0.2 else 0.0
    zap.scale = (s, s, s)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    core.rotation_euler.y = -0.25 * k
    core.rotation_euler.x = 0.12 * k
    root.location.x = -0.1 * k
    core.location.z += 0.06 * k
    visor.scale = (1, 1, 0.3)
    arm_n.rotation_euler.y = 0.8 * k
    arm_f.rotation_euler.y = 0.6 * k


def skill(i, n):
    # Patch-up: arms open, a green ring pulses out
    t = i / (n - 1)
    core.location.z += L(t, [(0, 0), (0.5, 0.08), (1, 0.05)])
    arm_n.rotation_euler.y = L(t, [(0, 0), (0.5, 1.8), (1, 1.6)])
    arm_f.rotation_euler.y = L(t, [(0, 0), (0.5, 1.6), (1, 1.4)])
    s = L(t, [(0, 0.2), (0.4, 0.7), (1, 1.15)])
    halo.scale = (s, s, 1)
    beacon.scale = (1.3, 1.3, 1.5)


def ko(i, n):
    core.location.z -= 0.36
    core.rotation_euler.y = 0.4
    core.rotation_euler.x = -0.15
    visor.scale = (0.1, 0.1, 0.1)
    beacon.scale = (0.6, 0.6, 0.3)
    jet.scale = (0.01, 0.01, 0.01)
    arm_n.rotation_euler.y = -0.5
    arm_f.rotation_euler.y = -0.4


rig.render_character("mercy", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                ("hurt", 2, hurt), ("skill", 4, skill), ("ko", 1, ko)],
                     fps=12, portrait=rig.above(0.82, exclude=("forearm", "scanner", "scan_tip", "kit", "zap", "heal")))
