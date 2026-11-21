"""Ad drone: a hovering advertising screen on four ducted rotors. The screen
cycles a starburst and a price-drop arrow in hot pink and yellow, a loudhailer
horn juts forward to blare jingles, a red camera eye watches from the top
edge, and a power cord dangles underneath with its plug swinging."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=113)
DARK, CASE, CASE_HI, CHROME, YEL = "#23262c", "#3c4250", "#566070", "#b9c0c3", "#f2d36b"
L = rig.keys
root = pivot("root", (0, 0, 0))
rig.ground_marker()
core = pivot("core", (0, 0, 1.05), root)

# the screen: faces the viewer (-Y), turned a little toward the way it flies
panel = pivot("panel", (0, 0, 1.05), core)
box("case", (0.86, 0.08, 0.56), (0, 0, 1.05), M(CASE), panel, bevel=0.03)
box("case_back", (0.6, 0.1, 0.36), (0, 0.06, 1.05), M(DARK), panel, bevel=0.03)
box("bezel", (0.8, 0.01, 0.5), (0, -0.041, 1.05), M(DARK), panel)
screen = box("screen", (0.74, 0.012, 0.44), (0, -0.046, 1.05), G("#ff5f8c", 1.3), panel)
# two adverts it flips between: a starburst deal, and a price-drop arrow
ad_a = pivot("ad_a", (0, -0.05, 1.05), panel)
burst = []
for k in range(16):
    a = math.pi / 2 + k * math.pi / 8
    rr = 0.16 if k % 2 == 0 else 0.11
    burst.append((math.cos(a) * rr, math.sin(a) * rr))
rig.flat("ad_burst", burst, (0.0, -0.054, 1.07), M(YEL), ad_a)
rig.star("ad_star", (0.0, -0.058, 1.07), 0.065, M("#ff5f8c"), ad_a)
for k, w in enumerate((0.5, 0.36)):
    box("ad_bar", (w, 0.004, 0.03), (0, -0.054, 0.9 - 0.045 * k), M("#fff4e0"), ad_a)
ad_b = pivot("ad_b", (0, -0.05, 1.05), panel)
rig.flat("ad_arrow", [(-0.05, 0.14), (0.05, 0.14), (0.05, 0.0), (0.12, 0.0), (0.0, -0.13), (-0.12, 0.0), (-0.05, 0.0)],
         (0.0, -0.054, 1.08), M("#fff4e0"), ad_b)
for dx in (-0.25, 0.25):
    rig.star("ad_spark", (dx, -0.054, 1.15), 0.045, M(YEL), ad_b)
box("ad_b_bar", (0.42, 0.004, 0.03), (0, -0.054, 0.88), M(YEL), ad_b)
ad_b.scale = (0, 0, 0)
for k in range(5):
    box("scanline", (0.73, 0.004, 0.005), (0, -0.0525, 0.88 + k * 0.085), M("#ff8aaa"), panel)
glitch = box("glitch", (0.74, 0.006, 0.07), (0, -0.056, 1.12), M("#e9f6ff"), panel)
glitch.scale = (0, 0, 0)
crack = rig.flat("crack", [(-0.3, 0.12), (-0.08, 0.0), (0.0, 0.16), (0.1, -0.04), (0.32, 0.06), (0.1, -0.12), (0.0, 0.03),
                           (-0.1, -0.1)], (0.0, -0.062, 1.05), M("#8a8f96"), panel)
crack.scale = (0, 0, 0)
dead = box("dead", (0.74, 0.006, 0.44), (0, -0.052, 1.05), M("#1b1d22"), panel)
dead.scale = (0, 0, 0)

# camera eye on the top edge
eye_mount = pivot("eye_mount", (0.18, 0, 1.33), panel)
box("eye_mount", (0.12, 0.1, 0.05), (0.18, 0, 1.345), M(CASE_HI), eye_mount, bevel=0.015)
sphere("eye_dome", 0.06, (0.2, 0, 1.38), M(DARK), eye_mount)
eye = sphere("eye", 0.03, (0.25, -0.025, 1.385), G("#ff2a1a", 4.5), eye_mount)

# loudhailer horn on the leading edge
horn = pivot("horn", (0.43, 0, 1.0), panel)
box("horn_mount", (0.06, 0.1, 0.12), (0.45, 0, 1.0), M(CASE_HI), horn, bevel=0.015)
cone("horn", 0.035, 0.13, 0.24, (0.6, 0, 1.0), M("#e8e0c8"), horn, rot=(0, math.pi / 2, 0))
cone("horn_in", 0.03, 0.11, 0.02, (0.715, 0, 1.0), M(DARK), horn, rot=(0, math.pi / 2, 0))
rings = []
for k in range(3):
    r = torus("blare", 0.14 + 0.07 * k, 0.012, (0.82 + 0.12 * k, 0, 1.0), M("#fff4e0"), horn, rot=(0, math.pi / 2, 0))
    r.scale = (0, 0, 0)
    rings.append(r)

# four ducted rotors on arms
rotors = []
for x, y in ((-0.33, -0.12), (0.33, -0.12), (-0.33, 0.14), (0.33, 0.14)):
    arm_end = (x * 1.3, y * 1.6, 1.36)
    tube("rotor_arm", (x * 0.8, y * 0.3, 1.3), arm_end, 0.018, M(CASE_HI), panel)
    torus("duct", 0.12, 0.022, arm_end, M(CASE), panel)
    cyl("hubr", 0.025, 0.04, arm_end, M(DARK), panel)
    rp = pivot("rotor", arm_end, panel)
    for a in (0, math.pi / 2):
        box("blade", (0.22, 0.03, 0.006), arm_end, M("#8a9096"), rp, rot=(0, 0, a))
    cyl("blur", 0.11, 0.004, (arm_end[0], arm_end[1], arm_end[2] + 0.005), M("#c7ccd1", shadow=0.9), rp)
    rotors.append(rp)

# a dangling power cord with a plug
cord = pivot("cord", (-0.15, 0.0, 0.78), panel)
pts = [(-0.15, 0.0, 0.78), (-0.17, 0.0, 0.66), (-0.13, 0.0, 0.55), (-0.18, 0.0, 0.45)]
for a, b in zip(pts, pts[1:]):
    tube("cord", a, b, 0.012, M(DARK), cord)
box("plug", (0.05, 0.04, 0.07), (-0.18, 0.0, 0.41), M("#e8e0c8"), cord, bevel=0.01)
for dx in (-0.012, 0.012):
    box("prong", (0.008, 0.008, 0.035), (-0.18 + dx, 0.0, 0.36), M(CHROME), cord)

panel.rotation_euler.z = math.radians(20)


def spin(i):
    for k, rp in enumerate(rotors):
        rp.rotation_euler.z = (i * 0.7 + k) % math.pi


def show(b):
    ad_a.scale = (0, 0, 0) if b else (1, 1, 1)
    ad_b.scale = (1, 1, 1) if b else (0, 0, 0)


def idle(i, n):
    t = rig.phase(i, n)
    spin(i)
    core.location.z += 0.05 * math.sin(t)
    core.rotation_euler.x = 0.03 * math.sin(t)
    cord.rotation_euler.x = 0.15 * math.sin(t + 1)
    show(i >= 3)
    if i == 4:
        eye.scale = (1, 1, 0.15)


def walk(i, n):
    t = rig.phase(i, n)
    spin(i)
    core.rotation_euler.y = 0.15
    core.location.z += 0.04 * math.sin(2 * t)
    cord.rotation_euler.y = -0.35 + 0.1 * math.sin(t)
    show(i >= 4)


def attack(i, n):
    # a deafening jingle: it surges forward, the screen flares white, sound rings blast from the horn
    t = i / (n - 1)
    spin(i)
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.3), (1, 0.1)])
    core.rotation_euler.y = L(t, [(0, 0), (0.3, -0.15), (0.6, 0.12), (1, 0.04)])
    horn.rotation_euler.y = L(t, [(0, 0), (0.3, -0.15), (0.6, 0.05), (1, 0)])
    cord.rotation_euler.y = L(t, [(0, 0), (0.6, -0.5), (1, -0.2)])
    if i in (2, 3):
        screen.scale = (1, 1, 1)
        show(True)
        for k, r in enumerate(rings):
            if k <= i - 1:
                r.scale = (1, 1, 1)
    if i == 3:
        rings[2].scale = (1, 1, 1)
    eye.scale = (1.4, 1.4, 1.4)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    spin(i)
    root.location.x = -0.12 * k
    core.rotation_euler.y = -0.25 * k
    core.rotation_euler.x = 0.15 * k
    glitch.scale = (1, 1, 1) if i == 0 else (1, 1, 0.5)
    glitch.location.z -= 0.18 * i
    cord.rotation_euler.y = 0.4 * k
    eye.scale = (1, 1, 1 - 0.7 * k)


def ko(i, n):
    # down on the floor, propped on one corner, screen dead and cracked
    core.location.z -= 0.72
    core.rotation_euler.y = 0.35
    core.rotation_euler.x = -0.25
    dead.scale = (1, 1, 1)
    ad_a.scale = (0, 0, 0)
    crack.scale = (1, 1, 1)
    eye.scale = (0.1, 0.1, 0.1)
    cord.rotation_euler.x = 1.2
    for k, rp in enumerate(rotors):
        rp.rotation_euler.z = 0.3 * k


rig.render_character("ad_drone", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                   ("hurt", 2, hurt), ("ko", 1, ko)], fps=12)
