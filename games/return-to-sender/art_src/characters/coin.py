"""Coin: the wishing fountain's maintenance bot, counting every coin anyone
ever threw. A squat verdigris-copper diver with a brass porthole face and two
warm round eyes, a coin slot on its crown, a little fountain jet bubbling from
its head, a tally counter on its belly, green rubber waders, a skimmer net full
of coins, and one coin always being flipped."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=139)
COPPER, COPPER_LO, BRASS, BRASS_LO = "#5f9e8a", "#4b8070", "#c9a24f", "#9c7a34"
DARK, BOOT, GOLD, WATER = "#1f2524", "#3d5a3a", "#e8c25a", "#8fd0e0"
L = rig.keys
root = pivot("root", (0, 0, 0))

# waders
legs = {}
for side, y in (("n", -0.12), ("f", 0.12)):
    hip = pivot(f"hip_{side}", (0, y, 0.34), root)
    tube(f"leg_{side}", (0, y, 0.34), (0.0, y, 0.12), 0.07, M(BOOT), hip)
    torus(f"wader_top_{side}", 0.07, 0.015, (0, y, 0.3), M("#2e472c"), hip)
    sphere(f"boot_{side}", 0.08, (0.04, y, 0.06), M(BOOT), hip, scale=(1.45, 0.95, 0.75))
    box(f"sole_{side}", (0.22, 0.13, 0.025), (0.04, y, 0.013), M("#202a1f"), hip, bevel=0.008)
    legs[side] = hip

body = pivot("body", (0, 0, 0.34), root)
belly = sphere("belly", 0.3, (0, 0, 0.55), M(COPPER), body, scale=(1.0, 1.0, 0.85))
torus("belt", 0.285, 0.03, (0, 0, 0.42), M(BRASS), body)
torus("collar", 0.22, 0.04, (0, 0, 0.75), M(BRASS), body)
# tally counter on the belly
box("counter", (0.04, 0.2, 0.09), (0.2, -0.17, 0.55), M(DARK), body, bevel=0.012, rot=(0, 0, -0.7))
for k in range(4):
    box("digit", (0.006, 0.03, 0.05), (0.218 + 0.02 * k, -0.2 + 0.023 * k, 0.55), M("#f0ead6"), body,
        rot=(0, 0, -0.7))
rig.bars("tally", (0.05, -0.295, 0.47), 4, 0.05, M(BRASS_LO), body, w=0.01)
for k in range(5):
    a = math.radians(-120 + 30 * k)
    sphere("rivet", 0.014, (0.29 * math.cos(a) * 0.99, 0.29 * math.sin(a), 0.6), M(BRASS), body)
# verdigris streaks
for x, y, z in [(0.1, -0.26, 0.64), (-0.12, -0.25, 0.6), (0.2, -0.18, 0.5)]:
    sphere("patina", 0.04, (x, y, z), M("#7fc0a8"), body, scale=(0.6, 0.4, 1.4))

# head: a diving-helmet dome with a brass porthole face
head = pivot("head", (0, 0, 0.78), body)
helmet = sphere("helmet", 0.24, (0.0, 0, 0.94), M(COPPER), head, scale=(1.0, 1.0, 0.95))
for y in (-0.21, 0.21):
    cyl("side_port", 0.06, 0.04, (0.0, y, 0.94), M(BRASS), head, rot=(math.pi / 2, 0, 0))
    cyl("side_glass", 0.045, 0.045, (0.0, y, 0.94), M("#2e4a48"), head, rot=(math.pi / 2, 0, 0))
FACE = math.radians(-30)
fx, fy = 0.2 * math.cos(FACE), 0.2 * math.sin(FACE)
face_rot = (0, math.pi / 2, FACE)
torus("porthole", 0.135, 0.028, (fx, fy, 0.93), M(BRASS), head, rot=face_rot)
cyl("glass", 0.125, 0.03, (fx - 0.005 * math.cos(FACE), fy, 0.93), M("#24403f"), head, rot=face_rot)
for k in range(6):
    a = k * math.pi / 3
    sphere("port_bolt", 0.014, (fx + 0.012 * math.cos(FACE) - 0.135 * math.sin(a) * math.sin(FACE),
                                fy + 0.012 * math.sin(FACE) + 0.135 * math.sin(a) * math.cos(FACE),
                                0.93 + 0.135 * math.cos(a)), M(BRASS_LO), head)
eyes = []
for d in (-0.05, 0.05):
    ex = fx + 0.02 * math.cos(FACE) - d * math.sin(FACE)
    ey = fy + 0.02 * math.sin(FACE) + d * math.cos(FACE)
    eyes.append(sphere("eye", 0.032, (ex, ey, 0.945), G("#ffd76a", 3.2), head, scale=(0.6, 1, 1.15)))
sphere("glint", 0.014, (fx + 0.03 * math.cos(FACE) + 0.07 * math.sin(FACE), fy - 0.07 * math.cos(FACE) + 0.0, 0.99),
       G("#f4fff8", 3.0), head)
# crown: coin slot and a bubbling fountain jet
box("slot_plate", (0.14, 0.08, 0.02), (-0.03, 0, 1.165), M(BRASS), head, bevel=0.006)
box("slot", (0.1, 0.02, 0.024), (-0.03, 0, 1.168), M(DARK), head)
tube("spout", (0.06, 0.05, 1.12), (0.09, 0.06, 1.2), 0.02, M(BRASS), head)
jet = pivot("jet", (0.09, 0.06, 1.2), head)
for k in range(4):
    sphere("jet_drop", 0.025 - 0.003 * k, (0.09 + 0.02 * k, 0.06, 1.24 + 0.05 * k - 0.012 * k * k), M(WATER), jet)

# arms: far holds the skimmer net, near flips a coin
arms = {}
for side, y in (("n", -0.3), ("f", 0.3)):
    sh = pivot(f"arm_{side}", (0.02, y, 0.62), body)
    sphere(f"shoulder_{side}", 0.055, (0.02, y, 0.62), M(BRASS), sh)
    hand = (0.2, y * 1.1, 0.48) if side == "f" else (0.22, y * 1.05, 0.55)
    tube(f"arm_tube_{side}", (0.02, y, 0.62), hand, 0.035, M(COPPER_LO), sh)
    for k in range(3):
        f = (k + 1) / 4
        torus(f"arm_ring_{side}", 0.037, 0.008, tuple(a + (b - a) * f for a, b in zip((0.02, y, 0.62), hand)),
              M(BRASS_LO), sh, rot=(0, 1.0, 0))
    sphere(f"mitt_{side}", 0.05, hand, M(BOOT), sh)
    arms[side] = (sh, hand)
net = pivot("net", arms["f"][1], arms["f"][0])
tube("net_pole", (0.05, 0.33, 0.2), (0.55, 0.33, 1.05), 0.014, M("#c9c2b0"), net)
torus("net_hoop", 0.12, 0.012, (0.6, 0.33, 1.15), M("#c9c2b0"), net, rot=(0, 0.6, 0))
sphere("net_bag", 0.11, (0.6, 0.33, 1.08), M("#7a8f88", shadow=0.7), net, scale=(1, 1, 0.8))
for k in range(4):
    cyl("net_coin", 0.03, 0.008, (0.56 + 0.03 * k, 0.3 + 0.02 * (k % 2), 1.13 + 0.01 * (k % 3)), M(GOLD), net,
        rot=(0.5 * k, 0.3, 0))
flip = pivot("flip", (0.52, -0.3, 0.6), root)
coin = cyl("coin", 0.06, 0.012, (0.52, -0.3, 0.6), M(GOLD), flip, rot=(math.pi / 2, 0, 0))
torus("coin_rim", 0.06, 0.007, (0.52, -0.3, 0.6), M("#c99a2a"), coin, rot=(math.pi / 2, 0, 0))
rig.star("coin_star", (0.52, -0.308, 0.6), 0.03, M("#c99a2a"), coin)
# a little heap of counted coins at its feet
for k in range(5):
    cyl("heap_coin", 0.035, 0.012, (0.32 + 0.025 * (k % 2), 0.12 - 0.02 * k, 0.006 + 0.012 * k), M(GOLD), root)


def coin_flip(i, n):
    u = (i % n) / n
    flip.location.z += 0.3 * math.sin(math.pi * u)
    coin.rotation_euler.z = math.pi * u * 1.6         # tumbling, so it catches the light edge-on and face-on
    arms["n"][0].rotation_euler.y = -0.25 * max(0.0, math.cos(math.pi * u * 2))


def idle(i, n):
    t = rig.phase(i, n)
    coin_flip(i, n)
    body.location.z += 0.012 * math.sin(2 * t)
    head.rotation_euler.y = -0.05 * math.sin(t)
    head.rotation_euler.z = [0, 0.06, 0.12, 0.12, 0.06, 0][i]       # eyes follow the coin
    jet.scale = (1, 1, 0.8 + 0.25 * math.sin(2 * t))
    net.rotation_euler.y = 0.03 * math.sin(t)
    if i == 4:
        for e in eyes:
            e.scale = (0.6, 1, 0.15)


def walk(i, n):
    # a waddle
    t = rig.phase(i, n)
    for side, sgn in (("n", 1), ("f", -1)):
        legs[side].rotation_euler.y = 0.35 * sgn * math.sin(t)
    body.rotation_euler.x = 0.07 * math.sin(t)
    body.location.z += 0.02 * abs(math.sin(t))
    root.location.z += 0.0
    head.rotation_euler.x = -0.04 * math.sin(t)
    net.rotation_euler.y = -0.1 + 0.05 * math.sin(t)
    flip.location.z += 0.0
    flip.scale = (0, 0, 0)
    jet.scale = (1, 1, 0.9 + 0.2 * math.sin(2 * t))


def talk(i, n):
    t = rig.phase(i, n)
    body.location.z += 0.02 * abs(math.sin(2 * t))
    head.rotation_euler.y = -0.08 * math.sin(2 * t)
    net.rotation_euler.y = -0.25 + 0.1 * math.sin(2 * t)
    for e in eyes:
        e.scale = (0.6, 1, 1.15 if i % 2 else 0.95)
    flip.location.z += 0.1 if i % 2 else 0.0
    jet.scale = (1, 1, 1.15 if i % 2 else 0.8)


rig.render_character("coin", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=10,
                     portrait=rig.above(0.72, exclude=("net", "flip", "coin", "arm", "mitt", "shoulder")),
                     portrait_yaw=40)
