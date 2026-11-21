"""Pick, salvage crab: a rust-orange crab bot armoured in whatever it found (a
hubcap for a back plate, a teal saucepan lid on one flank, a road-sign scrap on
the other), one big pincer and one mismatched spring-clamp claw, two eyestalks
that never match, and a burlap sack of loot slung over its back."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=33)
SHELL, SHELL_HI, SHELL_LO = "#c4562e", "#dc7442", "#93401f"
CHROME, BRASS, DARK, TEAL = "#b9c0c3", "#c9a24f", "#1b1d1e", "#3f8a86"
BURLAP, BURLAP_LO, CORD = "#b4935f", "#8f7146", "#5e4127"
EYE = "#8dffbf"

root = pivot("root", (0, 0, 0))
body = pivot("body", (0, 0, 0.42), root)

# --- the shell: a squat dome with found-object armour bolted on ---
shell = sphere("shell", 0.4, (0, 0, 0.46), M(SHELL), body, scale=(1.0, 0.92, 0.5))
sphere("belly", 0.37, (0.0, 0, 0.38), M(SHELL_LO), body, scale=(1.0, 0.9, 0.36))
box("mouth_plate", (0.08, 0.34, 0.16), (0.36, 0, 0.4), M(SHELL_LO), body, bevel=0.03)
for k in range(4):
    box("grille", (0.012, 0.26, 0.018), (0.405, 0, 0.35 + 0.035 * k), M(DARK), body)
# a hubcap for a back plate
hub = pivot("hubcap", (-0.04, 0, 0.62), body)
cyl("hubcap", 0.27, 0.05, (-0.04, 0, 0.64), M(CHROME), hub, rot=(0, -0.18, 0))
cyl("hubcap_ring", 0.2, 0.056, (-0.04, 0, 0.64), M("#8f979a"), hub, rot=(0, -0.18, 0))
cyl("hubcap_cap", 0.075, 0.075, (-0.04, 0, 0.66), M(BRASS), hub, rot=(0, -0.18, 0))
for k in range(5):
    a = k * 2 * math.pi / 5
    box("hub_spoke", (0.13, 0.035, 0.02), (-0.04 + 0.11 * math.cos(a), 0.11 * math.sin(a), 0.668 - 0.02 * math.cos(a)),
        M("#d5dadb"), hub, rot=(0, -0.18, a))
box("hub_dent", (0.07, 0.05, 0.01), (0.1, -0.13, 0.648), M("#8f979a"), hub, rot=(0, -0.18, 0.4))
# a teal saucepan lid on the near flank, knob and all
cyl("pot_lid", 0.15, 0.035, (0.0, -0.33, 0.47), M(TEAL), body, rot=(math.pi / 2 - 0.35, 0, 0))
sphere("pot_knob", 0.035, (0.0, -0.37, 0.49), M(DARK), body)
cyl("pot_lid_rim", 0.152, 0.02, (0.0, -0.325, 0.47), M("#2f6b68"), body, rot=(math.pi / 2 - 0.35, 0, 0))
# a road-sign scrap on the front (a yellow diamond: mirror-safe)
rig.diamond("sign_scrap", (0.24, -0.29, 0.5), 0.14, M("#e0b43a"), body)
rig.diamond("sign_scrap_in", (0.24, -0.296, 0.5), 0.09, M("#22201b"), body)
rig.diamond("sign_scrap_dot", (0.24, -0.3, 0.5), 0.04, M("#e0b43a"), body)
for x, z in [(-0.2, 0.44), (0.12, 0.38), (-0.08, 0.36)]:
    sphere("bottlecap", 0.022, (x, -0.33, z), M(rig.rng.choice(["#b8432f", "#c9a24f", "#3a6f9a"])), body)
for x, z, c in [(-0.28, 0.5, "#8a4a2b"), (0.18, 0.36, "#7a3f22"), (-0.12, 0.33, "#6e3a20")]:
    box("rust", (0.07, 0.01, 0.04), (x, -0.335, z), M(c), body)
box("tape", (0.1, 0.012, 0.035), (0.3, -0.24, 0.42), M("#a9aea6"), body, rot=(0, 0.4, -0.6))

# --- eyestalks: never a matching pair; the eyes look out toward the viewer ---
stalks = []
DX, DY = math.cos(math.radians(-28)), math.sin(math.radians(-28))
for side, y, h, r in (("n", -0.13, 0.3, 0.105), ("f", 0.12, 0.24, 0.08)):
    st = pivot(f"stalk_{side}", (0.28, y, 0.56), body)
    tube(f"stalk_{side}", (0.28, y, 0.56), (0.31, y, 0.56 + h), 0.03, M(CHROME), st)
    torus(f"stalk_ring_{side}", 0.034, 0.012, (0.29, y, 0.56 + h * 0.45), M(DARK), st)
    top = (0.31, y, 0.56 + h + r * 0.7)
    sphere(f"eyeball_{side}", r, top, M("#ece4d0" if side == "n" else "#a4abad"), st)
    front = (top[0] + r * 0.72 * DX, y + r * 0.72 * DY, top[2])
    if side == "n":
        torus("eye_rim", r * 0.62, 0.014, front, M(BRASS), st, rot=(0, math.pi / 2, math.radians(-28)))
    else:
        # a bottle-cap visor over the small eye
        cyl("eye_cap", r * 1.08, 0.035, (top[0] - 0.01, y, top[2] + r * 0.66), M("#b8432f"), st, rot=(0, 0.3, 0))
    sphere(f"eye_iris_{side}", r * 0.52, front, M(DARK), st)
    eye = sphere(f"eye_{side}", r * 0.4, (front[0] + 0.012 * DX, front[1] + 0.012 * DY, front[2]), G(EYE, 3.5), st)
    sphere(f"eye_glint_{side}", r * 0.13, (front[0] + r * 0.3 * DX, front[1] + r * 0.3 * DY - 0.01, front[2] + r * 0.18),
           G("#f4fff8", 3.0), st)
    stalks.append((st, eye))
(stalk_n, eye_n), (stalk_f, eye_f) = stalks
antenna = tube("antenna", (-0.15, 0.16, 0.66), (-0.08, 0.24, 1.0), 0.008, M(CHROME), body)
sphere("antenna_tip", 0.02, (-0.08, 0.24, 1.0), M("#b8432f"), body)


# --- legs: three a side, fanned; each pivot turned to its own heading ---
def leg(name, a, reach=0.8, col=SHELL_LO):
    ca, sa = math.cos(a), math.sin(a)
    hip_r, knee_r, tip_r = 0.3, 0.6, reach
    hip = (hip_r * ca, hip_r * sa, 0.4)
    knee = (knee_r * ca, knee_r * sa, 0.62)
    mid = ((knee_r * 0.45 + tip_r * 0.55) * ca, (knee_r * 0.45 + tip_r * 0.55) * sa, 0.26)
    tip = (tip_r * ca, tip_r * sa, 0.0)
    p = pivot(name, hip, body)
    p.rotation_euler.z = a
    tube(name + "_thigh", hip, knee, 0.038, M(col), p)
    sphere(name + "_knee", 0.048, knee, M(CHROME), p)
    tube(name + "_shin", knee, mid, 0.034, M(col), p)
    sphere(name + "_ankle", 0.03, mid, M(DARK), p)
    tube(name + "_foot", mid, tip, 0.022, M(DARK), p)
    return p


legs = []
for k, deg in enumerate((-48, -92, -136)):
    legs.append((leg(f"leg_n{k}", math.radians(deg)), k % 2, math.radians(deg)))
for k, deg in enumerate((48, 92, 136)):
    legs.append((leg(f"leg_f{k}", math.radians(deg), col="#7d361b"), (k + 1) % 2, math.radians(deg)))


# --- claws ---
def big_claw():
    arm = pivot("claw_arm_n", (0.3, -0.24, 0.44), body)
    tube("claw_upper_n", (0.3, -0.24, 0.44), (0.48, -0.36, 0.5), 0.045, M(SHELL), arm)
    sphere("claw_elbow_n", 0.055, (0.48, -0.36, 0.5), M(CHROME), arm)
    fore = pivot("claw_fore_n", (0.48, -0.36, 0.5), arm)
    tube("claw_fore_n", (0.48, -0.36, 0.5), (0.62, -0.36, 0.42), 0.045, M(SHELL), fore)
    sphere("claw_palm", 0.1, (0.68, -0.36, 0.42), M(SHELL_HI), fore, scale=(1.25, 0.85, 1.0))
    rig.prism("claw_top", [(0.7, 0.44), (0.98, 0.5), (1.04, 0.44), (0.94, 0.42), (0.74, 0.39)], 0.09,
              (0, -0.36, 0), M(SHELL_HI), fore, bevel=0.012)
    for k in range(3):
        rig.prism("claw_tooth", [(0.8 + 0.06 * k, 0.42), (0.84 + 0.06 * k, 0.42), (0.82 + 0.06 * k, 0.385)], 0.07,
                  (0, -0.36, 0), M("#ece2cb"), fore)
    jaw = pivot("claw_jaw", (0.72, -0.36, 0.4), fore)
    rig.prism("claw_bottom", [(0.72, 0.4), (0.74, 0.34), (0.94, 0.32), (0.98, 0.36), (0.86, 0.38)], 0.08,
              (0, -0.36, 0), M(SHELL), jaw, bevel=0.01)
    box("claw_band", (0.04, 0.12, 0.13), (0.62, -0.36, 0.43), M(BRASS), fore, bevel=0.01)
    return arm, fore, jaw


claw_arm, claw_fore, claw_jaw = big_claw()
claw_fore.scale = (1.3, 1.3, 1.3)       # one big pincer, like a fiddler crab

tool_arm = pivot("claw_arm_f", (0.3, 0.24, 0.42), body)
tube("claw_upper_f", (0.3, 0.24, 0.42), (0.46, 0.32, 0.4), 0.032, M("#7d361b"), tool_arm)
sphere("claw_elbow_f", 0.04, (0.46, 0.32, 0.4), M(CHROME), tool_arm)
tool_fore = pivot("claw_fore_f", (0.46, 0.32, 0.4), tool_arm)
tube("clamp_shaft", (0.46, 0.32, 0.4), (0.6, 0.3, 0.44), 0.026, M("#3a6f9a"), tool_fore)
rig.prism("clamp_top", [(0.6, 0.46), (0.76, 0.5), (0.78, 0.47), (0.62, 0.43)], 0.05, (0, 0.3, 0), M("#3a6f9a"),
          tool_fore)
rig.prism("clamp_bot", [(0.6, 0.42), (0.77, 0.38), (0.78, 0.41), (0.62, 0.45)], 0.05, (0, 0.3, 0), M("#2e5a7e"),
          tool_fore)
torus("clamp_spring", 0.03, 0.008, (0.6, 0.3, 0.44), M(CHROME), tool_fore, rot=(math.pi / 2, 0, 0))

# --- the sack of loot ---
sack = pivot("sack", (-0.22, 0.04, 0.62), body)
sphere("sack", 0.25, (-0.36, 0.04, 0.84), M(BURLAP), sack, scale=(0.95, 0.9, 1.0))
sphere("sack_bulge", 0.14, (-0.46, -0.1, 0.74), M(BURLAP), sack)
cone("sack_neck", 0.11, 0.065, 0.12, (-0.33, 0.04, 1.1), M(BURLAP_LO), sack, rot=(0, -0.25, 0))
torus("sack_tie", 0.075, 0.018, (-0.34, 0.04, 1.08), M(CORD), sack, rot=(0, -0.25, 0))
for x, z in [(-0.46, 0.9), (-0.3, 0.7)]:
    box("sack_patch", (0.09, 0.01, 0.08), (x, -0.19, z), M(BURLAP_LO), sack, rot=(0.25, 0, 0.1))
    box("stitch", (0.1, 0.012, 0.008), (x, -0.196, z), M(CORD), sack, rot=(0.25, 0, 0.1))
# loot poking out of the neck: a pipe, a gear, a fork, a green bottle
tube("loot_pipe", (-0.3, 0.02, 1.09), (-0.5, 0.0, 1.37), 0.03, M("#a9aea6"), sack)
cyl("loot_pipe_end", 0.04, 0.04, (-0.5, 0.0, 1.37), M("#80878a"), sack, rot=(0, -0.62, 0))
rig.gear("loot_gear", (-0.26, -0.03, 1.24), 0.08, M(BRASS), M("#8a6a2a"), sack)
tube("loot_fork", (-0.36, 0.1, 1.09), (-0.24, 0.12, 1.33), 0.01, M(CHROME), sack)
for dx in (-0.02, 0.0, 0.02):
    tube("loot_tine", (-0.24 + dx, 0.12, 1.33), (-0.235 + dx, 0.12, 1.39), 0.006, M(CHROME), sack)
tube("loot_bottle", (-0.38, 0.06, 1.09), (-0.43, 0.08, 1.25), 0.035, M("#4f8f5a"), sack)
tube("loot_bottle_neck", (-0.43, 0.08, 1.25), (-0.445, 0.085, 1.33), 0.014, M("#4f8f5a"), sack)

# --- extras that only appear in some animations (hidden at rest) ---
grab = pivot("grab", (0.9, -0.36, 0.42), body)
rig.gear("grab_gear", (0.9, -0.38, 0.42), 0.07, M(CHROME), M(DARK), grab)
grab.scale = (0, 0, 0)
clods = []
for k in range(4):
    c = sphere("clod", 0.045 + 0.012 * (k % 2), (0.6, -0.1 + 0.08 * k, 0.05), M("#6b4f33" if k % 2 else "#57402a"),
               root)
    c.scale = (0, 0, 0)
    clods.append(c)
mound = sphere("dig_mound", 0.3, (0.82, 0.12, 0.112), M("#6b4f33"), root)
lump = sphere("dig_lump", 0.12, (0.78, -0.2, 0.06), M("#57402a"), mound)
mound.scale = (0, 0, 0)
spill = []
for k, (x, y) in enumerate([(-0.75, -0.2), (-0.95, 0.05), (-0.6, 0.15)]):
    s = cyl("spill", 0.06 - 0.01 * k, 0.03, (x, y, 0.015), M([BRASS, CHROME, "#4f8f5a"][k]), root)
    s.scale = (0, 0, 0)
    spill.append(s)

# --- animation -------------------------------------------------------------------
L = rig.keys


def blink():
    for e in (eye_n, eye_f):
        e.scale = (1, 1, 0.12)


def set_legs(t, lift=0.32, swing=0.22):
    """Alternating tripod gait: group 0 and 1 are half a cycle apart."""
    for p, grp, a in legs:
        ph = t + (math.pi if grp else 0)
        p.rotation_euler.y = -lift * max(0.0, math.sin(ph))
        p.rotation_euler.z = a + swing * math.cos(ph) * (1 if a < 0 else -1)


def idle(i, n):
    # twitchy: eyestalks dart about, the clamp clicks, a blink on frame 4
    t = rig.phase(i, n)
    body.location.z += 0.012 * math.sin(t)
    look = [0.0, 0.18, 0.18, -0.12, -0.12, 0.0][i]
    stalk_n.rotation_euler.z = look
    stalk_f.rotation_euler.z = -look * 0.6 + [0, 0, 0.2, 0.2, 0, 0][i]
    stalk_n.rotation_euler.y = [0, -0.06, -0.06, 0.04, 0.04, 0][i]
    claw_jaw.rotation_euler.y = [0, 0, 0.35, 0, 0, 0][i]
    tool_fore.rotation_euler.y = 0.08 * math.sin(2 * t)
    claw_arm.rotation_euler.y = -0.05 * math.sin(t)
    sack.rotation_euler.y = 0.03 * math.sin(t + 1)
    if i == 4:
        blink()
    for p, grp, a in legs:
        p.rotation_euler.y = -0.06 * max(0.0, math.sin(2 * t + grp * math.pi + a))


def walk(i, n):
    t = rig.phase(i, n)
    set_legs(t)
    body.location.z += 0.03 * abs(math.sin(t))
    body.rotation_euler.x = 0.04 * math.sin(t)
    body.rotation_euler.y = 0.05
    stalk_n.rotation_euler.y = -0.08 + 0.06 * math.sin(2 * t)
    stalk_f.rotation_euler.y = -0.08 + 0.06 * math.sin(2 * t + 1)
    claw_arm.rotation_euler.y = -0.1 + 0.08 * math.sin(t)
    sack.rotation_euler.y = 0.06 * math.sin(2 * t)
    sack.location.z += 0.02 * abs(math.sin(t))


def attack(i, n):
    # scuttle in, pincer open wide, SNAP
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.4), (1, 0.18)])
    body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.06), (1, 0.02)])
    claw_arm.rotation_euler.y = L(t, [(0, 0), (0.3, -0.6), (0.6, -0.05), (1, -0.05)])
    claw_fore.rotation_euler.y = L(t, [(0, 0), (0.3, -0.3), (0.6, -0.1), (1, -0.05)])
    claw_jaw.rotation_euler.y = L(t, [(0, 0), (0.3, 0.75), (0.5, 0.75), (0.6, -0.05), (1, 0.0)])
    stalk_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.15), (0.6, -0.2), (1, -0.05)])
    stalk_f.rotation_euler.y = L(t, [(0, 0), (0.3, 0.15), (0.6, -0.2), (1, -0.05)])
    sack.rotation_euler.y = L(t, [(0, 0), (0.3, 0.1), (0.6, -0.18), (1, -0.05)])
    set_legs(t * 2 * math.pi, lift=0.25 * (1 - abs(2 * t - 1)))


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.1 * k
    body.rotation_euler.y = -0.2 * k
    body.rotation_euler.x = 0.08 * k
    stalk_n.rotation_euler.y = -0.5 * k
    stalk_f.rotation_euler.y = -0.6 * k
    stalk_n.rotation_euler.z = 0.3 * k
    for e in (eye_n, eye_f):
        e.scale = (1, 1, 1 - 0.75 * k)
    claw_arm.rotation_euler.y = -0.4 * k
    claw_jaw.rotation_euler.y = 0.5 * k
    sack.rotation_euler.y = 0.25 * k
    for p, grp, a in legs:
        p.rotation_euler.y = -0.25 * k


def skill(i, n):
    # Strip: snatch a part off the enemy and flick it into the sack
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.33, 0.25), (0.66, 0.1), (1, 0)])
    claw_arm.rotation_euler.y = L(t, [(0, 0), (0.33, 0.15), (0.66, -1.3), (1, -0.2)])
    claw_fore.rotation_euler.y = L(t, [(0, 0), (0.33, 0.1), (0.66, -0.6), (1, 0)])
    claw_jaw.rotation_euler.y = [0.6, 0.0, 0.0, 0.0][i]
    body.rotation_euler.y = L(t, [(0, 0), (0.33, 0.12), (0.66, -0.15), (1, 0)])
    sack.rotation_euler.y = L(t, [(0, 0), (0.66, 0.05), (1, -0.12)])
    if i in (1, 2):
        grab.scale = (1, 1, 1)
        grab.rotation_euler.y = 0.6 * i
    if i == 3:
        # the prize lands on the heap in the sack's neck; a happy squint
        grab.scale = (0.9, 0.9, 0.9)
        grab.location = (-0.3, 0.06, 1.24)
        for e in (eye_n, eye_f):
            e.scale = (1, 1, 0.45)
    stalk_n.rotation_euler.z = [0, -0.2, 0.4, 0.2][i]
    stalk_f.rotation_euler.z = [0, -0.1, 0.5, 0.3][i]


def dig(i, n):
    # nose down, pincer and clamp shovelling turns about, clods flying over the shell
    t = rig.phase(i, n)
    body.rotation_euler.y = 0.14
    body.location.z -= 0.04
    root.location.x = 0.0
    claw_arm.rotation_euler.y = -0.1 + 0.3 * math.sin(t)
    claw_fore.rotation_euler.y = -0.05 + 0.2 * math.sin(t)
    tool_arm.rotation_euler.y = 0.2 - 0.35 * math.sin(t)
    tool_fore.rotation_euler.y = 0.2 - 0.3 * math.sin(t)
    claw_jaw.rotation_euler.y = 0.3 + 0.25 * math.sin(t)
    stalk_n.rotation_euler.y = -0.25
    stalk_f.rotation_euler.y = -0.25
    sack.rotation_euler.y = -0.12 + 0.04 * math.sin(2 * t)
    for p, grp, a in legs:
        p.rotation_euler.y = 0.1 if abs(a) < 1.2 else -0.12
    mound.scale = (1, 1.15, 0.36)
    for k, c in enumerate(clods):
        u = ((i + k * n / 4) % n) / n          # each clod at its own point of the arc
        c.scale = (1, 1, 1) if 0.1 < u < 0.9 else (0, 0, 0)
        c.location = (0.75 - 1.6 * u, -0.15 + 0.1 * k, 0.2 + 0.95 * math.sin(math.pi * u))


def ko(i, n):
    body.location.z -= 0.24
    body.rotation_euler.y = -0.12
    body.rotation_euler.x = 0.06
    for p, grp, a in legs:
        p.rotation_euler.y = -0.42
        p.rotation_euler.z = a * 1.04
    stalk_n.rotation_euler.y = 1.0
    stalk_f.rotation_euler.y = 0.9
    stalk_f.rotation_euler.z = 0.4
    for e in (eye_n, eye_f):
        e.scale = (0.35, 0.35, 0.35)
    claw_arm.rotation_euler.y = -0.05
    claw_jaw.rotation_euler.y = 0.5
    tool_arm.rotation_euler.y = 0.4
    sack.rotation_euler.y = -0.85
    sack.location.z -= 0.08
    for s in spill:
        s.scale = (1, 1, 1)


rig.render_character("pick", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack), ("hurt", 2, hurt),
                               ("skill", 4, skill), ("dig", 6, dig), ("ko", 1, ko)],
                     fps=14, anim_fps={"idle": 8, "talk": 8, "dig": 10},
                     portrait=rig.above(0.43, exclude=("leg_", "claw", "sack", "loot", "clod", "dig_", "spill", "grab",
                                                      "stitch", "strap", "clamp", "claw_arm_f")),
                     portrait_yaw=40)
