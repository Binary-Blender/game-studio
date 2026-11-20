"""Stamp, Courier Unit 7: a unicycle postal robot with a mail-slot chest, an
amber eye in a visor, a mailbox-flag antenna, a rubber stamp in hand and the
string-tied parcel in its rear rack."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, attach, box, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=7)
BLUE, BLUE_HI, BLUE_LO = "#3f74a0", "#5a93b8", "#33618a"
CHROME, BRASS, DARK, CREAM = "#b9c0c3", "#c9a24f", "#141617", "#ece2cb"

root = pivot("root", (0, 0, 0))

# --- the wheel (rolls with the walk) ---
wheel = pivot("wheel", (0, 0, 0.22), root)
torus("tire", 0.17, 0.055, (0, 0, 0.22), M("#232322"), wheel, rot=(math.pi / 2, 0, 0))
for k in range(16):
    a = 2 * math.pi * k / 16
    box("tread", (0.04, 0.115, 0.012), (math.cos(a) * 0.218, 0, 0.22 + math.sin(a) * 0.218), M("#2f2e2c"), wheel,
        rot=(0, math.pi / 2 - a, 0))
for a in (0, math.pi / 2):
    box("spoke", (0.27, 0.03, 0.022), (0, 0, 0.22), M(CHROME), wheel, rot=(0, a, 0))
cyl("hub", 0.07, 0.13, (0, 0, 0.22), M(CHROME), wheel, rot=(math.pi / 2, 0, 0))
cyl("hubcap", 0.035, 0.14, (0, 0, 0.22), M(BRASS), wheel, rot=(math.pi / 2, 0, 0))

# --- body (leans about the axle) ---
body = pivot("body", (0, 0, 0.22), root)
for y in (-0.085, 0.085):
    tube("fork", (0, y, 0.22), (0, y, 0.55), 0.02, M(CHROME), body)
box("fork_bridge", (0.1, 0.22, 0.05), (0, 0, 0.53), M(CHROME), body, bevel=0.015)

torso = box("torso", (0.52, 0.44, 0.6), (0, 0, 0.86), M(BLUE), body, bevel=0.08)
box("skirt", (0.5, 0.42, 0.07), (0, 0, 0.56), M(CHROME), body, bevel=0.025)
box("stripe", (0.535, 0.455, 0.07), (0, 0, 0.68), M("#d9b44a"), body, bevel=0.02)
panel = box("panel", (0.3, 0.01, 0.26), (-0.07, -0.223, 0.93), M("#4a83ae"), body, bevel=0.004)
rig.envelope("envelope", (-0.07, -0.232, 0.96), 0.17, M(CREAM), M("#2c5878"), body)
rig.bars("seven", (-0.07, -0.232, 0.845), 7, 0.035, M("#1d2c38"), body, w=0.007)   # seven tally marks: Depot 7
# the mail slot, brass-framed, on the chest
box("slot_frame", (0.016, 0.33, 0.085), (0.262, 0, 0.98), M(BRASS), body, bevel=0.006)
box("slot", (0.02, 0.28, 0.04), (0.266, 0, 0.98), M(DARK), body)
cyl("badge", 0.045, 0.012, (0.262, 0, 0.82), M(BRASS), body, rot=(0, math.pi / 2, 0))
sphere("badge_gem", 0.018, (0.27, 0, 0.82), M("#b8432f"), body)
rig.rivets(torso, body, "-Y", nu=4, nv=2, r=0.011)
rig.rivets(torso, body, "+X", nu=3, nv=2, r=0.011)
rig.weather(torso, body, base="#5b8fb8", rust=3, scuffs=3, inset=0.12)
rig.streaks(torso, body, "-Y", n=2, length=0.18)
for y in (-0.245, 0.245):
    sphere("shoulder", 0.075, (0.0, y, 1.06), M(CHROME), body)

# --- rear rack with the parcel ---
box("rack", (0.22, 0.4, 0.025), (-0.34, 0, 0.64), M(CHROME), body, bevel=0.008)
for y in (-0.18, 0.18):
    tube("rack_strut", (-0.24, y, 0.64), (-0.44, y, 0.64), 0.012, M(CHROME), body)
    tube("rack_post", (-0.44, y, 0.64), (-0.44, y, 0.8), 0.012, M(CHROME), body)
parcel = box("parcel", (0.3, 0.32, 0.24), (-0.4, 0, 0.775), M("#b78f58"), body, bevel=0.012)
box("twine_v", (0.02, 0.33, 0.25), (-0.4, 0, 0.775), M("#6b4a2a"), body)
box("twine_h", (0.31, 0.33, 0.02), (-0.4, 0, 0.79), M("#6b4a2a"), body)
box("stamp_label", (0.05, 0.004, 0.04), (-0.48, -0.163, 0.84), M("#b8432f"), body)
box("address", (0.08, 0.004, 0.05), (-0.34, -0.163, 0.72), M(CREAM), body)
box("address_line", (0.06, 0.005, 0.006), (-0.34, -0.165, 0.73), M("#555555"), body)
box("address_line2", (0.045, 0.005, 0.006), (-0.345, -0.165, 0.715), M("#555555"), body)

# --- head ---
cyl("neck", 0.08, 0.1, (0, 0, 1.18), M(CHROME), body)
head = pivot("head", (0, 0, 1.18), body)
shell = box("head_shell", (0.42, 0.38, 0.3), (0, 0, 1.36), M(BLUE_HI), head, bevel=0.12)
box("head_band", (0.425, 0.385, 0.03), (0, 0, 1.25), M(BLUE_LO), head, bevel=0.01)
box("visor", (0.06, 0.31, 0.17), (0.2, 0, 1.36), M("#121719"), head, bevel=0.045)
torus("eye_ring", 0.062, 0.012, (0.233, 0, 1.36), M(CHROME), head, rot=(0, math.pi / 2, 0))
eye = sphere("eye", 0.05, (0.23, 0, 1.36), G("#ffb347", 3.0), head)
sphere("eye_glint", 0.015, (0.272, -0.022, 1.375), G("#fff4cf", 3.0), head)
for y in (-0.2, 0.2):
    cyl("ear", 0.07, 0.04, (0, y, 1.36), M(CHROME), head, rot=(math.pi / 2, 0, 0))
    cyl("ear_core", 0.03, 0.05, (0, y, 1.36), M(DARK), head, rot=(math.pi / 2, 0, 0))
rig.weather(shell, head, faces=("-Y",), base="#6ba3c6", rust=1, scuffs=2, scale=0.7)
tube("antenna", (-0.12, 0, 1.48), (-0.12, 0, 1.8), 0.012, M(CHROME), head)
sphere("antenna_tip", 0.024, (-0.12, 0, 1.81), M("#b8432f"), head)
flag = pivot("flag", (-0.12, 0, 1.72), head)
box("flag_arm", (0.05, 0.012, 0.012), (-0.095, 0, 1.72), M(CHROME), flag)
box("flag", (0.13, 0.014, 0.075), (-0.01, 0, 1.745), M("#b8432f"), flag, bevel=0.004)

# --- arms ---
def arm(side, holding):
    y = -0.27 if side == "n" else 0.27
    sh = pivot(f"arm_{side}", (0.0, y, 1.04), body)
    tube(f"upper_{side}", (0.0, y, 1.04), (0.02, y, 0.84), 0.042, M(BLUE), sh)
    sphere(f"elbow_{side}", 0.048, (0.02, y, 0.84), M(CHROME), sh)
    fore = pivot(f"fore_{side}", (0.02, y, 0.84), sh)
    tube(f"forearm_{side}", (0.02, y, 0.84), (0.1, y, 0.7), 0.038, M(BLUE), fore)
    sphere(f"hand_{side}", 0.052, (0.11, y, 0.68), M(CHROME), fore)
    if holding:
        # the rubber stamp: wooden knob and handle, red block, black pad
        sphere("stamp_knob", 0.032, (0.11, y - 0.005, 0.78), M("#8a5a34"), fore)
        tube("stamp_handle", (0.11, y - 0.005, 0.76), (0.11, y - 0.005, 0.6), 0.022, M("#8a5a34"), fore)
        box("stamp_block", (0.11, 0.1, 0.045), (0.11, y - 0.005, 0.58), M("#a8322a"), fore, bevel=0.008)
        box("stamp_pad", (0.1, 0.09, 0.015), (0.11, y - 0.005, 0.552), M("#1c1c1c"), fore)
    else:
        box(f"finger_{side}", (0.05, 0.02, 0.035), (0.15, y, 0.66), M(CHROME), fore, bevel=0.006)
    return sh, fore


arm_n, fore_n = arm("n", True)
arm_f, fore_f = arm("f", False)

# --- animation -------------------------------------------------------------------
L = rig.keys


def idle(i, n):
    t = rig.phase(i, n)
    body.rotation_euler.y = 0.035 * math.sin(t)
    wheel.rotation_euler.y = 0.04 * math.sin(t)
    head.rotation_euler.y = -0.03 * math.sin(t + 1)
    flag.rotation_euler.y = 0.12 * math.sin(2 * t)
    arm_n.rotation_euler.y = 0.05 * math.sin(t + 0.5)
    arm_f.rotation_euler.y = -0.05 * math.sin(t + 0.5)
    body.location.z += 0.008 * math.sin(t)
    if i == 4:
        eye.scale = (1, 1, 0.15)


def walk(i, n):
    t = rig.phase(i, n)
    wheel.rotation_euler.y = math.radians(270) * i / n
    body.rotation_euler.y = 0.1 + 0.025 * math.sin(2 * t)
    body.location.z += 0.012 * abs(math.sin(t))
    head.rotation_euler.y = -0.06
    arm_n.rotation_euler.y = 0.35 * math.sin(t)
    arm_f.rotation_euler.y = -0.35 * math.sin(t)
    fore_n.rotation_euler.y = -0.15
    flag.rotation_euler.y = -0.35 + 0.12 * math.sin(2 * t)


def attack(i, n):
    t = i / (n - 1)
    arm_n.rotation_euler.y = L(t, [(0, 0), (0.25, 2.3), (0.5, 2.8), (0.75, -1.0), (1, -0.55)])
    fore_n.rotation_euler.y = L(t, [(0, 0), (0.5, 0.4), (0.75, -0.3), (1, -0.2)])
    body.rotation_euler.y = L(t, [(0, 0), (0.5, -0.14), (0.75, 0.26), (1, 0.1)])
    root.location.x = L(t, [(0, 0), (0.5, -0.04), (0.75, 0.18), (1, 0.08)])
    wheel.rotation_euler.y = root.location.x / 0.22
    flag.rotation_euler.y = L(t, [(0, 0), (0.5, 0.3), (0.75, -0.4), (1, -0.2)])
    arm_f.rotation_euler.y = L(t, [(0, 0), (0.5, -0.4), (0.75, 0.3), (1, 0.1)])


def hurt(i, n):
    k = 1.0 if i == 0 else 0.55
    body.rotation_euler.y = -0.26 * k
    root.location.x = -0.08 * k
    head.rotation_euler.y = -0.15 * k
    eye.scale = (1, 1, 1 - 0.6 * k)
    arm_n.rotation_euler.y = 0.9 * k
    arm_f.rotation_euler.y = 0.7 * k
    flag.rotation_euler.y = 0.5 * k


def skill(i, n):
    # Special Delivery: flag up, hop, arms raised to throw
    t = i / (n - 1)
    root.location.z = L(t, [(0, 0), (0.4, 0.12), (0.7, 0.14), (1, 0)])
    flag.rotation_euler.y = L(t, [(0, 0), (0.4, -1.4), (1, -1.4)])
    arm_n.rotation_euler.y = L(t, [(0, 0), (0.4, 2.6), (0.7, 2.2), (1, -0.4)])
    arm_f.rotation_euler.y = L(t, [(0, 0), (0.4, 2.4), (0.7, 2.0), (1, -0.3)])
    body.rotation_euler.y = L(t, [(0, 0), (0.4, -0.1), (1, 0.15)])


def ko(i, n):
    body.rotation_euler.y = -0.55
    root.location.x = -0.12
    head.rotation_euler.y = 0.35
    eye.scale = (0.3, 0.3, 0.3)
    flag.rotation_euler.y = 1.2
    arm_n.rotation_euler.y = -0.2
    arm_f.rotation_euler.y = -0.2


rig.render_character("stamp", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                ("hurt", 2, hurt), ("skill", 4, skill), ("ko", 1, ko)],
                     fps=12, portrait=rig.above(0.62, exclude=("rack", "parcel", "twine", "stamp_", "address", "forearm", "hand", "finger", "elbow", "upper", "fork")))
