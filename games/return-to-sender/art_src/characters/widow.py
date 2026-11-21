"""Widow: the Foundry's hunter drone, sent after something fast. Eight long legs
that arch high above a low, sleek body, needle-tipped; a narrow armoured head
with one red eye-slit wrapped across its face; a long tapered abdomen held up
behind like a drawn bow, with a hairline red seam down its back; two folded
blade fangs. Black lacquer and blued steel. Quiet and exact."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
from mathutils import Matrix, Vector  # noqa: E402

import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=413)
BLACK, BLACK_HI, BLUED, BLUED_HI = "#1e2128", "#30353f", "#3f4a5c", "#5b6a80"
STEEL, PALE, RED, RED_DIM = "#a9b1ba", "#d8d2bc", "#ff2a1e", "#7a1a14"
L = rig.keys

root = pivot("root", (0, 0, 0))
H = 0.95                                    # body height
body = pivot("body", (0, 0, H), root)

# --- cephalothorax and a long, pointed head ---
thorax = sphere("thorax", 0.32, (0.1, 0, H + 0.05), M(BLACK), body, scale=(1.5, 0.95, 0.55))
sphere("thorax_plate", 0.28, (0.08, 0, H + 0.11), M(BLACK_HI), body, scale=(1.45, 0.75, 0.45))
rig.prism("thorax_keel", [(-0.3, 0.2), (0.1, 0.25), (0.45, 0.18), (0.1, 0.2)], 0.05, (0, 0, H), M(BLUED), body)
head = pivot("head", (0.5, 0, H + 0.06), body)
HX, HA, HB = 0.64, 0.2 * 1.6, 0.2 * 0.8
sphere("head", 0.2, (HX, 0, H + 0.08), M(BLACK), head, scale=(1.6, 0.8, 0.6))
rig.prism("head_crest", [(0.42, 0.15), (0.78, 0.2), (1.02, 0.1), (0.78, 0.15)], 0.06, (0, 0, H), M(BLUED), head,
          bevel=0.01)
# the eye: one red slit wrapped across the face, set in a black visor band
eye = pivot("eye", (HX + 0.1, 0, H + 0.1), head)
for k in range(15):
    t = math.radians(-84 + 12 * k)
    n = math.atan2(math.sin(t) / HB, math.cos(t) / HA)
    for name, out, w, h, mat in (("visor", 1.0, 0.08, 0.075, M("#08090b")), ("eye_slit", 1.06, 0.07, 0.034,
                                                                             G(RED, 5.0))):
        x, y = HX + out * 0.97 * HA * math.cos(t), out * 0.97 * HB * math.sin(t)
        box(name, (0.02, w, h), (x, y, H + 0.1), mat, eye if name == "eye_slit" else head, rot=(0, 0, n))
# blade fangs folded under the face
fangs = []
for s in (-1, 1):
    f = pivot("fang", (0.8, s * 0.06, H), head)
    rig.prism("fang_blade", [(0.76, 0.02), (1.02, -0.06), (1.1, -0.22), (1.02, -0.14), (0.78, -0.06)], 0.03,
              (0, s * 0.06, H), M(STEEL), f, bevel=0.004)
    fangs.append((f, s))

# --- abdomen: long, tapered, held up behind like a drawn bow ---
abd = pivot("abdomen", (-0.3, 0, H + 0.08), body)
sphere("abdomen", 0.38, (-0.78, 0, H + 0.26), M(BLACK), abd, scale=(1.75, 0.85, 0.72))
sphere("abd_plate", 0.33, (-0.76, 0, H + 0.33), M(BLACK_HI), abd, scale=(1.7, 0.7, 0.6))
for k in range(4):
    torus("abd_band", 0.28 - 0.035 * k, 0.012, (-0.46 - 0.18 * k, 0, H + 0.27), M(BLUED), abd,
          rot=(0, math.pi / 2, 0))
# a slim red hourglass on the flank
rig.flat("hourglass", [(-0.07, 0.1), (0.07, 0.1), (0.012, 0.0), (0.07, -0.1), (-0.07, -0.1), (-0.012, 0.0)],
         (-0.8, -0.335, H + 0.25), G(RED, 2.2), abd)
tube("red_seam", (-0.3, 0, H + 0.53), (-1.25, 0, H + 0.45), 0.008, G(RED_DIM, 2.0), abd)
cone("stinger", 0.05, 0.0, 0.28, (-1.55, 0, H + 0.22), M(STEEL), abd, rot=(0, -math.pi / 2 - 0.3, 0), verts=10)
abd.rotation_euler.y = -0.36
cyl("waist", 0.12, 0.2, (-0.3, 0, H + 0.08), M(BLUED), body, rot=(0, math.pi / 2, 0))

# --- eight legs: the front pair held up as scythes, six legs standing ---
# heading (deg from +X), knee height, reach
LEGS = [(-25, 2.15, 1.2), (-45, 1.8, 1.7), (-122, 1.7, 1.6), (-158, 1.95, 1.9)]
legs = []


def leg(name, deg, knee_z, reach, side, scythe=False):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    hip_r = 0.2
    ox = 0.28 if scythe else 0.08
    hip = (ox + hip_r * ca, hip_r * sa, H + 0.04)
    if scythe:
        knee = (ox + 0.42 * ca, 0.42 * sa, knee_z)
        ankle = (ox + reach * 0.75 * ca, reach * 0.75 * sa, 1.25)
        tip = (ox + reach * ca, reach * sa, 0.78)
    else:
        knee = (ox + reach * 0.5 * ca, reach * 0.5 * sa, knee_z)
        ankle = (ox + reach * 0.86 * ca, reach * 0.86 * sa, 0.55)
        tip = (ox + reach * ca, reach * sa, 0.0)
    p = pivot(name, hip, body)
    near = side == "n"
    sphere(name + "_hip", 0.06, hip, M(BLUED), p)
    tube(name + "_femur", hip, knee, 0.04, M(BLACK_HI if near else BLACK), p)
    thigh = tuple(u + (v - u) * 0.45 for u, v in zip(hip, knee))
    tube(name + "_thigh_plate", hip, thigh, 0.058, M(BLACK if near else "#16181d"), p)
    sphere(name + "_knee", 0.05, knee, M(BLUED_HI if near else BLUED), p)
    tube(name + "_tibia", knee, ankle, 0.03, M(BLACK_HI if near else BLACK), p)
    sphere(name + "_ankle", 0.034, ankle, M(BLUED), p)
    if scythe:
        # a sickle blade, curving down and back, in the plane of the leg's heading
        rig.prism(name + "_blade", [(-0.02, 0.04), (0.2, -0.02), (0.36, -0.2), (0.42, -0.46), (0.33, -0.28),
                                    (0.16, -0.1), (-0.02, -0.04)], 0.02, ankle, M(STEEL if near else "#7d858f"), p,
                  rot=(0, 0, a))
        rig.prism(name + "_edge", [(0.2, -0.02), (0.36, -0.2), (0.42, -0.46), (0.38, -0.24)], 0.024, ankle,
                  G(RED_DIM, 2.0), p, rot=(0, 0, a))
    else:
        mid = tuple(u + (v - u) * 0.7 for u, v in zip(ankle, tip))
        tube(name + "_tarsus", ankle, mid, 0.024, M(BLUED if near else BLACK_HI), p)
        tube(name + "_needle", mid, tip, 0.012, M(STEEL), p)
    return p, a


for k, (deg, kz, rr) in enumerate(LEGS):
    p, a = leg(f"leg_n{k}", deg, kz, rr, "n", scythe=k == 0)
    legs.append((p, k % 2, a, k))
for k, (deg, kz, rr) in enumerate(LEGS):
    p, a = leg(f"leg_f{k}", -deg, kz - 0.05, rr * 0.97, "f", scythe=k == 0)
    legs.append((p, (k + 1) % 2, a, k))
slash = []
for k in range(3):
    s = box("slash", (0.5, 0.01, 0.02), (1.05, -0.2, H + 0.5 - 0.15 * k), G("#ffe0d8", 3.0), root,
            rot=(0, 0.7, 0.0))
    s.scale = (0, 0, 0)
    slash.append(s)


def leg_pose(p, a, lift=0.0, swing=0.0):
    """Lift a leg about the axis across its own heading (lift > 0 raises the tip), and
    swing it forward or back around the vertical (swing > 0 toward the head)."""
    axis = Vector((-math.sin(a), math.cos(a), 0.0))
    sw = swing * (1 if a < 0 else -1)
    p.rotation_euler = (Matrix.Rotation(sw, 4, "Z") @ Matrix.Rotation(-lift, 4, axis)).to_euler()


def set_legs(t, lift=0.25, swing=0.16):
    """Alternating tetrapod gait: groups half a cycle apart."""
    for p, grp, a, k in legs:
        ph = t + (math.pi if grp else 0)
        if k == 0:
            leg_pose(p, a, 0.08 * math.sin(ph), 0.05 * math.cos(ph))     # scythes held, swaying
        else:
            leg_pose(p, a, lift * max(0.0, math.sin(ph)), swing * math.cos(ph))


def front_legs(k_raise, k_reach=0.0):
    """Lift the front pair (k=0) high and forward, like a strike pose."""
    for p, grp, a, k in legs:
        if k == 0:
            leg_pose(p, a, 0.9 * k_raise, 0.25 * abs(k_raise) + 0.2 * k_reach)


def idle(i, n):
    # perfectly still, then a small exact adjustment; the eye scans
    t = rig.phase(i, n)
    front_legs(0.06 * math.sin(t))                    # the scythes breathe
    body.location.z += 0.015 * math.sin(t)
    abd.rotation_euler.y = -0.36 - 0.04 * math.sin(t)
    eye.location.y += 0.03 * math.sin(t)
    head.rotation_euler.z = [0.0, 0.0, 0.12, 0.12, -0.05, 0.0][i]
    for p, grp, a, k in legs:
        if k == 1 and i in (2, 3):
            leg_pose(p, a, 0.15, 0.1)                       # a leg shifts, exactly
    for f, s in fangs:
        f.rotation_euler.z = s * 0.06 * math.sin(2 * t)


def walk(i, n):
    t = rig.phase(i, n)
    set_legs(t)
    body.location.z += 0.03 * abs(math.sin(t))
    body.rotation_euler.x = 0.03 * math.sin(t)
    abd.rotation_euler.y = -0.3 + 0.04 * math.sin(2 * t)
    head.rotation_euler.y = -0.04


def attack(i, n):
    # rear up on the back legs, front legs and fangs high, then a lunge and a cut
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.35, -0.1), (0.65, 0.55), (1, 0.25)])
    body.rotation_euler.y = L(t, [(0, 0), (0.35, -0.35), (0.65, 0.15), (1, 0.0)])
    body.location.z += L(t, [(0, 0), (0.35, 0.25), (0.65, -0.05), (1, 0)])
    front_legs(L(t, [(0, 0), (0.35, 0.7), (0.65, -0.75), (1, -0.15)]), L(t, [(0, 0), (0.65, 0.6), (1, 0.1)]))
    for f, s in fangs:
        f.rotation_euler.z = s * L(t, [(0, 0), (0.35, 0.45), (0.65, -0.1), (1, 0)])
        f.rotation_euler.y = L(t, [(0, 0), (0.35, -0.5), (0.65, 0.3), (1, 0)])
    abd.rotation_euler.y = L(t, [(0, -0.28), (0.35, -0.05), (0.65, -0.45), (1, -0.3)])
    if i == 3:
        for s in slash:
            s.scale = (1, 1, 1)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.12 * k
    body.rotation_euler.y = -0.15 * k
    body.rotation_euler.x = 0.08 * k
    body.location.z -= 0.08 * k
    for p, grp, a, kk in legs:
        leg_pose(p, a, 0.06 * k, -0.1 * k)        # feet stay planted as she sinks
    eye.scale = (1, 1, 0.3)
    abd.rotation_euler.y = -0.1


def skill(i, n):
    # POUNCE: crouch low, spring forward with the legs gathered, land and strike
    t = i / (n - 1)
    crouch = [1.0, 0.0, 0.0, 0.3][i]
    air = [0.0, 1.0, 0.6, 0.0][i]
    body.location.z += -0.25 * crouch + 0.7 * air
    root.location.x = [0.0, 0.5, 0.8, 0.5][i]
    body.rotation_euler.y = [-0.1, 0.25, 0.15, 0.05][i]
    for p, grp, a, k in legs:
        front = math.cos(a) > 0
        if air:
            leg_pose(p, a, (0.5 if k == 0 else 0.35) * air if front else -0.1 * air,
                     0.3 * air if front else -0.3 * air)
        else:
            leg_pose(p, a, 0.17 * crouch)           # body low, feet still on the ground
    for f, s in fangs:
        f.rotation_euler.z = s * [0.0, 0.4, 0.4, -0.1][i]
    if i == 3:
        for s in slash[:2]:
            s.scale = (1, 1, 1)
    eye.scale = (1.3, 1.3, 1.3) if i in (1, 2) else (1, 1, 1)


def ko(i, n):
    # legs folded in, body down: the dead-spider curl
    body.location.z -= 0.5
    body.rotation_euler.y = 0.12
    for p, grp, a, k in legs:
        leg_pose(p, a, 0.75, 0.2 if math.cos(a) > 0 else -0.2)
    abd.rotation_euler.y = 0.05
    eye.scale = (0.2, 0.2, 0.2)


def portrait_part(o):
    """Head, thorax and the scythes: the face you see last."""
    return o.name.startswith(("head", "visor", "eye_slit", "fang", "thorax", "leg_n0", "leg_f0"))


rig.render_character("widow", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack), ("hurt", 2, hurt),
                                ("skill", 4, skill), ("ko", 1, ko)], fps=14, yaw=10,
                     portrait=portrait_part,
                     portrait_yaw=55)
