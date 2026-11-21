"""Scarecrow sentry: an orchard scarecrow someone armed. A crooked post and
crossbar planted in a mound, a stitched burlap sack head with one red camera lens
sewn in, a floppy torn hat, a ragged coat stuffed with straw, and an old rifle
turret clamped where the right arm should be. It doesn't walk."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=409)
POST, POST_LO, BURLAP, BURLAP_LO, CORD = "#7a5a3a", "#5e4429", "#b4935f", "#8f7146", "#4a3622"
COAT, COAT_LO, PATCH, STRAW, HAT = "#5f5540", "#4a4232", "#7d4a35", "#d9bf6a", "#6b5a3a"
IRON, STEEL, STOCK, MUD, EYE = "#2e2c28", "#8d8f84", "#6e4d33", "#4e3f2c", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
sphere("mound", 0.36, (0, 0, 0.0), M(MUD), root, scale=(1.2, 1.0, 0.4))
for x, y in [(0.25, -0.15), (-0.2, -0.2), (0.05, 0.25)]:
    cone("weed", 0.03, 0.0, 0.16, (x, y, 0.1), M("#6f8a3a"), root, verts=5)
rig.prism("stake", [(-0.02, 0.0), (0.02, 0.0), (0.0, 0.2)], 0.02, (-0.35, -0.1, 0.0), M(POST_LO), root)

sway = pivot("sway", (0, 0, 0.1), root)
tube("post", (0, 0, 0.0), (0.0, 0, 1.95), 0.05, M(POST), sway)
tube("crossbar", (-0.05, -0.55, 1.55), (-0.05, 0.55, 1.6), 0.04, M(POST), sway)
torus("lashing", 0.055, 0.015, (0.0, 0, 1.56), M(CORD), sway)

# --- the coat ---
coat = pivot("coat", (0, 0, 1.55), sway)
rig.prism("coat_back", [(-0.2, 0.0), (0.2, 0.0), (0.24, -0.7), (0.12, -0.78), (0.04, -0.68), (-0.06, -0.8),
                        (-0.16, -0.7), (-0.25, -0.74)], 0.32, (0, 0, 1.6), M(COAT), coat, bevel=0.02)
rig.prism("coat_lapel", [(0.17, -0.02), (0.22, -0.02), (0.18, -0.4), (0.12, -0.3)], 0.33, (0, 0, 1.6), M(COAT_LO), coat)
box("coat_patch", (0.14, 0.01, 0.12), (-0.05, -0.17, 1.2), M(PATCH), coat, rot=(0, 0.15, 0))
for k in range(3):
    box("stitch", (0.16, 0.012, 0.008), (-0.05, -0.176, 1.15 + 0.05 * k), M(CORD), coat, rot=(0, 0.15, 0))
for k in range(3):
    sphere("button", 0.016, (0.2, -0.06, 1.48 - 0.15 * k), M("#2a2620"), coat)
tube("rope_belt", (0.21, -0.17, 1.08), (-0.21, -0.17, 1.1), 0.014, M(CORD), coat)
# sleeves hang from the crossbar; straw pokes out the cuffs and the hem
sleeve_l = pivot("sleeve_far", (-0.05, 0.4, 1.58), sway)
tube("sleeve_far", (-0.05, 0.25, 1.58), (-0.02, 0.58, 1.5), 0.08, M(COAT_LO), sleeve_l)
for k in range(5):
    a = k * 1.2
    tube("straw", (-0.02, 0.6, 1.5), (-0.02 + 0.08 * math.cos(a), 0.68 + 0.04 * math.sin(a), 1.44 - 0.06 * k % 0.1),
         0.008, M(STRAW), sleeve_l)
hem = []
for k in range(7):
    x = -0.2 + 0.065 * k
    hem.append(tube("straw", (x, -0.12 + 0.03 * (k % 3), 0.86), (x + 0.03 * math.sin(k * 2), -0.14, 0.72 - 0.03 * (k % 2)),
                    0.009, M(STRAW), coat))

# --- the sack head ---
head = pivot("head", (0, 0, 1.92), sway)
sack = sphere("sack_head", 0.21, (0.02, 0, 2.08), M(BURLAP), head, scale=(1.0, 0.95, 1.05))
torus("neck_tie", 0.09, 0.025, (0.0, 0, 1.9), M(CORD), head)
cone("sack_neck", 0.1, 0.14, 0.12, (0.0, 0, 1.84), M(BURLAP_LO), head, verts=10)
FACE = math.radians(-30)
fx, fy = 0.2 * math.cos(FACE), 0.2 * math.sin(FACE)
# one camera lens sewn in; the other eye is a stitched X
cyl("lens_ring", 0.06, 0.05, (fx, fy, 2.11), M(IRON), head, rot=(0, math.pi / 2, FACE))
eye = sphere("eye", 0.04, (fx + 0.03 * math.cos(FACE), fy + 0.03 * math.sin(FACE), 2.11), G(EYE, 4.0), head)
for a in (0.7, -0.7):
    box("x_stitch", (0.006, 0.07, 0.012), (0.17, 0.05, 2.11), M(CORD), head, rot=(a, 0, FACE + 0.2))
for k in range(5):
    box("mouth_stitch", (0.008, 0.012, 0.04), (0.198 + 0.004 * k, -0.08 + 0.035 * k, 2.0), M(CORD), head,
        rot=(0, 0, FACE))
tube("mouth_seam", (0.2, -0.09, 2.0), (0.2, 0.08, 2.0), 0.005, M(CORD), head)
# floppy torn hat
hat = pivot("hat", (0.0, 0, 2.24), head)
rig.prism("hat_brim", [(math.cos(a) * r, math.sin(a) * r) for a, r in
                       [(k * math.pi / 8, 0.34 if k % 5 else 0.27) for k in range(16)]], 0.02, (0.0, 0, 2.24), M(HAT),
          hat, plane="XY", rot=(0.12, -0.18, 0))
cone("hat_crown", 0.17, 0.12, 0.2, (-0.02, 0.0, 2.34), M(HAT), hat, rot=(0.1, -0.15, 0))
cyl("hat_band", 0.165, 0.035, (-0.01, 0.0, 2.27), M(PATCH), hat, rot=(0.1, -0.15, 0))
for k in range(4):
    tube("hat_straw", (0.0, -0.2 + 0.1 * k, 2.2), (0.05, -0.24 + 0.12 * k, 2.08), 0.007, M(STRAW), hat)

# --- the rifle turret on the near end of the crossbar ---
mount = pivot("mount", (-0.05, -0.55, 1.57), sway)
box("clamp", (0.14, 0.12, 0.14), (-0.05, -0.55, 1.57), M(IRON), mount, bevel=0.02)
cyl("bolt", 0.025, 0.18, (-0.05, -0.55, 1.57), M(STEEL), mount, rot=(math.pi / 2, 0, 0))
gun = pivot("gun", (-0.02, -0.55, 1.5), mount)
box("rifle_action", (0.32, 0.08, 0.12), (0.08, -0.6, 1.47), M(IRON), gun, bevel=0.01)
box("rifle_stock", (0.32, 0.07, 0.11), (-0.18, -0.6, 1.44), M(STOCK), gun, bevel=0.015, rot=(0, -0.12, 0))
tube("rifle_barrel", (0.2, -0.6, 1.48), (0.78, -0.6, 1.48), 0.026, M(IRON), gun)
cyl("rifle_muzzle", 0.036, 0.07, (0.79, -0.6, 1.48), M("#151412"), gun, rot=(0, math.pi / 2, 0))
cyl("rifle_scope", 0.032, 0.2, (0.1, -0.6, 1.57), M(IRON), gun, rot=(0, math.pi / 2, 0))
box("ammo_drum", (0.12, 0.09, 0.16), (0.04, -0.6, 1.37), M("#55603e"), gun, bevel=0.015)
tube("cable", (-0.1, -0.5, 1.55), (-0.14, -0.1, 1.92), 0.014, M("#1b1b1b"), sway)
flash = cone("flash", 0.06, 0.0, 0.2, (0.9, -0.6, 1.48), G("#ffb347", 2.4), gun, rot=(0, math.pi / 2, 0), verts=8)
flash.scale = (0, 0, 0)
straws = []
for k in range(5):
    s = tube("loose_straw", (0, 0, 0), (0.06, 0.0, 0.03), 0.008, M(STRAW), root)
    s.location = (0.1 - 0.08 * k, -0.3, 1.3 + 0.12 * k)
    s.rotation_euler = (0, 0.9 * k, 0.4)
    s.scale = (0, 0, 0)
    straws.append(s)


def idle(i, n):
    # creaking in the wind, the turret sweeping the rows
    t = rig.phase(i, n)
    sway.rotation_euler.x = 0.02 * math.sin(t)
    sway.rotation_euler.y = 0.015 * math.sin(t + 1)
    coat.rotation_euler.x = 0.05 * math.sin(t + 0.5)
    head.rotation_euler.z = 0.12 * math.sin(t)
    head.rotation_euler.x = 0.06 * math.sin(t)
    gun.rotation_euler.z = 0.15 * math.sin(t)
    hat.rotation_euler.x = 0.04 * math.sin(t + 2)
    sleeve_l.rotation_euler.x = 0.1 * math.sin(t + 1)
    eye.scale = (1, 1, 1) if i != 3 else (1, 1, 0.3)


def attack(i, n):
    t = i / (n - 1)
    head.rotation_euler.z = 0.0
    gun.rotation_euler.y = L(t, [(0, 0), (0.25, 0.05), (0.5, -0.12), (0.75, -0.04), (1, 0)])
    gun.location.x = -0.05 if i in (2, 3) else 0.0
    sway.rotation_euler.y = L(t, [(0, 0), (0.5, -0.04), (1, 0)])
    coat.rotation_euler.x = L(t, [(0, 0), (0.5, 0.12), (1, 0.02)])
    if i in (2, 3):
        s = 1.0 if i == 2 else 0.6
        flash.scale = (s, s, s)
    eye.scale = (1.3, 1.3, 1.3)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    sway.rotation_euler.y = -0.12 * k
    sway.rotation_euler.x = 0.05 * k
    head.rotation_euler.y = -0.3 * k
    hat.location.z += 0.08 * k
    hat.rotation_euler.y = -0.3 * k
    coat.rotation_euler.x = -0.15 * k
    eye.scale = (1, 1, 0.3)
    for j, s in enumerate(straws):
        s.scale = (k, k, k)
        s.location.x -= 0.15 * k * j


def ko(i, n):
    sway.rotation_euler.y = -0.35
    sway.rotation_euler.x = 0.12
    head.rotation_euler.y = 0.6
    head.rotation_euler.x = 0.3
    hat.location.z -= 0.06
    hat.rotation_euler = (0.25, 0.45, 0.0)       # knocked down over the lens
    gun.rotation_euler.y = 0.8
    coat.rotation_euler.x = 0.1
    eye.scale = (0, 0, 0)
    for j, s in enumerate(straws):
        s.scale = (1, 1, 1)
        s.location = (-0.5 + 0.18 * j, -0.3, 0.06)


rig.render_character("scarecrow_sentry", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt), ("ko", 1, ko)],
                     fps=10, height_px=448)
