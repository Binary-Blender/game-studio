"""Mop: an old janitor bot who keeps mopping the flood. A stooped grey-blue
body rising out of a faded yellow mop bucket on castors (wringer and all), a
flat cap, one big tired lamp eye under a heavy lid, a moustache of mop strings,
a ring of keys at its hip, and its mop, always moving."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=137)
YEL, YEL_LO, BLUE, BLUE_LO, BLUE_HI = "#d4ac3a", "#b08c2a", "#5d7487", "#4a5e70", "#7189a0"
CHROME, DARK, STRING, WOOD, CAP = "#b9c0c3", "#202326", "#e4dcc4", "#9a6a3c", "#4a4a44"
L = rig.keys
root = pivot("root", (0, 0, 0))

# --- the bucket base ---
base = pivot("base", (0, 0, 0), root)
wheels = []
for x, y in ((0.2, -0.2), (0.2, 0.2), (-0.22, -0.2), (-0.22, 0.2)):
    w = pivot("castor", (x, y, 0.05), base)
    sphere("castor", 0.05, (x, y, 0.05), M("#3a3d40"), w)
    box("castor_fork", (0.04, 0.05, 0.05), (x, y, 0.1), M(CHROME), w)
    wheels.append(w)
bucket = box("bucket", (0.56, 0.48, 0.38), (0, 0, 0.31), M(YEL), base, bevel=0.06)
box("bucket_rim", (0.58, 0.5, 0.04), (0, 0, 0.5), M(YEL_LO), base, bevel=0.015)
box("bucket_foot", (0.58, 0.5, 0.05), (0, 0, 0.13), M(YEL_LO), base, bevel=0.015)
box("water", (0.46, 0.38, 0.01), (0.04, 0, 0.47), M("#4d5a4a"), base)
rig.drop("bucket_drop", (0.02, -0.243, 0.32), 0.12, M("#eadfb8"), base)
rig.weather(bucket, base, faces=("-Y", "+X"), rust=2, scuffs=3, base="#e0bf5a", scale=0.8)
rig.streaks(bucket, base, "-Y", n=2, color="#8a6a2a", length=0.18)
# the wringer press at the front
box("wringer", (0.18, 0.34, 0.14), (0.2, 0, 0.58), M("#7a7f84"), base, bevel=0.02)
for k in range(4):
    box("wringer_slot", (0.012, 0.28, 0.08), (0.12 + 0.05 * k, 0, 0.6), M("#4a4e52"), base)
wring = pivot("wring", (0.12, 0, 0.64), base)
tube("wring_lever", (0.12, 0.16, 0.64), (-0.05, 0.2, 0.9), 0.016, M(CHROME), wring)
sphere("wring_knob", 0.03, (-0.05, 0.2, 0.9), M("#b8322a"), wring)

# --- the body, stooped, rising from the back of the bucket ---
body = pivot("body", (-0.12, 0, 0.55), root)
tube("spine", (-0.12, 0, 0.5), (-0.1, 0, 0.78), 0.05, M(CHROME), body)
torus("spine_ring", 0.055, 0.012, (-0.11, 0, 0.66), M(DARK), body)
torso = box("torso", (0.34, 0.38, 0.46), (-0.06, 0, 1.0), M(BLUE), body, bevel=0.06, rot=(0, 0.18, 0))
box("bib", (0.02, 0.22, 0.2), (0.11, 0, 1.06), M(BLUE_HI), body, bevel=0.01, rot=(0, 0.18, 0))
box("pocket", (0.08, 0.005, 0.07), (-0.0, -0.192, 0.94), M(BLUE_LO), body)
tube("pen", (0.0, -0.198, 0.95), (0.005, -0.198, 1.02), 0.008, M("#b8322a"), body)
for y in (-0.12, 0.12):
    box("strap", (0.05, 0.04, 0.3), (0.04, y, 1.12), M(BLUE_LO), body, rot=(0, 0.18, 0))
    sphere("strap_button", 0.016, (0.12, y, 1.02), M(CHROME), body)
rig.weather(torso, body, faces=("-Y",), rust=1, scuffs=3, base=BLUE_HI, scale=0.7)
box("patch", (0.1, 0.005, 0.08), (-0.15, -0.192, 1.1), M("#8a7a5a"), body)
for dx in (-0.03, 0.0, 0.03):
    box("patch_stitch", (0.012, 0.007, 0.004), (-0.15 + dx, -0.195, 1.14), M(DARK), body)
# key ring at the hip
keys = pivot("keys", (-0.08, -0.2, 0.84), body)
torus("key_ring", 0.035, 0.006, (-0.08, -0.205, 0.81), M(CHROME), keys, rot=(math.pi / 2, 0, 0))
for k, a in enumerate((-0.5, 0.0, 0.5)):
    box("key", (0.014, 0.004, 0.07), (-0.08 + 0.03 * math.sin(a), -0.21, 0.76), M(["#c9a24f", CHROME, "#c9a24f"][k]),
        keys, rot=(0, a, 0))

# --- head: flat cap, one tired lamp eye, a mop-string moustache ---
tube("neck", (0.02, 0, 1.2), (0.08, 0, 1.3), 0.035, M(CHROME), body)
head = pivot("head", (0.08, 0, 1.3), body)
skull = box("skull", (0.28, 0.3, 0.22), (0.1, 0, 1.4), M(BLUE_HI), head, bevel=0.08)
cyl("eye_bezel", 0.085, 0.05, (0.24, 0, 1.41), M(CHROME), head, rot=(0, math.pi / 2, 0))
cyl("eye_back", 0.07, 0.052, (0.245, 0, 1.41), M(DARK), head, rot=(0, math.pi / 2, 0))
eye = sphere("eye", 0.055, (0.255, 0, 1.41), G("#ffd27a", 2.6), head, scale=(0.45, 1, 1))
lid = pivot("lid", (0.26, 0, 1.49), head)
sphere("lid", 0.075, (0.255, 0, 1.43), M(BLUE_LO), lid, scale=(0.55, 1.12, 0.62))
sphere("eye_glint", 0.012, (0.282, -0.03, 1.4), G("#fff4cf", 3), head)
# moustache: a fringe of mop strings
stache = pivot("stache", (0.26, 0, 1.32), head)
for k in range(9):
    yy = -0.11 + 0.0275 * k
    spread = (k - 4) * 0.03
    tube("stache_string", (0.26, yy, 1.335), (0.29, yy * 1.25, 1.25 - abs(spread) * 0.6), 0.011, M(STRING), stache)
box("stache_band", (0.04, 0.24, 0.03), (0.255, 0, 1.335), M("#b0a68c"), stache, bevel=0.01)
# flat cap
cap = pivot("cap", (0.08, 0, 1.5), head)
sphere("cap_crown", 0.17, (0.06, 0, 1.53), M(CAP), cap, scale=(1.08, 1.0, 0.42))
rig.prism("cap_peak", [(0.12, 1.53), (0.32, 1.5), (0.33, 1.515), (0.12, 1.56)], 0.26, (0, 0, 0), M("#3a3a35"), cap)
sphere("cap_button", 0.02, (0.06, 0, 1.6), M("#3a3a35"), cap)
for y in (-0.16, 0.16):
    cyl("ear", 0.03, 0.02, (0.04, y, 1.38), M(DARK), head, rot=(math.pi / 2, 0, 0))
head.rotation_euler.z = -0.5                    # turned to see who's talking

# --- arms and the mop ---
arms = {}
for side, y in (("n", -0.23), ("f", 0.23)):
    sh = pivot(f"arm_{side}", (0.0, y, 1.14), body)
    sphere(f"shoulder_{side}", 0.05, (0.0, y, 1.14), M(BLUE_LO), sh)
    elbow = (0.12, y * 1.05, 0.95) if side == "n" else (0.16, y * 1.05, 1.02)
    tube(f"upper_{side}", (0.0, y, 1.14), elbow, 0.03, M(CHROME), sh)
    fore = pivot(f"fore_{side}", elbow, sh)
    sphere(f"elbow_{side}", 0.035, elbow, M(DARK), fore)
    hand = (0.3, y * 0.4, 0.88) if side == "n" else (0.36, y * 0.4, 1.06)
    tube(f"forearm_{side}", elbow, hand, 0.028, M(CHROME), fore)
    sphere(f"hand_{side}", 0.04, hand, M("#8a9096"), fore)
    arms[side] = (sh, fore)
mop = pivot("mop", (0.34, -0.03, 0.97), root)
tube("mop_handle", (0.2, -0.05, 1.3), (0.62, -0.02, 0.1), 0.02, M(WOOD), mop)
box("mop_collar", (0.06, 0.05, 0.06), (0.62, -0.02, 0.11), M(CHROME), mop, bevel=0.01)
for k in range(11):
    a = (k - 5) * 0.14
    tube("mop_string", (0.62, -0.02 + 0.012 * (k - 5), 0.1), (0.62 + 0.2 * math.sin(a) + 0.06,
                                                              -0.02 + 0.03 * (k - 5), 0.015), 0.016,
         M(STRING if k % 3 else "#c9c0a4"), mop)
puddle = pivot("puddle", (0.75, 0, 0.003), root)
sphere("puddle", 0.24, (0.76, -0.02, 0.0), M("#8fb3bc", shadow=0.85), puddle, scale=(1.0, 0.7, 0.03))


def idle(i, n):
    # mopping, slow and steady; a long tired blink on frame 4
    t = rig.phase(i, n)
    mop.location.x += 0.07 * math.sin(t)
    mop.rotation_euler.y = 0.06 * math.sin(t)
    arms["n"][0].rotation_euler.y = -0.12 * math.sin(t)
    arms["f"][0].rotation_euler.y = -0.1 * math.sin(t)
    body.rotation_euler.y = 0.03 * math.sin(t)
    head.rotation_euler.y = 0.04 * math.sin(t + 1)
    stache.rotation_euler.y = 0.05 * math.sin(2 * t)
    keys.rotation_euler.y = 0.2 * math.sin(t + 0.5)
    lid.rotation_euler.y = 0.0
    if i == 4:
        lid.location.z -= 0.05
        eye.scale = (0.45, 1, 0.2)


def walk(i, n):
    t = rig.phase(i, n)
    for w in wheels:
        w.rotation_euler.y = 2 * math.pi * i / n
    root.location.z += 0.008 * abs(math.sin(2 * t))
    body.rotation_euler.y = 0.06
    mop.location.x += 0.04 * math.sin(t)
    mop.rotation_euler.y = -0.08
    keys.rotation_euler.y = 0.35 * math.sin(2 * t)
    stache.rotation_euler.y = 0.05 * math.sin(2 * t)
    wring.rotation_euler.y = 0.05 * math.sin(2 * t)


def talk(i, n):
    # leans on the mop, looks up, moustache wagging
    t = rig.phase(i, n)
    head.rotation_euler.y = -0.12
    head.rotation_euler.z = -0.62
    body.rotation_euler.y = -0.02
    stache.rotation_euler.y = 0.0
    stache.location.z += 0.012 if i % 2 == 0 else -0.004
    stache.scale = (1, 1, 1.12 if i % 2 == 0 else 0.92)
    lid.location.z += 0.015
    keys.rotation_euler.y = 0.2 * math.sin(t)


rig.render_character("mop", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=10,
                     portrait=rig.above(1.18, exclude=("mop", "fore", "forearm", "hand", "upper")),
                     portrait_yaw=40)
