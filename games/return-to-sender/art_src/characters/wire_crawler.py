"""Wire crawler: a long, low, segmented crawler that lays barbed wire. Three dun
armour segments on many short legs, a big wire spool on its back paying out a
coil of barbed wire behind it, a wedge head with a pair of shear jaws and two red
eyes, and a stinger-like wire guide at the tail."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=408)
DUN, DUN_HI, DUN_LO, IRON = "#7d6a4c", "#927d5a", "#5e4f38", "#2e2c28"
WIRE, BARB, RUST, STEEL, EYE = "#9a9a90", "#c9c6b8", "#8a4a2b", "#8d8f84", "#ff3b24"
L = rig.keys

root = pivot("root", (0, 0, 0))
body = pivot("body", (0, 0, 0.3), root)

# --- three armour segments, front to back ---
segs = []
legs = []
for k, (x, r) in enumerate([(0.3, 0.2), (-0.08, 0.22), (-0.46, 0.19)]):
    sg = pivot(f"seg{k}", (x, 0, 0.32), body)
    shell = sphere("segment", r, (x, 0, 0.34), M(DUN if k != 1 else DUN_HI), sg, scale=(1.05, 1.0, 0.8))
    box("seg_belly", (r * 1.6, r * 1.7, 0.06), (x, 0, 0.22), M(IRON), sg, bevel=0.02)
    for j in range(3):
        a = math.radians(-60 + 60 * j)
        box("plate_line", (0.012, r * 1.6, 0.012), (x + r * 0.7 * math.sin(a), 0, 0.34 + r * 0.78 * math.cos(a)),
            M(DUN_LO), sg, rot=(0, a, 0))
    rig.weather(shell, sg, faces=("-Y",), rust=2, base=DUN_HI, scuffs=1, scale=0.5, inset=0.2)
    for s_ in (-1, 1):
        for dx in (-0.07, 0.07):
            p = pivot("leg", (x + dx, s_ * r * 0.8, 0.26), sg)
            knee = (x + dx + 0.03, s_ * (r + 0.12), 0.3)
            tube("leg_up", (x + dx, s_ * r * 0.8, 0.26), knee, 0.016, M(IRON), p)
            tube("leg_dn", knee, (x + dx + 0.06, s_ * (r + 0.18), 0.01), 0.013, M(IRON), p)
            legs.append((p, (k + (dx > 0) + (s_ > 0)) % 2))
    segs.append(sg)
for x in (0.11, -0.27):
    cyl("seg_joint", 0.11, 0.1, (x, 0, 0.33), M(IRON), body, rot=(0, math.pi / 2, 0))

# --- head: a wedge with shear jaws ---
head = pivot("head", (0.46, 0, 0.32), body)
rig.prism("head_wedge", [(0.42, 0.2), (0.62, 0.36), (0.72, 0.3), (0.74, 0.2), (0.5, 0.14)], 0.26, (0, 0, 0),
          M(DUN_LO), head, bevel=0.015)
eyes = []
for y in (-0.07, 0.07):
    eyes.append(sphere("eye", 0.028, (0.66, y - 0.06 * (y < 0), 0.32), G(EYE, 4.0), head))
shears = []
for s_ in (-1, 1):
    sh = pivot("shear", (0.7, s_ * 0.06, 0.2), head)
    rig.prism("shear_blade", [(0.68, 0.22), (0.92, 0.17), (0.96, 0.12), (0.88, 0.14), (0.7, 0.17)], 0.03,
              (0, s_ * 0.06, 0), M(STEEL), sh)
    shears.append((sh, s_))
tube("feeler", (0.6, -0.08, 0.36), (0.78, -0.16, 0.56), 0.007, M(STEEL), head)
tube("feeler", (0.6, 0.08, 0.36), (0.74, 0.14, 0.58), 0.007, M(STEEL), head)

# --- the wire spool on its back ---
spool = pivot("spool", (-0.1, 0, 0.66), body)
cyl("spool_drum", 0.16, 0.34, (-0.1, 0, 0.66), M(RUST), spool, rot=(math.pi / 2, 0, 0))
for y in (-0.18, 0.18):
    cyl("spool_flange", 0.24, 0.025, (-0.1, y, 0.66), M(IRON), spool, rot=(math.pi / 2, 0, 0))
for k in range(5):
    torus("spool_wire", 0.17, 0.012, (-0.1, -0.13 + 0.065 * k, 0.66), M(WIRE), spool, rot=(math.pi / 2, 0, 0))
cyl("spool_hub", 0.05, 0.4, (-0.1, 0, 0.66), M(STEEL), spool, rot=(math.pi / 2, 0, 0))
for y in (-0.2, 0.2):
    tube("spool_strut", (-0.25, y, 0.4), (-0.1, y, 0.66), 0.02, M(IRON), body)
    tube("spool_strut", (0.05, y, 0.4), (-0.1, y, 0.66), 0.02, M(IRON), body)
spokes = []
for k in range(3):
    spokes.append(box("spool_spoke", (0.4, 0.008, 0.03), (-0.1, -0.195, 0.66), M(STEEL), spool,
                      rot=(0, k * math.pi / 3, 0)))

# --- tail wire guide and the coil it lays ---
tail = pivot("tail", (-0.6, 0, 0.34), body)
tube("tail_guide", (-0.6, 0, 0.34), (-0.82, 0, 0.5), 0.03, M(IRON), tail)
torus("tail_eyelet", 0.035, 0.012, (-0.84, 0, 0.52), M(STEEL), tail, rot=(0, 0.9, 0))
tube("wire_run", (-0.1, 0.0, 0.5), (-0.84, 0, 0.52), 0.006, M(WIRE), tail)
coil = pivot("coil", (-1.0, 0, 0.0), root)
for k in range(7):
    c = torus("coil_loop", 0.15, 0.012, (-0.95 - 0.075 * k, 0.01 * (k % 2), 0.15), M(WIRE), coil,
              rot=(0.15 * (k % 2), math.pi / 2 + 0.35, 0))
    for b in range(6):
        a = b * math.pi / 3 + k
        box("barb", (0.05, 0.01, 0.01), (-0.95 - 0.075 * k, 0.15 * math.cos(a), 0.15 + 0.15 * math.sin(a)),
            M(BARB), coil, rot=(a, 0, 0.8))
tube("coil_lead", (-0.84, 0, 0.52), (-0.95, 0, 0.27), 0.006, M(WIRE), coil)
lash = pivot("lash", (0.7, 0, 0.3), head)
lash_parts = []
for k in range(4):
    p = torus("lash_loop", 0.13, 0.012, (0.84 + 0.08 * k, 0, 0.32 + 0.03 * k), M(WIRE), lash,
              rot=(0, math.pi / 2 + 0.3, 0))
    for b in range(5):
        a = b * 1.25 + k
        box("lash_barb", (0.05, 0.01, 0.01), (0.84 + 0.08 * k, 0.13 * math.cos(a), 0.32 + 0.03 * k + 0.13 * math.sin(a)),
            M(BARB), lash, rot=(a, 0, 0.8))
    lash_parts.append(p)
lash.scale = (0, 0, 0)


def set_legs(t, amp=0.3):
    for p, grp in legs:
        ph = t + (math.pi if grp else 0)
        p.rotation_euler.y = amp * math.sin(ph)
        p.location.z += 0.03 * max(0.0, math.cos(ph))


def idle(i, n):
    t = rig.phase(i, n)
    for k, sg in enumerate(segs):
        sg.location.z += 0.012 * math.sin(t - k)
    head.rotation_euler.z = 0.1 * math.sin(t)
    for sh, s_ in shears:
        sh.rotation_euler.z = s_ * 0.18 * max(0.0, math.sin(2 * t))     # snip, snip
    spool.rotation_euler.y = 0.05 * i
    if i == 4:
        for e in eyes:
            e.scale = (1, 1, 0.3)


def walk(i, n):
    t = rig.phase(i, n)
    set_legs(t)
    for k, sg in enumerate(segs):
        sg.location.z += 0.02 * math.sin(t - k * 1.2)
        sg.rotation_euler.z = 0.04 * math.sin(t - k * 1.2)
    head.rotation_euler.z = 0.06 * math.sin(t)
    spool.rotation_euler.y = 0.35 * i
    coil.location.x += 0.02 * math.sin(t)


def attack(i, n):
    # rear the head back, then lash a loop of barbed wire forward and snap the shears
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.3), (1, 0.12)])
    head.rotation_euler.y = L(t, [(0, 0), (0.3, -0.35), (0.6, 0.15), (1, 0.0)])
    segs[0].rotation_euler.y = L(t, [(0, 0), (0.3, -0.15), (0.6, 0.06), (1, 0)])
    spool.rotation_euler.y = L(t, [(0, 0), (0.6, -1.4), (1, -1.6)])
    k = L(t, [(0, 0), (0.3, 0.2), (0.6, 1.0), (0.85, 1.0), (1, 0.4)])
    lash.scale = (k, k, k)
    for sh, s_ in shears:
        sh.rotation_euler.z = s_ * L(t, [(0, 0), (0.3, 0.4), (0.6, 0.0), (1, 0.1)])


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.1 * k
    head.rotation_euler.y = -0.3 * k
    for j, sg in enumerate(segs):
        sg.location.z += 0.06 * k * (1 if j % 2 else -0.3)
    for e in eyes:
        e.scale = (1, 1, 0.3)


def ko(i, n):
    body.location.z -= 0.12
    body.rotation_euler.x = 0.35
    head.rotation_euler.y = 0.3
    for j, sg in enumerate(segs):
        sg.rotation_euler.z = 0.12 * (j - 1)
    for p, grp in legs:
        p.rotation_euler.x = 0.6 if grp else -0.6
    spool.location.z -= 0.05
    spool.rotation_euler.x = 0.3
    for e in eyes:
        e.scale = (0, 0, 0)


rig.render_character("wire_crawler", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                       ("hurt", 2, hurt), ("ko", 1, ko)], fps=12, height_px=320)
