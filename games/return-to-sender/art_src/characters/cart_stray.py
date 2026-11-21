"""Cart stray: a shopping trolley gone feral in the car park. Rust-freckled
chrome basket for a body, two bike lamps zip-tied on for eyes under bent-metal
brows, a hinged bottom tray for a jaw full of bent-wire teeth, the teal handle
carried high like a tail, the child-seat flap raised like hackles, and one
wobbly front wheel."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

rig.begin(seed=107)
CHROME, CHROME_LO, TEAL, TEAL_LO, DARK = "#bcc3c6", "#8f979b", "#2f8f8a", "#246f6b", "#24272b"
EYE = "#ff6a2a"
L = rig.keys
root = pivot("root", (0, 0, 0))
tip = pivot("tip", (0, 0.36, 0), root)          # it falls over onto its far side

# --- wheels ---
wheels = []
for x, y in ((0.36, -0.27), (0.36, 0.27), (-0.4, -0.3), (-0.4, 0.3)):
    sw = pivot("caster", (x, y, 0.2), tip)
    box("caster_fork", (0.05, 0.07, 0.12), (x, y, 0.17), M(CHROME), sw)
    w = pivot("wheel", (x, y, 0.09), sw)
    cyl("tyre", 0.09, 0.055, (x, y, 0.09), M("#2b2d30"), w, rot=(math.pi / 2, 0, 0))
    cyl("hub", 0.045, 0.06, (x, y, 0.09), M(TEAL), w, rot=(math.pi / 2, 0, 0))
    box("spoke", (0.012, 0.064, 0.15), (x, y, 0.09), M(TEAL_LO), w)
    wheels.append((sw, w))
wobbly = wheels[0][0]
wobbly.rotation_euler.z = 0.5                  # the wobbly one never points straight

# --- the frame and basket (springy: the body bobs on its frame) ---
frame = pivot("frame", (0, 0, 0.22), tip)
for y in (-0.28, 0.28):
    tube("rail", (-0.46, y, 0.22), (0.42, y * 0.95, 0.22), 0.022, M(CHROME), frame)
for x in (-0.46, 0.42):
    tube("cross", (x, -0.28, 0.22), (x, 0.28, 0.22), 0.022, M(CHROME), frame)
body = pivot("body", (0, 0, 0.42), frame)
for y in (-0.28, 0.28):
    tube("upright", (-0.42, y, 0.22), (-0.38, y, 0.46), 0.022, M(CHROME), body)
    tube("brace", (0.36, y * 0.95, 0.22), (0.24, y * 0.9, 0.46), 0.02, M(CHROME), body)
# basket: deep and wide at the back, narrow and low at the snout
b0 = (-0.4, 0.3, 0.3, 0.46)        # bottom: x0, x1, half width, z
b1 = (-0.55, 0.52, 0.36, 0.9)      # top


def corner(b, sx, sy):
    return (b[0] if sx < 0 else b[1], -b[2] if sy < 0 else b[2], b[3])


for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    tube("basket_edge", corner(b0, sx, sy), corner(b1, sx, sy), 0.018, M(CHROME), body)
for b, r in ((b0, 0.018), (b1, 0.026)):
    pts = [corner(b, -1, -1), corner(b, 1, -1), corner(b, 1, 1), corner(b, -1, 1)]
    for a, c in zip(pts, pts[1:] + pts[:1]):
        tube("basket_rim", a, c, r, M(CHROME), body)
for f in (0.33, 0.66):
    bm = tuple(b0[k] + (b1[k] - b0[k]) * f for k in range(4))
    pts = [corner(bm, -1, 1), corner(bm, -1, -1), corner(bm, 1, -1), corner(bm, 1, 1)]
    for a, c in zip(pts, pts[1:]):
        tube("basket_wire_h", a, c, 0.008, M(CHROME_LO), body)
for k in range(1, 8):
    f = k / 8
    tube("basket_wire_v", (b0[0] + (b0[1] - b0[0]) * f, -b0[2], b0[3]), (b1[0] + (b1[1] - b1[0]) * f, -b1[2], b1[3]),
         0.008, M(CHROME_LO), body)
for k in range(1, 5):
    f = k / 5
    tube("basket_wire_f", (b0[1], -b0[2] + 2 * b0[2] * f, b0[3]), (b1[1], -b1[2] + 2 * b1[2] * f, b1[3]), 0.008,
         M(CHROME_LO), body)
# rust freckles on the near rim
for k in range(5):
    x = rig.rng.uniform(-0.45, 0.4)
    sphere("rust", 0.016, (x, -0.36 + 0.06 * (x - b1[0]) / (b1[1] - b1[0]) * 0, 0.9), M(rig.rng.choice(rig.RUST)), body)
# junk caught in the basket: a pink carrier bag and a flattened box
bag = pivot("bag", (-0.2, 0.0, 0.8), body)
sphere("bag", 0.16, (-0.22, 0.02, 0.84), M("#e88aa8"), bag, scale=(1.1, 0.9, 0.7))
rig.prism("bag_handle", [(-0.3, 0.9), (-0.28, 1.02), (-0.16, 1.02), (-0.14, 0.9), (-0.17, 0.9), (-0.19, 0.99),
                         (-0.25, 0.99), (-0.27, 0.9)], 0.01, (0, 0.02, 0), M("#e88aa8"), bag)
box("box_flat", (0.3, 0.2, 0.02), (0.1, 0.05, 0.62), M("#b78f58"), body, rot=(0.3, -0.4, 0))

# handle: the tail
tail = pivot("tail", (-0.55, 0, 0.9), body)
for y in (-0.3, 0.3):
    tube("handle_arm", (-0.55, y, 0.9), (-0.72, y, 1.04), 0.02, M(CHROME), tail)
tube("handle_grip", (-0.72, -0.33, 1.04), (-0.72, 0.33, 1.04), 0.032, M(TEAL), tail)
# child-seat flap: hackles
flap = pivot("flap", (-0.5, 0, 0.9), body)
box("flap", (0.03, 0.56, 0.22), (-0.48, 0, 1.0), M(TEAL), flap, bevel=0.015, rot=(0, -0.25, 0))
for k in range(5):
    box("flap_rib", (0.035, 0.012, 0.18), (-0.475, -0.22 + 0.11 * k, 1.0), M(TEAL_LO), flap, rot=(0, -0.25, 0))

# --- the face at the snout end ---
head = pivot("head", (0.52, 0, 0.82), body)
eyes = []
LOOK = math.radians(-25)                        # lamps turned a little toward the viewer
for y in (-0.17, 0.17):
    ex, ez = 0.56, 0.98
    cyl("lamp_body", 0.085, 0.1, (ex, y, ez), M(DARK), head, rot=(0, math.pi / 2, LOOK))
    torus("lamp_rim", 0.078, 0.016, (ex + 0.05 * math.cos(LOOK), y + 0.05 * math.sin(LOOK), ez), M(CHROME), head,
          rot=(0, math.pi / 2, LOOK))
    eyes.append(sphere("eye", 0.066, (ex + 0.052 * math.cos(LOOK), y + 0.052 * math.sin(LOOK), ez), G(EYE, 4.0), head,
                       scale=(0.45, 1, 1)))
    sphere("eye_pupil", 0.022, (ex + 0.08 * math.cos(LOOK), y + 0.08 * math.sin(LOOK), ez - 0.005), M("#3a0e06"), head)
    box("zip_tie", (0.02, 0.025, 0.14), (0.53, y, 0.92), M("#1b1b1b"), head)
    # bent-metal brows sloping down to the middle: always cross
    inward = 1 if y < 0 else -1
    box("brow", (0.05, 0.19, 0.03), (0.58, y, 1.08), M(CHROME_LO), head, bevel=0.006, rot=(-0.4 * inward, 0, 0))
# upper fangs: bent wires hanging from the front bottom rim
for k in range(7):
    yy = -0.27 + 0.09 * k
    rig.prism("tooth", [(-0.02, 0), (0.02, 0), (0.0, -0.1)], 0.02, (0.33, yy, 0.5), M("#ece6d6"), body,
              rot=(0, 0, LOOK * 0.5))
# the jaw: a bent bumper hinged under the snout, lower fangs pointing up
jaw = pivot("jaw", (0.3, 0, 0.42), body)
box("jaw_plate", (0.26, 0.6, 0.03), (0.42, 0, 0.36), M(TEAL), jaw, bevel=0.01, rot=(0, 0.35, 0))
tube("jaw_lip", (0.54, -0.3, 0.32), (0.54, 0.3, 0.32), 0.022, M(CHROME), jaw)
for k in range(6):
    yy = -0.225 + 0.09 * k
    rig.prism("jaw_tooth", [(-0.02, 0), (0.02, 0), (0.0, 0.09)], 0.02, (0.54, yy, 0.33), M("#ece6d6"), jaw,
              rot=(0, 0, LOOK * 0.5))
drool = box("drool", (0.014, 0.014, 0.1), (0.55, -0.16, 0.26), M("#8fbfc4"), jaw)
# shreds of caution tape caught on the rim like raised fur
for k in range(5):
    x = -0.4 + 0.2 * k
    box("tape", (0.05, 0.006, 0.14), (x, -0.37, 0.95), M("#e0b43a" if k % 2 else "#1c1b17"), body,
        rot=(0.3, 0.25 * (k - 2), 0))
frame.rotation_euler.y = 0.08                   # nose down, rump up: prowling


def spin(k):
    for sw, w in wheels:
        w.rotation_euler.y = k


def idle(i, n):
    # crouched and growling: the basket bobs on its frame, the jaw chatters, the tail twitches
    t = rig.phase(i, n)
    body.location.z += -0.02 + 0.015 * math.sin(2 * t)
    body.rotation_euler.y = 0.06 + 0.02 * math.sin(t)
    jaw.rotation_euler.y = [0.05, 0.18, 0.05, 0.18, 0.05, 0.12][i]
    tail.rotation_euler.y = 0.12 * math.sin(t)
    tail.rotation_euler.x = [0, 0.15, -0.15, 0, 0.1, 0][i]
    flap.rotation_euler.y = -0.2 + 0.05 * math.sin(2 * t)
    wobbly.rotation_euler.z = 0.5 + 0.25 * math.sin(3 * t)
    bag.rotation_euler.x = 0.06 * math.sin(t)
    if i == 4:
        for e in eyes:
            e.scale = (0.5, 1, 0.2)


def walk(i, n):
    # a bounding lope: snout and tail end bob in turn
    t = rig.phase(i, n)
    spin(2 * math.pi * i / n)
    body.rotation_euler.y = 0.07 * math.sin(t)
    body.location.z += 0.04 * abs(math.sin(t))
    tail.rotation_euler.y = -0.15 * math.sin(t + 0.6)
    jaw.rotation_euler.y = 0.08 + 0.06 * math.sin(2 * t)
    wobbly.rotation_euler.z = 0.5 + 0.45 * math.sin(2 * t)
    flap.rotation_euler.y = -0.1
    bag.rotation_euler.x = 0.12 * math.sin(t)


def attack(i, n):
    # rears back on its hind wheels, then lunges with the jaw wide and SNAPS
    t = i / (n - 1)
    root.location.x = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.45), (1, 0.15)])
    frame.rotation_euler.y = L(t, [(0, 0.08), (0.3, -0.18), (0.6, 0.16), (1, 0.1)])
    jaw.rotation_euler.y = L(t, [(0, 0.05), (0.3, 0.45), (0.5, 0.5), (0.65, 0.0), (1, 0.05)])
    tail.rotation_euler.y = L(t, [(0, 0), (0.3, 0.35), (0.6, -0.3), (1, 0)])
    flap.rotation_euler.y = L(t, [(0, 0), (0.3, -0.6), (1, -0.25)])
    spin(root.location.x / 0.09)
    for e in eyes:
        e.scale = (0.6, 1.25, 1.25)


def hurt(i, n):
    k = 1.0 if i == 0 else 0.5
    root.location.x = -0.12 * k
    frame.rotation_euler.y = 0.08 - 0.2 * k
    frame.rotation_euler.x = 0.06 * k
    jaw.rotation_euler.y = 0.3 * k
    tail.rotation_euler.y = 0.4 * k
    wobbly.rotation_euler.z = 1.2
    for e in eyes:
        e.scale = (0.5, 1, 1 - 0.7 * k)
    bag.location.z += 0.08 * k


def ko(i, n):
    # over on its side, wheels in the air
    tip.rotation_euler.x = -1.3
    jaw.rotation_euler.y = 0.35
    tail.rotation_euler.y = 0.3
    flap.rotation_euler.y = 0.3
    spin(0.7)
    for sw, w in wheels:
        sw.rotation_euler.z = 0.6
    for e in eyes:
        e.scale = (0.2, 0.3, 0.3)


rig.render_character("cart_stray", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                     ("hurt", 2, hurt), ("ko", 1, ko)], fps=14, yaw=30)
