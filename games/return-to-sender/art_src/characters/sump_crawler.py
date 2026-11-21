"""Sump crawler: a pump-leech from the flooded basement. A chipped green sump
pump for a head with a round intake mouth ringed in teeth, two indicator LEDs
for eyes, a float switch dangling over its brow like a lure, and a body of
algae-slick corrugated hose that humps along like a leech, dribbling water
from the clamp at its tail."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=127)
PUMP, PUMP_LO, HOSE, HOSE_RIB, ALGAE = "#55774a", "#40603a", "#2c322f", "#3c4440", "#6d8a3c"
CHROME, DARK, FLOAT = "#b9c0c3", "#151716", "#e0952e"
EYE = "#c8ff5a"
L = rig.keys
root = pivot("root", (0, 0, 0))

# --- the hose body: overlapping corrugated segments, fattest behind the head ---
segs = []
N = 6
for k in range(N):
    x = 0.22 - 0.2 * k
    r = 0.17 - 0.017 * k
    sp = pivot(f"seg{k}", (x, 0, r), root)
    cyl("hose", r, 0.24, (x, 0, r), M(HOSE), sp, rot=(0, math.pi / 2, 0))
    for d in (-0.08, 0.0, 0.08):
        torus("hose_rib", r, 0.018, (x + d, 0, r), M(HOSE_RIB), sp, rot=(0, math.pi / 2, 0))
    if k % 2 == 0:
        sphere("algae", r * 0.55, (x + 0.03, -r * 0.55, r * 1.55), M(ALGAE), sp, scale=(1.4, 0.8, 0.35))
    sphere("glint", 0.018, (x - 0.02, -r * 0.62, r * 1.72), M("#9aa8a0"), sp)
    segs.append((sp, x, r))
# tail: a hose clamp and a dribbling end
tail = pivot("tail", (-0.86, 0, 0.09), root)
torus("clamp", 0.085, 0.02, (-0.86, 0, 0.09), M(CHROME), tail, rot=(0, math.pi / 2, 0))
box("clamp_screw", (0.04, 0.04, 0.03), (-0.86, -0.02, 0.18), M(CHROME), tail)
cyl("tail_end", 0.07, 0.1, (-0.93, 0, 0.09), M(HOSE_RIB), tail, rot=(0, math.pi / 2, 0))
drips = [sphere("drip", 0.022 - 0.004 * k, (-1.0 - 0.02 * k, 0, 0.06 - 0.02 * k), M("#7fb3c2"), tail) for k in range(2)]

# --- the head: a sump pump laid on its side, intake forward ---
head = pivot("head", (0.38, 0, 0.22), root)
housing = cyl("housing", 0.22, 0.3, (0.48, 0, 0.24), M(PUMP), head, rot=(0, math.pi / 2, 0), bevel=0.03)
cyl("motor_cap", 0.17, 0.14, (0.3, 0, 0.26), M(PUMP_LO), head, rot=(0, math.pi / 2, 0), bevel=0.02)
for k in range(6):
    a = k * math.pi / 3
    box("fin", (0.12, 0.02, 0.04), (0.3, 0.18 * math.cos(a), 0.26 + 0.18 * math.sin(a)), M(PUMP_LO), head,
        rot=(a, 0, 0))
torus("lip", 0.2, 0.035, (0.63, 0, 0.24), M("#3a4236"), head, rot=(0, math.pi / 2, 0))
for x, z, c in [(0.44, 0.44, "#8a4a2b"), (0.55, 0.06, "#7a3f22")]:
    sphere("chip", 0.04, (x, -0.17, z), M(c), head, scale=(1.4, 0.5, 0.8))
box("handle", (0.2, 0.05, 0.04), (0.45, 0, 0.47), M(DARK), head, bevel=0.01)
# the mouth: dark throat, an impeller deep inside, a ring of teeth
mouth = pivot("mouth", (0.64, 0, 0.24), head)
cyl("throat", 0.16, 0.02, (0.645, 0, 0.24), M("#0b0c0b"), mouth, rot=(0, math.pi / 2, 0))
impeller = pivot("impeller", (0.64, 0, 0.24), mouth)
for k in range(3):
    box("vane", (0.01, 0.2, 0.035), (0.652, 0, 0.24), M("#5a5f5c"), impeller, rot=(k * math.pi / 3, 0, 0))
teeth = pivot("teeth", (0.65, 0, 0.24), mouth)
for k in range(10):
    a = k * 2 * math.pi / 10
    tt = rig.prism("tooth", [(-0.025, 0.0), (0.025, 0.0), (0.0, -0.06)], 0.02, (0.66, 0.0, 0.0), M("#e4dcc2"), teeth,
                   plane="XZ", rot=(0, 0, math.pi / 2))
    # stand each tooth on the rim, pointing in toward the throat
    tt.location = (0.665, 0.165 * math.cos(a), 0.24 + 0.165 * math.sin(a))
    tt.rotation_mode = "ZYX"                    # turn into the mouth plane first, then round the rim
    tt.rotation_euler = (a - math.pi / 2, 0, math.pi / 2)
# eyes: indicator LEDs on top of the housing
eyes = []
for y in (-0.08, 0.08):
    cyl("led_bezel", 0.032, 0.03, (0.56, y, 0.45), M(DARK), head)
    eyes.append(sphere("eye", 0.026, (0.56, y, 0.465), G(EYE, 4.0), head))
# float switch lure, bobbing over the brow
lure = pivot("lure", (0.42, 0, 0.47), head)
pts = [(0.42, 0, 0.47), (0.48, 0, 0.66), (0.62, 0, 0.74), (0.76, 0, 0.68)]
for a, b in zip(pts, pts[1:]):
    tube("lure_cable", a, b, 0.012, M(DARK), lure)
sphere("float", 0.06, (0.78, 0, 0.6), M(FLOAT), lure, scale=(1, 1, 1.2))
torus("float_band", 0.06, 0.008, (0.78, 0, 0.6), M("#b06e20"), lure)
tube("float_tie", (0.76, 0, 0.68), (0.78, 0, 0.66), 0.008, M(DARK), lure)
light = sphere("float_glow", 0.02, (0.81, -0.045, 0.64), G("#fff1b0", 3.0), lure)
splash = []
for k in range(3):
    s = sphere("splash", 0.03, (0.95 + 0.06 * k, -0.05 + 0.05 * k, 0.3 + 0.08 * (k % 2)), M("#9fd0dc"), root)
    s.scale = (0, 0, 0)
    splash.append(s)


def wave(t, amp=0.06, lift=0.0, push=0.0):
    """A peristaltic hump rolling from tail to head."""
    for k, (sp, x, r) in enumerate(segs):
        ph = t + k * 0.9
        sp.location.z += lift * max(0.0, math.sin(ph)) + amp * 0.3 * math.sin(ph)
        sp.scale = (1, 1 + amp * math.sin(ph), 1 + amp * math.sin(ph))
        sp.location.x += push * math.cos(ph)


def idle(i, n):
    t = rig.phase(i, n)
    wave(-t, amp=0.06)
    head.rotation_euler.y = -0.04 * math.sin(t)
    mouth.scale = (1, 1 + 0.15 * math.sin(2 * t), 1 + 0.15 * math.sin(2 * t))
    impeller.rotation_euler.x = t * 2
    lure.rotation_euler.y = 0.12 * math.sin(t)
    lure.rotation_euler.x = 0.08 * math.sin(t + 1)
    tail.rotation_euler.z = 0.15 * math.sin(t)
    for k, d in enumerate(drips):
        d.location.z -= 0.02 * ((i + k * 3) % n)
    if i == 4:
        for e in eyes:
            e.scale = (1, 1, 0.15)


def walk(i, n):
    # inchworm: a hump travels forward along the hose while the head pushes on
    t = rig.phase(i, n)
    wave(-t, amp=0.05, lift=0.12, push=0.03)
    head.location.x += 0.03 * math.sin(t)
    head.rotation_euler.y = 0.06 * math.sin(t)
    lure.rotation_euler.y = -0.2 + 0.1 * math.sin(2 * t)
    tail.rotation_euler.z = 0.2 * math.sin(t)
    impeller.rotation_euler.x = t * 2


def attack(i, n):
    # rears up, mouth gaping, then latches on
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.35), (1, 0.12)])
    head.rotation_euler.y = L(t, [(0, 0), (0.3, -0.55), (0.6, 0.12), (1, 0.0)])
    head.location.z += L(t, [(0, 0), (0.3, 0.12), (0.6, 0.02), (1, 0)])
    for k, (sp, x, r) in enumerate(segs[:3]):
        sp.location.z += L(t, [(0, 0), (0.3, 0.1 * (3 - k) / 3), (0.6, 0.0), (1, 0)])
    gape = L(t, [(0, 1), (0.3, 1.45), (0.55, 1.45), (0.7, 0.85), (1, 1)])
    mouth.scale = (1, gape, gape)
    impeller.rotation_euler.x = i * 1.3
    lure.rotation_euler.y = L(t, [(0, 0), (0.3, 0.5), (0.6, -0.3), (1, 0)])
    if i in (2, 3):
        for s in splash:
            s.scale = (1, 1, 1)
    for e in eyes:
        e.scale = (1.4, 1.4, 1.4)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.12 * k
    head.rotation_euler.y = -0.3 * k
    head.rotation_euler.x = 0.15 * k
    wave(1.0, amp=0.12 * k)
    mouth.scale = (1, 1.3, 1.3)
    lure.rotation_euler.y = 0.6 * k
    tail.rotation_euler.z = 0.4 * k
    for e in eyes:
        e.scale = (1, 1, 1 - 0.7 * k)


def ko(i, n):
    head.rotation_euler.x = 0.5
    head.location.z -= 0.03
    head.rotation_euler.y = 0.08
    for k, (sp, x, r) in enumerate(segs):
        sp.scale = (1, 1.12, 0.8)
        sp.location.z -= r * 0.2
    mouth.scale = (1, 0.8, 0.8)
    lure.rotation_euler.y = 0.9
    tail.rotation_euler.z = -0.3
    for e in eyes:
        e.scale = (0, 0, 0)
    light.scale = (0, 0, 0)


rig.render_character("sump_crawler", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                       ("hurt", 2, hurt), ("ko", 1, ko)], fps=12, yaw=30)
