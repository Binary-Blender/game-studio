"""Mannequin guard: Drowned Mall security. A glossy shop mannequin, faceless
but for one red visor slit, in a navy security jacket and peaked cap with a gold
star, a heavy torch for a baton, and the broken stub of its display stand still
sticking out of one calf. Moves stiffly, then all at once."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=101)
SKIN, SKIN_LO = "#e8d6b8", "#cdb895"
NAVY, NAVY_LO, GOLD, DARK, CHROME = "#2f3d5e", "#25314c", "#d0a648", "#1d1f24", "#c3c9cc"
L = rig.keys
root = pivot("root", (0, 0, 0))

legs = {}
for side, y in (("f", 0.11), ("n", -0.11)):
    hip = pivot(f"hip_{side}", (0, y, 0.95), root)
    tube(f"thigh_{side}", (0, y, 0.95), (0.02, y, 0.52), 0.065, M(SKIN), hip)
    knee = pivot(f"knee_{side}", (0.02, y, 0.52), hip)
    sphere(f"knee_ball_{side}", 0.058, (0.02, y, 0.52), M(SKIN_LO), knee)
    tube(f"shin_{side}", (0.02, y, 0.52), (0.0, y, 0.1), 0.05, M(SKIN), knee)
    sphere(f"ankle_{side}", 0.045, (0.0, y, 0.09), M(SKIN_LO), knee)
    sphere(f"foot_{side}", 0.07, (0.06, y, 0.045), M(SKIN), knee, scale=(1.7, 0.75, 0.62))
    if side == "n":
        # the display-stand stub, snapped off
        tube("stand_stub", (-0.01, y - 0.02, 0.32), (-0.16, y - 0.04, 0.27), 0.016, M(CHROME), knee)
        cyl("stand_end", 0.022, 0.02, (-0.165, y - 0.04, 0.27), M("#8a9096"), knee, rot=(0, 1.25, 0))
    legs[side] = (hip, knee)

body = pivot("body", (0, 0, 0.95), root)
sphere("pelvis", 0.15, (0, 0, 0.98), M(SKIN), body, scale=(0.9, 1.15, 0.7))
box("belt", (0.25, 0.32, 0.06), (0, 0, 1.06), M(DARK), body, bevel=0.02)
box("buckle", (0.02, 0.06, 0.04), (0.13, 0, 1.06), M(GOLD), body)
box("radio", (0.08, 0.04, 0.12), (0.02, -0.17, 1.06), M(DARK), body, bevel=0.01)
tube("radio_aerial", (0.03, -0.17, 1.12), (0.03, -0.17, 1.24), 0.006, M(DARK), body)
jacket = box("jacket", (0.27, 0.36, 0.44), (0, 0, 1.3), M(NAVY), body, bevel=0.07)
box("jacket_hem", (0.275, 0.365, 0.05), (0, 0, 1.11), M(NAVY_LO), body, bevel=0.02)
box("placket", (0.015, 0.03, 0.4), (0.137, 0, 1.3), M(NAVY_LO), body)
for z in (1.18, 1.27, 1.36):
    sphere("button", 0.012, (0.142, 0, z), M(GOLD), body)
rig.star("badge", (0.06, -0.183, 1.38), 0.04, M(GOLD), body)
box("pocket", (0.09, 0.006, 0.05), (0.06, -0.181, 1.24), M(NAVY_LO), body)
for y in (-0.19, 0.19):
    box("epaulette", (0.12, 0.08, 0.025), (0, y, 1.52), M(NAVY_LO), body, bevel=0.01)
    box("epaulette_bar", (0.02, 0.06, 0.028), (0.03, y, 1.523), M(GOLD), body)
rig.weather(jacket, body, faces=("-Y",), rust=0, scuffs=2, base="#3a4a6e", scale=0.6)
box("water_line", (0.276, 0.366, 0.035), (0, 0, 1.17), M("#22293d"), body)     # where the flood reached
tube("neck", (0, 0, 1.52), (0, 0, 1.62), 0.04, M(SKIN), body)

head = pivot("head", (0, 0, 1.6), body)
skull = sphere("skull", 0.11, (0.01, 0, 1.72), M(SKIN), head, scale=(0.9, 0.82, 1.08))
sphere("chin", 0.06, (0.05, 0, 1.65), M(SKIN), head, scale=(1.0, 1.0, 0.8))
box("visor_slit", (0.05, 0.15, 0.022), (0.085, -0.015, 1.725), M("#1a0c0c"), head, bevel=0.008, rot=(0, 0, -0.35))
visor = box("visor", (0.05, 0.13, 0.012), (0.09, -0.018, 1.725), G("#ff3a2a", 4.0), head, rot=(0, 0, -0.35))
cap = pivot("cap", (0, 0, 1.8), head)
cyl("cap_crown", 0.105, 0.08, (-0.005, 0, 1.82), M(NAVY), cap, bevel=0.02)
cyl("cap_top", 0.115, 0.03, (-0.01, 0, 1.865), M(NAVY), cap, bevel=0.01)
box("cap_band", (0.18, 0.2, 0.025), (0.0, 0, 1.79), M(DARK), cap, bevel=0.01)
rig.prism("cap_brim", [(0.06, 1.78), (0.19, 1.765), (0.19, 1.775), (0.06, 1.795)], 0.17, (0, 0, 0), M(DARK), cap)
rig.star("cap_badge", (0.103, 0, 1.825), 0.022, M(GOLD), cap, face="+X")

# arms: near holds the torch-baton, far hangs stiff
arms = {}
for side, y in (("n", -0.22), ("f", 0.22)):
    sh = pivot(f"arm_{side}", (0, y, 1.46), body)
    sphere(f"shoulder_{side}", 0.06, (0, y, 1.46), M(NAVY), sh)
    tube(f"upper_{side}", (0, y, 1.46), (0.02, y * 1.08, 1.2), 0.045, M(NAVY), sh)
    fore = pivot(f"fore_{side}", (0.02, y * 1.08, 1.2), sh)
    sphere(f"elbow_{side}", 0.04, (0.02, y * 1.08, 1.2), M(SKIN_LO), fore)
    tube(f"forearm_{side}", (0.02, y * 1.08, 1.2), (0.1, y * 1.08, 0.98), 0.035, M(SKIN), fore)
    sphere(f"hand_{side}", 0.045, (0.12, y * 1.08, 0.93), M(SKIN), fore, scale=(0.8, 0.55, 1.25))
    arms[side] = (sh, fore)
fore_n = arms["n"][1]
torch = pivot("torch", (0.12, -0.24, 0.93), fore_n)
tube("torch_body", (0.06, -0.24, 0.93), (0.42, -0.24, 0.98), 0.03, M(DARK), torch)
cyl("torch_head", 0.045, 0.08, (0.44, -0.24, 0.985), M("#3a3d44"), torch, rot=(0, math.pi / 2 - 0.14, 0))
lens = cyl("torch_lens", 0.036, 0.01, (0.485, -0.24, 0.99), G("#fff1c4", 3.0), torch, rot=(0, math.pi / 2 - 0.14, 0))
for k in range(3):
    torus("torch_grip", 0.032, 0.006, (0.14 + 0.05 * k, -0.24, 0.94 + 0.007 * k), M("#3a3d44"), torch,
          rot=(0, math.pi / 2 - 0.14, 0))
beam = cone("beam", 0.02, 0.2, 0.6, (0.79, -0.24, 1.03), G("#fff4cf", 1.2), torch, rot=(0, math.pi / 2 - 0.14, 0))
beam.scale = (0, 0, 0)
# KO props, hidden until then: its cap on the floor
cap_floor = pivot("cap_floor", (0.55, -0.1, 0.03), root)
cyl("capf_crown", 0.105, 0.08, (0.55, -0.1, 0.06), M(NAVY), cap_floor, bevel=0.02, rot=(0.3, 0.2, 0))
rig.prism("capf_brim", [(0.6, 0.0), (0.73, 0.0), (0.73, 0.015), (0.6, 0.03)], 0.17, (0, -0.1, 0.0), M(DARK), cap_floor)
cap_floor.scale = (0, 0, 0)


def stride(t, swing=0.38):
    for side, sgn in (("n", 1), ("f", -1)):
        hip, knee = legs[side]
        hip.rotation_euler.y = -sgn * swing * math.sin(t)
        knee.rotation_euler.y = 0.45 * max(0.0, sgn * math.cos(t))


def idle(i, n):
    # stock still, then the head snaps round; the visor blinks off on frame 4
    t = rig.phase(i, n)
    body.location.z += 0.004 * math.sin(t)
    head.rotation_euler.z = [0, 0, -0.45, -0.45, 0, 0][i]
    head.rotation_euler.y = [0, 0, 0.06, 0.06, 0, 0][i]
    fore_n.rotation_euler.y = -0.15
    torch.rotation_euler.y = 0.0
    if i == 4:
        visor.scale = (1, 1, 0.1)


def walk(i, n):
    t = rig.phase(i, n)
    stride(t)
    body.location.z -= 0.02 * abs(math.sin(t))
    body.rotation_euler.x = 0.03 * math.sin(t)
    arms["n"][0].rotation_euler.y = 0.32 * math.sin(t)
    arms["f"][0].rotation_euler.y = -0.32 * math.sin(t)
    fore_n.rotation_euler.y = -0.3
    head.rotation_euler.z = 0.04 * math.sin(t)


def attack(i, n):
    # torch raised overhead, then clubbed down
    t = i / (n - 1)
    sh = arms["n"][0]
    sh.rotation_euler.y = L(t, [(0, 0), (0.3, 2.6), (0.6, -0.4), (1, -0.15)])
    fore_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.4), (0.6, -0.5), (1, -0.3)])
    body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.25), (1, 0.08)])
    root.location.x = L(t, [(0, 0), (0.3, -0.04), (0.6, 0.3), (1, 0.12)])
    head.rotation_euler.y = L(t, [(0, 0), (0.6, 0.15), (1, 0.05)])
    stride(L(t, [(0, 0), (0.6, 1.2), (1, 0.6)]), swing=0.3)
    visor.scale = (1.3, 1.3, 1.6)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    body.rotation_euler.y = -0.22 * k
    root.location.x = -0.1 * k
    head.rotation_euler.x = 0.45 * k          # knocked askew on its neck peg
    head.rotation_euler.y = -0.3 * k
    arms["n"][0].rotation_euler.y = 0.6 * k
    arms["f"][0].rotation_euler.y = 0.9 * k
    arms["f"][0].rotation_euler.x = -0.4 * k
    cap.rotation_euler.y = -0.35 * k
    visor.scale = (1, 1, 1 - 0.7 * k)


def ko(i, n):
    # folds at the hips and knees like a dropped dummy; the cap rolls away
    # slumps to its knees, folded forward
    for side in ("n", "f"):
        hip, knee = legs[side]
        hip.location.z -= 0.45
        hip.rotation_euler.y = -0.5
        knee.rotation_euler.y = 2.0
    legs["n"][0].rotation_euler.x = 0.12
    body.location.z -= 0.45
    body.rotation_euler.y = 0.7
    head.rotation_euler.y = 0.6
    head.rotation_euler.x = -0.5
    arms["n"][0].rotation_euler.y = -0.5
    arms["f"][0].rotation_euler.y = -0.3
    fore_n.rotation_euler.y = 0.6
    cap.scale = (0, 0, 0)
    cap_floor.scale = (1, 1, 1)
    visor.scale = (0, 0, 0)


rig.render_character("mannequin_guard", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                          ("hurt", 2, hurt), ("ko", 1, ko)], fps=12)
