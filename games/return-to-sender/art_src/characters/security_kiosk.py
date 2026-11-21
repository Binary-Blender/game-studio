"""Security kiosk: a bolted-down mall security post. A navy booth on a hazard-
striped plinth with a gold shield, a card reader and speaker grilles, a CCTV
camera on a jointed arm for a head (one red lens), a beacon on its roof, and a
red-and-white car-park barrier arm that it brings down like a club. Stationary:
its walk is its idle."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=131)
NAVY, NAVY_LO, NAVY_HI, GOLD, DARK, CHROME = "#2f3d5e", "#25314c", "#40527a", "#d0a648", "#1d1f24", "#c3c9cc"
CAM = "#d9d6cc"
L = rig.keys
root = pivot("root", (0, 0, 0))

# plinth and booth
box("plinth", (0.78, 0.66, 0.14), (0, 0, 0.07), M("#3a3d44"), root, bevel=0.02)
rig.hazard("plinth_hazard", (0.74, 0.06), (0, -0.334, 0.07), root, n=9)
rig.hazard("plinth_hazard_x", (0.62, 0.06), (0.394, 0, 0.07), root, n=8, face="+X")
for x in (-0.33, 0.33):
    sphere("bolt", 0.022, (x, -0.3, 0.145), M(CHROME), root)
body = pivot("body", (0, 0, 0.14), root)
booth = box("booth", (0.62, 0.52, 0.78), (0, 0, 0.53), M(NAVY), body, bevel=0.04)
rig.prism("desk", [(-0.34, 0.9), (0.36, 0.9), (0.42, 0.98), (-0.34, 1.0)], 0.56, (0, 0, 0), M(NAVY_HI), body, bevel=0.015)
box("trim", (0.63, 0.53, 0.04), (0, 0, 0.2), M(CHROME), body, bevel=0.01)
# front panel: a gold shield and a card reader
shield = [(-0.09, 0.08), (0.09, 0.08), (0.09, -0.02), (0.0, -0.11), (-0.09, -0.02)]
rig.flat("shield", shield, (-0.08, -0.263, 0.66), M(GOLD), body)
rig.flat("shield_in", [(u * 0.7, v * 0.7) for u, v in shield], (-0.08, -0.266, 0.66), M(NAVY_LO), body)
rig.star("shield_star", (-0.08, -0.269, 0.665), 0.04, M(GOLD), body)
box("reader", (0.1, 0.02, 0.16), (0.17, -0.268, 0.62), M(DARK), body, bevel=0.01)
box("reader_slot", (0.07, 0.024, 0.008), (0.17, -0.27, 0.66), M("#4a4f56"), body)
reader_led = box("reader_led", (0.02, 0.025, 0.02), (0.17, -0.27, 0.58), G("#ff3a2a", 3.0), body)
for k in range(4):
    box("grille", (0.006, 0.18, 0.012), (0.313, 0.0, 0.45 + 0.03 * k), M(DARK), body)
rig.weather(booth, body, faces=("-Y", "+X"), rust=2, scuffs=2, base=NAVY_HI, scale=0.8)
box("flood_line", (0.625, 0.525, 0.05), (0, 0, 0.3), M("#202a40"), body)
# beacon on the roof
box("beacon_base", (0.12, 0.12, 0.04), (-0.22, 0.12, 1.0), M(DARK), body, bevel=0.01)
beacon = sphere("beacon", 0.07, (-0.22, 0.12, 1.06), G("#ff8a2a", 3.0), body, scale=(1, 1, 1.15))
beacon_off = sphere("beacon_off", 0.071, (-0.22, 0.12, 1.06), M("#7a4a2a"), body, scale=(1, 1, 1.15))
beacon_off.scale = (0, 0, 0)
# the CCTV head on a jointed arm
mast = pivot("mast", (-0.05, 0.05, 1.0), body)
tube("mast", (-0.05, 0.05, 0.98), (-0.05, 0.05, 1.3), 0.035, M(CHROME), mast)
sphere("mast_joint", 0.05, (-0.05, 0.05, 1.3), M(DARK), mast)
head = pivot("head", (-0.05, 0.05, 1.3), mast)
tube("cam_arm", (-0.05, 0.05, 1.3), (0.08, 0.05, 1.42), 0.03, M(CHROME), head)
cam = pivot("cam", (0.08, 0.05, 1.42), head)
box("cam_body", (0.34, 0.16, 0.15), (0.17, 0.05, 1.42), M(CAM), cam, bevel=0.03)
box("cam_hood", (0.4, 0.2, 0.025), (0.19, 0.05, 1.51), M("#b9b5a8"), cam, bevel=0.008)
cyl("lens_barrel", 0.055, 0.06, (0.35, 0.05, 1.42), M(DARK), cam, rot=(0, math.pi / 2, 0))
lens = sphere("lens", 0.04, (0.38, 0.05, 1.42), G("#ff2a1a", 4.0), cam, scale=(0.5, 1, 1))
sphere("lens_glint", 0.012, (0.395, 0.03, 1.44), G("#ffe0d8", 3.0), cam)
box("cam_stripe", (0.2, 0.162, 0.02), (0.12, 0.05, 1.38), M(NAVY), cam)
cam_led = sphere("cam_led", 0.012, (0.05, -0.03, 1.47), G("#5aff7a", 3.0), cam)
cam.scale = (1.3, 1.3, 1.3)

# the barrier arm, hinged on the near side, held up
boom = pivot("boom", (0.05, -0.33, 0.86), body)
box("boom_housing", (0.18, 0.08, 0.2), (0.02, -0.31, 0.82), M(NAVY_LO), boom, bevel=0.02)
cyl("boom_hinge", 0.06, 0.07, (0.05, -0.35, 0.86), M(CHROME), boom, rot=(math.pi / 2, 0, 0))
for k in range(8):
    box("boom_bar", (0.14, 0.04, 0.06), (0.15 + 0.14 * k, -0.37, 0.86), M("#c8322a" if k % 2 == 0 else "#f0ebe0"), boom,
        bevel=0.004)
box("boom_tip", (0.04, 0.045, 0.07), (1.24, -0.37, 0.86), M(DARK), boom, bevel=0.01)
UP = -0.5
boom.rotation_euler.y = UP
spark = []
for k in range(4):
    a = k * math.pi / 2 + 0.4
    s = rig.prism("spark", [(0, 0.0), (0.09, 0.015), (0.0, 0.03)], 0.01, (0.0, 0, 0), G("#fff1b0", 3.0), root,
                  rot=(0, -a, 0))
    s.location = (0.95, -0.4, 0.15)
    s.scale = (0, 0, 0)
    spark.append(s)


def idle(i, n):
    # the camera sweeps the room; the beacon pulses
    t = rig.phase(i, n)
    head.rotation_euler.z = 0.4 * math.sin(t)
    cam.rotation_euler.y = 0.05 + 0.04 * math.sin(2 * t)
    beacon.scale = (1, 1, 1.15) if i % 2 == 0 else (0.75, 0.75, 0.9)
    boom.rotation_euler.y = UP + 0.03 * math.sin(t)
    cam_led.scale = (1, 1, 1) if i % 3 else (0.2, 0.2, 0.2)
    if i == 4:
        lens.scale = (0.5, 1, 0.15)


def attack(i, n):
    # the barrier comes down, hard
    t = i / (n - 1)
    boom.rotation_euler.y = L(t, [(0, UP), (0.3, UP - 0.75), (0.6, 0.38), (0.8, 0.3), (1, 0.1)])
    head.rotation_euler.z = L(t, [(0, 0), (0.3, -0.2), (1, 0)])
    cam.rotation_euler.y = L(t, [(0, 0.05), (0.6, 0.35), (1, 0.15)])
    body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.03), (0.6, 0.04), (1, 0)])
    lens.scale = (0.6, 1.4, 1.4)
    if i == 3:
        for k, s in enumerate(spark):
            s.scale = (1, 1, 1)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    body.rotation_euler.y = -0.05 * k
    head.rotation_euler.z = 0.6 * k
    cam.rotation_euler.y = -0.35 * k
    cam.rotation_euler.x = 0.3 * k
    boom.rotation_euler.y = UP - 0.25 * k
    lens.scale = (0.5, 1, 1 - 0.7 * k)
    reader_led.scale = (1.5, 1.5, 1.5)


def ko(i, n):
    head.rotation_euler.y = 0.9
    head.rotation_euler.z = 0.3
    cam.rotation_euler.y = 0.4
    boom.rotation_euler.y = 0.62
    lens.scale = (0, 0, 0)
    cam_led.scale = (0, 0, 0)
    beacon.scale = (0, 0, 0)
    beacon_off.scale = (1, 1, 1.15)
    body.rotation_euler.x = 0.03


rig.render_character("security_kiosk", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt), ("ko", 1, ko)],
                     fps=12)
