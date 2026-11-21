"""Fire Control (`fire_control_boss`): the automated fire-direction computer in the
middle of no-man's land, still shelling both trenches on schedule. A concrete
pillbox plinth with gun slits; on it a grey-green computer cabinet with
reel-to-reel tape drums, rows of lamps and a punched tape spooling out of its
printer; its face is a tilted plotting table (a green map with a grid, contour
rings, brass marker pins, a red range circle and a swinging plotting arm) under
an armoured hood, with two round radar scopes for eyes; and on top a turret with a
battery of three long guns. It never leaves its bunker.

Neither Line's paint: bunker concrete and grey-green steel, CRT green and alert red."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=412)
CONC, CONC_HI, CONC_LO = "#8f8b7e", "#a29e90", "#706c61"
STEEL, STEEL_HI, STEEL_LO, IRON = "#5a6052", "#6d7463", "#454a3f", "#262826"
MAP, MAP_LO, INK, BRASS, PAPER = "#b9c9a0", "#9fb386", "#3f5a3a", "#c9a24f", "#e4dcc4"
CRT, CRT_DIM, RED, AMBER = "#7dff9a", "#2f7a46", "#ff3b24", "#ffb347"
L = rig.keys

root = pivot("root", (0, 0, 0))

# --- the pillbox plinth ---
plinth = box("plinth", (1.9, 1.5, 0.8), (0, 0, 0.4), M(CONC), root, bevel=0.12)
box("plinth_cap", (2.0, 1.6, 0.1), (0, 0, 0.82), M(CONC_HI), root, bevel=0.04)
for x in (-0.45, 0.45):
    box("gun_slit", (0.5, 0.02, 0.09), (x, -0.751, 0.52), M("#14140f"), root)
    box("slit_lip", (0.56, 0.06, 0.04), (x, -0.77, 0.59), M(CONC_LO), root)
box("front_slit", (0.02, 0.7, 0.09), (0.951, 0, 0.52), M("#14140f"), root)
for x, z, w in [(-0.7, 0.25, 0.14), (0.62, 0.2, 0.1), (0.1, 0.68, 0.12), (-0.2, 0.15, 0.08)]:
    box("conc_chip", (w, 0.012, w * 0.6), (x, -0.752, z), M(CONC_LO), root)
rig.streaks(plinth, root, "-Y", n=5, color="#5e5a50", length=0.35)
rig.hazard("plinth_hazard", (1.6, 0.08), (0.0, -0.755, 0.08), root, n=16)
for k in range(5):
    sphere("sandbag", 0.15, (0.95 - 0.02 * k, -0.6 + 0.3 * k, 0.1), M("#8f7d58"), root, scale=(0.8, 1.3, 0.6))

body = pivot("body", (0, 0, 0.87), root)

# --- the computer cabinet ---
cab = box("cabinet", (1.0, 1.1, 1.4), (-0.2, 0, 1.57), M(STEEL), body, bevel=0.06)
box("cabinet_roof", (1.06, 1.16, 0.08), (-0.2, 0, 2.3), M(STEEL_LO), body, bevel=0.025)
rig.seams(cab, body, "-Y", us=(0.5,), vs=(0.35,))
rig.rivets(cab, body, "-Y", nu=6, nv=3, r=0.014, inset=0.04)
rig.weather(cab, body, faces=("-Y",), rust=4, base="#7a8170", scuffs=4, scale=0.9, inset=0.08)
reels = []
for x in (-0.48, -0.12):
    cyl("reel_well", 0.17, 0.03, (x, -0.555, 1.95), M(IRON), body, rot=(math.pi / 2, 0, 0))
    rp = pivot("reel", (x, -0.575, 1.95), body)
    cyl("reel", 0.15, 0.025, (x, -0.575, 1.95), M("#8a7a5a"), rp, rot=(math.pi / 2, 0, 0))
    cyl("reel_tape", 0.1, 0.03, (x, -0.58, 1.95), M("#3a3026"), rp, rot=(math.pi / 2, 0, 0))
    for k in range(3):
        box("reel_hole", (0.04, 0.01, 0.04), (x + 0.09 * math.cos(k * 2.09), -0.598, 1.95 + 0.09 * math.sin(k * 2.09)),
            M(IRON), rp)
    cyl("reel_hub", 0.03, 0.04, (x, -0.59, 1.95), M(BRASS), rp, rot=(math.pi / 2, 0, 0))
    reels.append(rp)
tube("tape_run", (-0.48, -0.59, 1.8), (-0.12, -0.59, 1.8), 0.008, M("#3a3026"), body)
lamps = []
for row in range(2):
    for k in range(6):
        c = [CRT, AMBER, RED][(k + row) % 3]
        lamps.append(sphere("panel_lamp", 0.022, (-0.6 + 0.1 * k, -0.565, 1.62 - 0.08 * row), G(c, 2.5), body))
for k in range(3):
    cyl("dial", 0.045, 0.02, (-0.6 + 0.16 * k, -0.56, 1.38), M(PAPER), body, rot=(math.pi / 2, 0, 0))
    box("needle", (0.006, 0.008, 0.04), (-0.6 + 0.16 * k + 0.01, -0.572, 1.39), M(RED), body, rot=(0, 0.5 - 0.4 * k, 0))
# the printer slot and the punched tape curling out of it
box("printer", (0.4, 0.06, 0.08), (-0.35, -0.57, 1.18), M(IRON), body, bevel=0.015)
tape = pivot("tape", (-0.35, -0.6, 1.15), body)
for k in range(7):
    a = k * 0.55
    box("punch_tape", (0.12, 0.004, 0.06), (-0.35 + 0.05 * math.sin(a), -0.62 - 0.012 * k, 1.12 - 0.08 * k),
        M(PAPER), tape, rot=(0, 0.4 * math.sin(a), 0.2 * k))
    box("punch_holes", (0.08, 0.002, 0.008), (-0.35 + 0.05 * math.sin(a), -0.627 - 0.012 * k, 1.12 - 0.08 * k),
        M(INK), tape, rot=(0, 0.4 * math.sin(a), 0.2 * k))
# field telephone on the side
box("phone_box", (0.18, 0.08, 0.22), (0.12, -0.59, 1.32), M("#55603e"), body, bevel=0.02)
tube("phone_cord", (0.12, -0.64, 1.22), (0.25, -0.66, 0.98), 0.008, M(IRON), body)

# --- the face: a plotting table tipped toward you, scope eyes under a brow ---
head = pivot("head", (0.3, 0, 1.6), body)
TX, TZ, TILT = 0.62, 1.6, 0.75     # the table's centre, and how far it tips toward the viewer
table = pivot("table", (TX, 0, TZ), head)
box("table_frame", (0.86, 1.2, 0.08), (TX, 0, TZ), M(STEEL_HI), table, bevel=0.03)
box("table_map", (0.76, 1.08, 0.02), (TX, 0, TZ + 0.05), M(MAP), table)
for k in range(5):
    box("grid_u", (0.004, 1.04, 0.022), (TX - 0.3 + 0.15 * k, 0, TZ + 0.052), M(MAP_LO), table)
for k in range(7):
    box("grid_v", (0.74, 0.004, 0.022), (TX, -0.45 + 0.15 * k, TZ + 0.052), M(MAP_LO), table)
for r, cx, cy in [(0.1, -0.12, -0.2), (0.18, -0.12, -0.2), (0.09, 0.15, 0.25), (0.16, 0.14, 0.27)]:
    torus("contour", r, 0.006, (TX + cx, cy, TZ + 0.062), M(INK), table)
box("trench_line", (0.012, 1.0, 0.024), (TX + 0.3, 0, TZ + 0.06), M("#6b6a3e"), table)       # the Line, near edge
box("trench_line2", (0.012, 1.0, 0.024), (TX - 0.3, 0, TZ + 0.06), M("#4f6378"), table)      # the Other Line, far edge
ring = pivot("range_ring", (TX, -0.05, TZ + 0.066), table)
torus("range_ring", 0.16, 0.014, (TX, -0.05, TZ + 0.066), G(RED, 2.0), ring)
for x, y, c in [(0.3, -0.35, "#6b6a3e"), (0.3, 0.3, "#6b6a3e"), (-0.3, -0.3, "#4f6378"), (-0.3, 0.35, "#4f6378")]:
    tube("pin", (TX + x, y, TZ + 0.06), (TX + x, y, TZ + 0.14), 0.007, M(BRASS), table)
    rig.prism("pin_flag", [(0, 0), (0.0, 0.06), (0.025, 0.03)], 0.005, (TX + x, y, TZ + 0.11), M(c), table)
arm = pivot("plot_arm", (TX - 0.36, 0.0, TZ + 0.08), table)
cyl("arm_pivot", 0.045, 0.04, (TX - 0.36, 0.0, TZ + 0.08), M(BRASS), arm)
box("arm_rule", (0.6, 0.045, 0.014), (TX - 0.07, 0.0, TZ + 0.085), M(BRASS), arm)
cone("arm_marker", 0.03, 0.0, 0.07, (TX + 0.22, 0.0, TZ + 0.12), G(RED, 2.5), arm, rot=(math.pi, 0, 0), verts=8)
for y in (-0.5, 0.5):
    tube("table_strut", (TX + 0.25, y, TZ - 0.25), (TX - 0.05, y, 0.92), 0.03, M(IRON), head)
table.rotation_euler.y = TILT
# scope eyes on the cabinet front, under an armoured brow
eyes = []
sweeps = []
for y in (-0.3, 0.3):
    cyl("scope_ring", 0.16, 0.1, (0.33, y, 2.04), M(IRON), head, rot=(0, math.pi / 2, 0))
    cyl("scope_glass", 0.13, 0.02, (0.385, y, 2.04), G(CRT_DIM, 2.0), head, rot=(0, math.pi / 2, 0))
    for r in (0.05, 0.095):
        torus("scope_grid", r, 0.004, (0.395, y, 2.04), M("#2a5f3a"), head, rot=(0, math.pi / 2, 0))
    sw = pivot("scope_sweep", (0.4, y, 2.04), head)
    box("sweep_line", (0.006, 0.012, 0.12), (0.4, y, 2.1), G("#eaffef", 3.0), sw)
    eyes.append(sphere("eye_blip", 0.03, (0.405, y + 0.04, 2.07), G(CRT, 4.0), head))
    sweeps.append(sw)
hood = rig.prism("brow", [(0.28, 2.18), (0.62, 2.12), (0.66, 2.2), (0.28, 2.3)], 1.16, (0, 0, 0), M(STEEL_LO), head,
                 bevel=0.02)
box("brow_rivets", (0.02, 1.0, 0.02), (0.6, 0, 2.17), M("#8d8f84"), head)

# --- the gun battery on top ---
turret = pivot("turret", (-0.2, 0, 2.34), body)
cyl("turret_ring", 0.48, 0.1, (-0.2, 0, 2.38), M(IRON), turret)
tbody = box("turret_body", (0.9, 1.0, 0.36), (-0.25, 0, 2.6), M(STEEL_HI), turret, bevel=0.08)
rig.weather(tbody, turret, faces=("-Y",), rust=2, base="#7a8170", scuffs=2, scale=0.7)
rig.bars("battery_marks", (-0.4, -0.505, 2.6), 3, 0.14, M(PAPER), turret)
guns = []
flashes = []
for k, y in enumerate((-0.3, 0.0, 0.3)):
    g = pivot("gun", (0.15, y, 2.62), turret)
    cyl("gun_mantlet", 0.12, 0.2, (0.18, y, 2.62), M(STEEL_LO), g, rot=(0, math.pi / 2, 0))
    tube("gun_barrel", (0.2, y, 2.62), (1.45, y, 3.05), 0.06, M(IRON), g)
    cyl("gun_sleeve", 0.085, 0.3, (0.35, y, 2.672), M(STEEL_LO), g, rot=(0, math.pi / 2 - 0.33, 0))
    cyl("gun_brake", 0.085, 0.12, (1.45, y, 3.05), M(STEEL_LO), g, rot=(0, math.pi / 2 - 0.33, 0))
    f = cone("flash", 0.15, 0.0, 0.4, (1.65, y, 3.12), G(AMBER, 2.4), g, rot=(0, math.pi / 2 - 0.33, 0), verts=8)
    f.scale = (0, 0, 0)
    guns.append(g)
    flashes.append(f)
alarm = []
for y in (-0.42, 0.42):
    cyl("lamp_base", 0.06, 0.04, (-0.6, y, 2.8), M(IRON), turret)
    alarm.append(sphere("alarm_lamp", 0.07, (-0.6, y, 2.88), G(RED, 3.0), turret))
mast = pivot("mast", (-0.55, 0.1, 2.78), turret)
tube("aerial", (-0.55, 0.1, 2.78), (-0.65, 0.12, 3.5), 0.012, M(STEEL), mast)
tube("aerial_x", (-0.65, -0.05, 3.35), (-0.65, 0.29, 3.35), 0.008, M(STEEL), mast)
puffs = []
for k in range(4):
    p = sphere("smoke", 0.14 + 0.05 * k, (1.6 + 0.12 * k, -0.15 + 0.1 * k, 3.15 + 0.12 * k), M("#bdb6a4"), turret)
    p.scale = (0, 0, 0)
    puffs.append(p)
beam = pivot("ranging_beam", (1.4, -0.3, 3.04), root)
tube("ranging_beam", (1.4, -0.3, 3.04), (2.2, -0.3, 3.28), 0.025, G(RED, 2.4), beam)
beam.scale = (0, 0, 0)
cracks = pivot("cracks", (0, 0, 0), root)
for k in range(4):
    box("crack", (0.22, 0.012, 0.015), (-0.25 + 0.12 * k, -0.761, 0.75 - 0.12 * k), M("#14140f"), cracks,
        rot=(0, 0.6 * (-1) ** k, 0))
cracks.scale = (0, 0, 0)


def tick(i, n, speed=1.0):
    for k, rp in enumerate(reels):
        rp.rotation_euler.y = speed * (0.6 + 0.3 * k) * i
    for k, lp in enumerate(lamps):
        on = (k * 7 + i * 3) % 5 < 3
        lp.scale = (1, 1, 1) if on else (0.3, 0.3, 0.3)
    for k, sw in enumerate(sweeps):
        sw.rotation_euler.x = speed * 1.05 * i + 2 * k


def idle(i, n):
    # computing the schedule: reels turning, lamps flickering, the arm plotting
    t = rig.phase(i, n)
    tick(i, n)
    arm.rotation_euler.z = 0.5 * math.sin(t)
    tape.rotation_euler.x = 0.05 * math.sin(t)
    for k, g in enumerate(guns):
        g.rotation_euler.y = -0.04 * math.sin(t + k)
    turret.rotation_euler.z = 0.03 * math.sin(t)
    for a in alarm:
        a.scale = (1, 1, 1) if i % 2 == 0 else (0.5, 0.5, 0.5)


def attack(i, n):
    # BARRAGE: the battery fires gun by gun, ripple left to right
    t = i / (n - 1)
    tick(i, n, 2.0)
    arm.rotation_euler.z = -0.4
    for k, g in enumerate(guns):
        g.rotation_euler.y = -0.12
        fire = i - 1 == k
        g.location.x = -0.12 if fire else (-0.05 if i - 2 == k else 0.0)
        flashes[k].scale = (1, 1, 1) if fire else (0, 0, 0)
    body.location.z -= 0.02 if i in (1, 2, 3) else 0.0
    for k, p in enumerate(puffs):
        if i >= 2 + k // 2:
            p.scale = (1, 1, 1)
            p.location.z += 0.08 * (i - 2)
    for a in alarm:
        a.scale = (1.3, 1.3, 1.3)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    body.rotation_euler.x = 0.04 * k
    body.rotation_euler.y = -0.04 * k
    body.location.x -= 0.05 * k
    head.rotation_euler.y = -0.1 * k
    for g in guns:
        g.rotation_euler.y = 0.12 * k
    for e in eyes:
        e.scale = (0.4, 0.4, 0.4)
    for lp in lamps:
        lp.scale = (0.3, 0.3, 0.3)
    tape.rotation_euler.y = 0.3 * k


def skill(i, n):
    # RANGING SHOT: the arm swings to a target, the range ring flares, one gun
    # elevates, paints the mark with a red beam, and fires a single round
    t = i / (n - 1)
    tick(i, n, 1.5)
    arm.rotation_euler.z = L(t, [(0, 0.5), (0.4, -0.6), (1, -0.6)])
    s = L(t, [(0, 1.0), (0.4, 1.6), (0.7, 1.0), (1, 1.3)])
    ring.scale = (s, s, 1)
    guns[0].rotation_euler.y = L(t, [(0, 0), (0.4, -0.2), (1, -0.2)])
    if i >= 1:
        beam.scale = (1, 1, 1)
    if i == 3:
        flashes[0].scale = (1, 1, 1)
        guns[0].location.x = -0.12
    for e in eyes:
        e.scale = (1.4, 1.4, 1.4)


def ko(i, n):
    body.rotation_euler.y = 0.06
    body.rotation_euler.x = 0.04
    body.location.z -= 0.05
    table.rotation_euler.y = TILT - 0.35
    arm.rotation_euler.z = 1.2
    for k, g in enumerate(guns):
        g.rotation_euler.y = 0.25 + 0.1 * k
    for e in eyes:
        e.scale = (0, 0, 0)
    for sw in sweeps:
        sw.scale = (0, 0, 0)
    for lp in lamps:
        lp.scale = (0, 0, 0)
    for a in alarm:
        a.scale = (0, 0, 0)
    ring.scale = (0, 0, 0)
    cracks.scale = (1, 1, 1)
    for k, p in enumerate(puffs):
        p.scale = (1.2,) * 3
        p.location = (-0.6 + 0.3 * k, 0.1, 2.95 + 0.25 * k)


rig.render_character("fire_control_boss", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt),
                                            ("skill", 4, skill), ("ko", 1, ko)],
                     fps=10, yaw=40,
                     portrait=lambda o: not o.name.startswith(("plinth", "slit", "gun_", "battery", "table_strut", "front_slit", "conc",
                                                               "sandbag", "streak", "hazard", "plinth_hazard",
                                                               "smoke", "flash", "ranging", "crack", "rust", "scuff",
                                                               "punch", "phone", "printer", "dial", "needle",
                                                               "aerial", "alarm", "lamp_base"))
                     and rig.above(1.45)(o),
                     portrait_yaw=40)
