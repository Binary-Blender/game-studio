"""Lieutenant Vane, of the Other Line: a tall, thin sniper bot, very formal and
very lonely. Long stilt legs in polished boots, a slate-blue greatcoat with long
tails, a high brick-red collar and brass buttons, a narrow head under a peaked
cap, one long brass scope for an eye (the other eye a small dim lamp), and a
rifle longer than he is tall, held upright at his side. Hands clasped behind his
back. The Other Line's mark is a cream diamond on a dark plate."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=403)
SLATE, SLATE_HI, SLATE_LO, IRON = "#4f6378", "#5f758b", "#3c4c5d", "#262b31"
BRICK, BRASS, BRASS_LO, CREAM, BOOT = "#a8503a", "#c9a24f", "#957631", "#ddd5b8", "#1d1f22"
STOCK, LENS = "#6e4d33", "#9fe3ff"
L = rig.keys

root = pivot("root", (0, 0, 0))
HIP = 1.22


def leg(side):
    y = -0.09 if side == "n" else 0.09
    hip = pivot(f"hip_{side}", (0, y, HIP), root)
    tube(f"thigh_{side}", (0, y, HIP), (0.02, y, 0.66), 0.04, M(SLATE_LO), hip)
    knee = pivot(f"knee_{side}", (0.02, y, 0.66), hip)
    sphere(f"knee_{side}", 0.045, (0.02, y, 0.66), M(IRON), knee)
    tube(f"boot_{side}", (0.02, y, 0.62), (0.0, y, 0.08), 0.05, M(BOOT), knee)
    box(f"sole_{side}", (0.22, 0.08, 0.05), (0.05, y, 0.025), M(BOOT), knee, bevel=0.015)
    return hip, knee


hip_f, knee_f = leg("f")
hip_n, knee_n = leg("n")

# --- the greatcoat body ---
body = pivot("body", (0, 0, HIP), root)
coat = box("coat", (0.26, 0.26, 0.78), (0, 0, HIP + 0.4), M(SLATE), body, bevel=0.07)
box("chest", (0.24, 0.24, 0.26), (0.02, 0, HIP + 0.66), M(SLATE_HI), body, bevel=0.07)
box("belt", (0.28, 0.28, 0.05), (0, 0, HIP + 0.28), M(IRON), body, bevel=0.015)
box("buckle", (0.02, 0.06, 0.04), (0.145, 0, HIP + 0.28), M(BRASS), body)
# coat tails hang behind, down past the knees
tails = pivot("tails", (-0.08, 0, HIP + 0.3), body)
rig.prism("tail_n", [(-0.02, 0.32), (-0.14, 0.32), (-0.24, -0.38), (-0.06, -0.3)], 0.02, (0, -0.06, HIP), M(SLATE),
          tails)
rig.prism("tail_f", [(-0.02, 0.32), (-0.14, 0.32), (-0.26, -0.34), (-0.08, -0.26)], 0.02, (0, 0.06, HIP),
          M(SLATE_LO), tails)
for z in (0.62, 0.52, 0.42, 0.34):
    sphere("button", 0.014, (0.135, -0.05, HIP + z + 0.04), M(BRASS), body)
    sphere("button", 0.014, (0.135, 0.05, HIP + z + 0.04), M(BRASS), body)
# the Other Line's mark on the sleeve plate comes with the arm; a cream piping down the front
box("piping", (0.005, 0.012, 0.5), (0.132, -0.08, HIP + 0.5), M(CREAM), body)
# high collar
box("collar", (0.2, 0.22, 0.1), (0.0, 0, HIP + 0.83), M(BRICK), body, bevel=0.025)
rig.flat("collar_tab", rig.rect_pts(0.06, 0.04), (0.03, -0.115, HIP + 0.83), M(BRASS), body)
# epaulettes
for y in (-0.15, 0.15):
    box("epaulette", (0.14, 0.08, 0.03), (0.0, y, HIP + 0.79), M(BRASS), body, bevel=0.01)
    for k in range(4):
        tube("fringe", (-0.05 + 0.033 * k, y * 1.25, HIP + 0.78), (-0.05 + 0.033 * k, y * 1.3, HIP + 0.72), 0.006,
             M(BRASS_LO), body)
# a dried flower in the buttonhole: someone sent it once
tube("flower_stem", (0.14, -0.08, HIP + 0.7), (0.17, -0.1, HIP + 0.78), 0.005, M("#5a6a3a"), body)
sphere("flower", 0.022, (0.17, -0.1, HIP + 0.785), M("#c9b8d8"), body)

# --- head: narrow, under a peaked cap, one long scope eye ---
cyl("neck", 0.04, 0.12, (0.0, 0, HIP + 0.9), M(IRON), body)
head = pivot("head", (0.0, 0, HIP + 0.9), body)
skull = box("head_shell", (0.2, 0.16, 0.24), (0.02, 0, HIP + 1.06), M(SLATE_HI), head, bevel=0.05)
box("jaw", (0.12, 0.14, 0.05), (0.07, 0, HIP + 0.95), M(SLATE_LO), head, bevel=0.015)
box("mouth", (0.005, 0.07, 0.008), (0.13, -0.01, HIP + 0.97), M(IRON), head)
scope = pivot("scope", (0.1, -0.045, HIP + 1.07), head)
cyl("scope_tube", 0.032, 0.24, (0.2, -0.045, HIP + 1.07), M(BRASS), scope, rot=(0, math.pi / 2, 0))
cyl("scope_hood", 0.042, 0.06, (0.32, -0.045, HIP + 1.07), M(BRASS_LO), scope, rot=(0, math.pi / 2, 0))
for x in (0.14, 0.24):
    torus("scope_ring", 0.034, 0.008, (x, -0.045, HIP + 1.07), M(IRON), scope, rot=(0, math.pi / 2, 0))
lens = cyl("scope_lens", 0.03, 0.01, (0.352, -0.045, HIP + 1.07), G(LENS, 3.0), scope, rot=(0, math.pi / 2, 0))
eye_dim = sphere("eye_dim", 0.016, (0.12, 0.045, HIP + 1.08), G("#6e8aa0", 1.6), head)
cap = pivot("cap", (0.0, 0, HIP + 1.17), head)
cyl("cap_band", 0.115, 0.06, (0.0, 0, HIP + 1.2), M(IRON), cap)
cyl("cap_crown", 0.15, 0.06, (0.01, 0, HIP + 1.26), M(SLATE), cap, rot=(0, -0.1, 0))
cyl("cap_top", 0.148, 0.012, (0.012, 0, HIP + 1.293), M(SLATE_HI), cap, rot=(0, -0.1, 0))
rig.prism("cap_peak", [(0.08, 0.0), (0.22, -0.035), (0.23, -0.05), (0.09, -0.02)], 0.2, (0, 0, HIP + 1.19), M(BOOT),
          cap)
box("cap_piping", (0.003, 0.18, 0.012), (0.117, 0, HIP + 1.23), M(BRICK), cap)
rig.diamond("cap_badge", (0.08, -0.105, HIP + 1.22), 0.05, M(CREAM), cap)

# --- arms: the near hand clasped behind the back, the far one on the rifle ---
def arm(side):
    y = -0.17 if side == "n" else 0.17
    sh = pivot(f"arm_{side}", (0.0, y, HIP + 0.76), body)
    sphere(f"shoulder_{side}", 0.045, (0.0, y, HIP + 0.76), M(SLATE_LO), sh)
    elbow = (-0.06, y * 1.05, HIP + 0.46)
    tube(f"upper_{side}", (0.0, y, HIP + 0.76), elbow, 0.035, M(SLATE), sh)
    fore = pivot(f"fore_{side}", elbow, sh)
    tube(f"forearm_{side}", elbow, (0.02, y * 1.02, HIP + 0.2), 0.032, M(SLATE), fore)
    torus(f"cuff_{side}", 0.034, 0.012, (0.0, y * 1.03, HIP + 0.26), M(BRICK), fore)
    sphere(f"glove_{side}", 0.04, (0.025, y * 1.02, HIP + 0.17), M(CREAM), fore)
    return sh, fore


arm_f, fore_f = arm("f")
arm_n, fore_n = arm("n")
box("sleeve_plate", (0.07, 0.01, 0.07), (-0.02, -0.21, HIP + 0.65), M(IRON), arm_n, rot=(0, -0.2, 0))
rig.diamond("sleeve_mark", (-0.02, -0.217, HIP + 0.65), 0.05, M(CREAM), arm_n)

# --- the rifle, upright at his far side, butt on the ground ---
rifle = pivot("rifle", (0.05, 0.27, 0.0), root)
box("rifle_butt", (0.1, 0.04, 0.26), (0.05, 0.27, 0.15), M(STOCK), rifle, bevel=0.015)
box("rifle_stock", (0.05, 0.035, 0.5), (0.05, 0.27, 0.52), M(STOCK), rifle, bevel=0.01)
box("rifle_action", (0.06, 0.04, 0.2), (0.05, 0.27, 0.86), M(IRON), rifle, bevel=0.01)
cyl("rifle_scope", 0.022, 0.24, (0.0, 0.27, 0.9), M(IRON), rifle)
tube("rifle_barrel", (0.06, 0.27, 0.95), (0.06, 0.27, 2.55), 0.014, M(IRON), rifle)
cyl("rifle_muzzle", 0.022, 0.07, (0.06, 0.27, 2.56), M(BOOT), rifle)
tube("rifle_sling", (0.08, 0.255, 0.3), (0.08, 0.255, 1.4), 0.008, M("#5a4a30"), rifle)
flash = cone("muzzle_flash", 0.05, 0.0, 0.18, (0.06, 0.27, 2.7), G("#ffd36a", 5), rifle, verts=8)
flash.scale = (0, 0, 0)
rig.weather(coat, body, faces=("-Y",), rust=2, base="#6a7f95", scuffs=3, scale=0.6, inset=0.12)


# --- animation -------------------------------------------------------------------
def far_hand_on_rifle():
    arm_f.rotation_euler.y = -0.15
    arm_f.rotation_euler.x = -0.25
    fore_f.rotation_euler.y = -0.5


def idle(i, n):
    # at attention, hardly moving; the scope eye refocuses, a little sigh
    t = rig.phase(i, n)
    arm_n.rotation_euler.y = 0.2
    arm_n.rotation_euler.x = 0.25
    fore_n.rotation_euler.y = 0.55
    far_hand_on_rifle()
    body.location.z += 0.006 * math.sin(t)
    head.rotation_euler.y = [0.0, 0.0, 0.04, 0.08, 0.04, 0.0][i]          # glances down, lonely
    scope.location.x += [0.0, 0.015, 0.03, 0.015, 0.0, 0.0][i]
    lens.scale = (1, 1, 1) if i != 2 else (1.3, 1.3, 1.3)
    tails.rotation_euler.y = 0.03 * math.sin(t)


def walk(i, n):
    # a stiff, measured march, the rifle carried at his side
    t = rig.phase(i, n)
    for hp, kn, sgn in ((hip_n, knee_n, 1), (hip_f, knee_f, -1)):
        s = sgn * math.sin(t)
        hp.rotation_euler.y = -0.3 * s
        kn.rotation_euler.y = 0.35 * max(0.0, sgn * math.cos(t))
    body.location.z += 0.02 * abs(math.cos(t))
    arm_n.rotation_euler.y = 0.3 * math.sin(t)
    far_hand_on_rifle()
    rifle.rotation_euler.y = -0.05
    rifle.location.z += 0.04
    rifle.location.x += 0.03 * math.sin(t)
    tails.rotation_euler.y = 0.12 + 0.05 * math.sin(2 * t)


def talk(i, n):
    # formal: a crisp nod, the near hand opens toward the listener
    t = rig.phase(i, n)
    far_hand_on_rifle()
    arm_n.rotation_euler.y = -0.5
    fore_n.rotation_euler.y = -0.7 + 0.1 * math.sin(2 * t)
    head.rotation_euler.y = [0.0, 0.08, 0.0, -0.03][i]
    lens.scale = (1, 1, 1) if i % 2 else (1.2, 1.2, 1.2)
    body.location.z += 0.005 * math.sin(2 * t)


rig.render_character("lieutenant_vane", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=8,
                     portrait=rig.above(HIP + 0.74, exclude=("flower", "rifle", "muzzle", "arm", "upper", "fore", "glove",
                                                             "shoulder", "epaulette", "fringe", "cuff")),
                     portrait_yaw=40)
