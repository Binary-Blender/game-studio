"""The Ashfall Suburbs (Chapter 2): a 1950s neighbourhood gone grey.
Faded pastels, dead lawns, sagging gutters, one flickering street lamp."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403

SHINGLE = "#6a5f58"
BRICK = "#9a5a48"
WHITE_PAINT = "#d9d2c0"


def roof_x(name, w, d, h, x, y, z, mat, overhang=0.3, shingles=True):
    """Gable roof with its ridge along X: the sloped face looks at the camera."""
    w2, d2 = w / 2 + overhang, d / 2 + overhang
    verts = [(-w2, -d2, 0), (w2, -d2, 0), (w2, 0, h), (-w2, 0, h), (-w2, d2, 0), (w2, d2, 0)]
    faces = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = (x, y, z)
    if shingles:
        # Courses of shingles: thin strips stepping up the front slope.
        slope = math.atan2(h, d2)
        dark = flat("#4f4741", shadow=0.7)
        n = int(math.hypot(h, d2) / 0.28)
        for i in range(1, n):
            t = i / n
            box("course", (2 * w2, 0.03, 0.03), (x, y - d2 * (1 - t) - 0.02, z + h * t + 0.01), dark,
                rot=(slope, 0, 0))
    return obj


def porch_post(x, y, h, mat):
    box("post", (0.14, 0.14, h), (x, y, h / 2), mat)


def house(seed, wall, w, d, wall_h, roof_h, door, extra):
    rnd = random.Random(seed)
    m_wall = paint(wall, rust=0.0, streaks=0.08, scale=1.2, seed=seed, rust_color="#6d655a")
    m_roof = paint(SHINGLE, grime="#564c46", rust=0.1, scale=1.5, seed=seed + 1, rust_color="#5a4a3a")
    m_trim = paint(WHITE_PAINT, grime="#a9a08c", rust=0.1, scale=3, seed=seed + 2, rust_color="#8a7f6a")
    box("walls", (w, d, wall_h), (0, 0, wall_h / 2), m_wall, bevel=0.02)
    # Clapboard lines on the front.
    for k in range(int(wall_h / 0.22)):
        box("clap", (w, 0.02, 0.025), (0, -d / 2 - 0.01, 0.15 + k * 0.22), flat(wall, shadow=0.7))
    box("found", (w + 0.1, d + 0.1, 0.35), (0, 0, 0.17), paint("#7d776d", seed=seed + 3))
    roof_x("roof", w, d, roof_h, 0, 0, wall_h, m_roof)
    box("gutter", (w + 0.6, 0.12, 0.1), (0, -d / 2 - 0.3, wall_h - 0.02), m_trim,
        rot=(0, math.radians(rnd.uniform(-3, 3)), 0))
    dx = extra.get("door_x", 0.0)
    box("door", (0.95, 0.08, 2.05), (dx, -d / 2 - 0.03, 1.2), paint(door, rust=0.1, seed=seed + 4))
    box("door_frame", (1.2, 0.06, 2.25), (dx, -d / 2 - 0.01, 1.3), m_trim)
    C.sphere("knob", 0.04, (dx + 0.32, -d / 2 - 0.1, 1.15), flat(BRASS))
    box("step", (1.6, 0.6, 0.3), (dx, -d / 2 - 0.3, 0.15), paint("#8d877d", seed=seed + 5))
    for wx in extra.get("windows", []):
        windows(wx - 0.8, wx + 0.8, 1.1, 2.4, -d / 2 - 0.02, 1, 1, frame=m_trim, broken=extra.get("broken", 0.3),
                boarded=extra.get("boarded", 0.1), seed=seed + int(wx * 10), w=1.3, h=1.1)
        for sx in (-1, 1):   # shutters
            box("shutter", (0.32, 0.05, 1.2), (wx + sx * 0.88, -d / 2 - 0.04, 1.75),
                paint(extra.get("shutter", "#5f6f6a"), seed=seed + 6), rot=(0, math.radians(rnd.uniform(-4, 4)), 0))
    if extra.get("chimney"):
        box("chimney", (0.6, 0.6, 1.6), (w * 0.3, 0.3, wall_h + roof_h * 0.6),
            paint(BRICK, grime="#6e4034", scale=6, seed=seed + 7))
    if extra.get("antenna"):
        ax = -w * 0.25
        cyl("ant_mast", 0.025, 1.6, (ax, 0, wall_h + roof_h + 0.6), flat("#5a5e5c"))
        for k in range(3):
            box("ant_bar", (0.9 - k * 0.2, 0.02, 0.02), (ax, 0, wall_h + roof_h + 1.0 + k * 0.22), flat("#5a5e5c"),
                rot=(0, math.radians(14 if k == 1 else 0), 0))
    if extra.get("flowerbox"):
        wx = extra["windows"][0]
        box("fbox", (1.5, 0.25, 0.22), (wx, -d / 2 - 0.15, 1.0), m_trim)
        grass_tuft(wx - 0.4, -d / 2 - 0.15, 1.1, n=5, height=0.3, seed=seed, color="#7a6a48")
        grass_tuft(wx + 0.4, -d / 2 - 0.15, 1.1, n=5, height=0.25, seed=seed + 1, color="#7a6a48")
    rust_streak(-w * 0.4, -d / 2 - 0.02, wall_h - 0.05, 1.0, color="#6d655a")


@asset("house_a", 900, yaw=10, pitch=6)
def _():
    house(10, "#9fb8aa", 9.0, 6.0, 3.0, 1.9, "#c07a63",
          {"door_x": -1.0, "windows": [-3.3, 1.6], "chimney": True, "antenna": True, "flowerbox": True})
    # Carport on the right with a sagging roof.
    m = paint(WHITE_PAINT, grime="#a9a08c", seed=17)
    for x in (5.0, 7.6):
        box("cp_post", (0.12, 0.12, 2.5), (x, -2.2, 1.25), m)
    box("cp_roof", (3.2, 5.0, 0.12), (6.2, 0, 2.5), paint("#7d8a8c", rust=0.4, seed=18),
        rot=(0, math.radians(-4), 0))


@asset("house_b", 1000, yaw=10, pitch=6)
def _():
    # Two storeys: a lower house with a second floor set on top, and a porch.
    house(20, "#b3a473", 8.0, 6.0, 5.6, 2.4, "#4f6f7a",
          {"door_x": 0.0, "windows": [-2.6, 2.6], "shutter": "#5a6b4a", "broken": 0.2, "chimney": True})
    windows(-3.4, 3.4, 3.4, 4.6, -3.02, 1, 3, frame=paint(WHITE_PAINT, seed=21), broken=0.4, seed=22, w=1.1, h=1.0)
    m = paint(WHITE_PAINT, grime="#a9a08c", seed=23)
    for x in (-3.2, -1.1, 1.1, 3.2):
        porch_post(x, -4.2, 2.8, m)
    box("porch_roof", (7.2, 1.6, 0.15), (0, -3.7, 2.85), paint(SHINGLE, seed=24), rot=(math.radians(-6), 0, 0))
    box("porch_floor", (7.2, 1.6, 0.3), (0, -3.7, 0.15), paint("#8a7a66", seed=25))
    for i in range(14):
        if i not in (6, 7):
            box("baluster", (0.05, 0.05, 0.7), (-3.3 + i * 0.5, -4.45, 0.65), m)
    box("rail", (7.0, 0.08, 0.08), (0, -4.45, 1.0), m)
    # A porch swing hanging from one chain.
    box("swing", (1.3, 0.4, 0.1), (2.0, -3.6, 1.0), paint("#8a7a66", seed=26), rot=(0, math.radians(-12), 0))
    cyl("chain", 0.015, 1.6, (1.5, -3.6, 1.95), flat("#5a5e5c"), verts=4)


@asset("house_c", 900, yaw=12, pitch=6)
def _():
    house(30, "#c4a39a", 7.0, 6.0, 3.0, 1.7, "#6a7f8a",
          {"door_x": -1.2, "windows": [-2.4], "boarded": 1.0, "antenna": False})
    # Split level: the garage wing, its roller door half down and buckled.
    wing = paint("#b39089", streaks=0.08, scale=1.2, seed=31, rust_color="#6d655a")
    box("garage", (4.4, 6.0, 2.6), (5.6, 0, 1.3), wing, bevel=0.02)
    roof_x("garage_roof", 4.4, 6.0, 1.2, 5.6, 0, 2.6, paint(SHINGLE, seed=32))
    for k in range(7):
        box(f"gd{k}", (3.4, 0.06, 0.24), (5.6, -3.04, 2.2 - k * 0.26), paint(WHITE_PAINT, grime="#a9a08c", rust=0.2, seed=33),
            rot=(0, math.radians(3 if k > 4 else 0), 0))
    box("gd_dark", (3.4, 0.05, 0.6), (5.6, -3.01, 0.3), flat("#141414", shadow=0.9))
    box("basketball_board", (1.0, 0.05, 0.7), (5.6, -3.1, 3.3), paint(WHITE_PAINT, seed=34))
    C.torus("hoop", 0.22, 0.02, (5.6, -3.4, 3.0), flat("#b8432f"), rot=(0, 0, 0))


@asset("picket_fence", 480, yaw=10, pitch=6)
def _():
    m = paint(WHITE_PAINT, grime="#a39a86", rust=0.15, streaks=0.3, scale=4, seed=1, rust_color="#7a7262")
    rnd = random.Random(2)
    for k, z in enumerate((0.3, 0.75)):
        box(f"rail{k}", (4.0, 0.05, 0.08), (0, 0.04, z), m)
    for i in range(22):
        if i in (9, 15):
            continue                       # missing pickets
        x = -1.95 + i * 0.186
        lean = rnd.uniform(-4, 4) if i % 5 else rnd.uniform(-14, 14)
        h = 1.0 + rnd.uniform(-0.05, 0.05)
        slab(f"picket{i}", [(-0.05, 0), (0.05, 0), (0.05, h - 0.1), (0, h), (-0.05, h - 0.1)], 0.03, -0.02, m
             ).rotation_euler = (0, math.radians(lean), 0)
        bpy.context.scene.objects[f"picket{i}"].location = (x, 0, 0)
    grass_tuft(-1.4, -0.1, n=8, height=0.4, seed=3, color="#8a7f52")
    grass_tuft(1.2, -0.1, n=8, height=0.35, seed=4, color="#8a7f52")


@asset("mailbox", 420, yaw=22, pitch=8)
def _():
    post = paint("#7a5a3e", grime="#523b28", scale=4, seed=1)
    body = paint("#9aa3a3", grime="#6f7878", rust=0.45, streaks=0.3, scale=3, seed=2)
    box("post", (0.1, 0.1, 1.05), (0, 0, 0.52), post)
    box("arm", (0.5, 0.12, 0.08), (0, 0, 1.05), post)
    box("body", (0.55, 0.24, 0.18), (0, 0, 1.18), body)
    cyl("top", 0.12, 0.55, (0, 0, 1.27), body, rot=(0, math.radians(90), 0))
    box("door", (0.03, 0.25, 0.3), (0.29, 0, 1.22), body)
    # The flag is up: there's mail waiting. (There always is.)
    box("flag_arm", (0.04, 0.02, 0.32), (-0.05, -0.13, 1.42), flat("#b8432f"))
    box("flag", (0.14, 0.02, 0.1), (0.02, -0.13, 1.55), flat("#b8432f"))
    grass_tuft(0, -0.1, n=9, height=0.45, seed=3, color="#8a7f52")


@asset("lawn_patch", 420, yaw=10, pitch=18)
def _():
    lawn = paint("#7a6d45", grime="#5f553a", scale=4, seed=1)
    cut_below(C.sphere("mound", 1.0, (0, 0, -0.62), lawn, scale=(1.6, 0.9, 0.85)))
    rnd = random.Random(2)
    for i in range(10):
        grass_tuft(rnd.uniform(-1.3, 1.3), rnd.uniform(-0.6, 0.3), 0.1, n=7, height=rnd.uniform(0.25, 0.5),
                   seed=10 + i, color=rnd.choice(("#a8955e", "#8a7f52", "#c2ae74")))
    # A plastic lawn bird, faded to salmon, and a sprinkler head.
    bird = paint("#d99a8a", grime="#b07a6c", scale=5, seed=3)
    C.sphere("bird_body", 0.12, (0.5, -0.3, 0.55), bird, scale=(1.4, 0.8, 0.9))
    cyl("bird_neck", 0.025, 0.3, (0.62, -0.3, 0.75), bird, rot=(0, math.radians(20), 0), verts=6)
    C.sphere("bird_head", 0.05, (0.68, -0.3, 0.9), bird)
    for sx in (-0.03, 0.03):
        cyl("bird_leg", 0.008, 0.45, (0.48 + sx, -0.3, 0.3), flat("#3a3a36"), verts=4)
    cyl("sprinkler", 0.04, 0.12, (-0.6, -0.4, 0.15), paint("#5a5e5c", rust=0.5, seed=4))


def branch(x, y, z, length, radius, yaw_deg, pitch_deg, depth, mat, rnd):
    """A recursive bare branch: a tapered limb that forks."""
    yr, pr = math.radians(yaw_deg), math.radians(pitch_deg)
    dx = math.sin(pr) * math.cos(yr)
    dz = math.cos(pr)
    dyy = math.sin(pr) * math.sin(yr) * 0.3
    ex, ey, ez = x + dx * length, y + dyy * length, z + dz * length
    bpy.ops.mesh.primitive_cone_add(radius1=radius, radius2=radius * 0.65, depth=length, vertices=8,
                                    location=((x + ex) / 2, (y + ey) / 2, (z + ez) / 2))
    obj = bpy.context.active_object
    obj.data.materials.append(mat)
    direction = (ex - x, ey - y, ez - z)
    from mathutils import Vector
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    if depth > 0:
        for k in range(rnd.randint(2, 3)):
            branch(ex, ey, ez, length * rnd.uniform(0.55, 0.75), radius * 0.62,
                   yaw_deg + rnd.uniform(-60, 60), pitch_deg + rnd.uniform(-35, 35), depth - 1, mat, rnd)


@asset("tree_dead", 900, yaw=0, pitch=4)
def _():
    bark = paint("#5a524a", grime="#3f3934", scale=6, seed=1, rust_color="#4a423a", streaks=0.3)
    rnd = random.Random(3)
    branch(0, 0, 0, 2.6, 0.32, 0, 2, 0, bark, rnd)
    for yaw, pitch in ((0, -35), (180, -30), (0, 25), (180, 40), (90, 5)):
        branch(0, 0, 2.4, 1.9, 0.18, yaw, pitch, 3, bark, rnd)
    for x in (-0.4, 0.35):
        box("root", (0.7, 0.3, 0.15), (x, 0, 0.05), bark, rot=(0, math.radians(15 if x > 0 else -15), 0))
    # A tyre swing on a frayed rope, and a single ribbon tied round the trunk.
    cyl("rope", 0.015, 1.4, (1.3, 0, 2.6), flat("#8a7a5a"), verts=4)
    C.torus("tyre", 0.32, 0.11, (1.3, 0, 1.7), paint("#262523", seed=4), rot=(math.radians(90), 0, 0))
    C.torus("ribbon", 0.34, 0.03, (0, 0, 1.4), flat("#c9a23a"))


@asset("school", 1000, yaw=8, pitch=6)
def _():
    brick = paint(BRICK, grime="#7a4638", rust=0.0, streaks=0.3, scale=0.9, seed=1, rust_color="#5a3a30")
    trim = paint("#d9cfb5", grime="#a8997c", rust=0.1, seed=2, rust_color="#8a7f6a")
    box("block", (18.0, 8.0, 6.0), (0, 0, 3.0), brick, bevel=0.03)
    box("parapet", (18.3, 8.3, 0.35), (0, 0, 6.15), trim)
    for z in (0.6, 3.15):
        box("band", (18.05, 8.05, 0.18), (0, 0, z), trim)
    windows(-8.4, -2.0, 1.2, 2.9, -4.02, 1, 4, frame=trim, broken=0.5, boarded=0.15, seed=3, w=1.2, h=1.4)
    windows(2.0, 8.4, 1.2, 2.9, -4.02, 1, 4, frame=trim, broken=0.4, boarded=0.2, seed=4, w=1.2, h=1.4)
    windows(-8.4, 8.4, 3.8, 5.6, -4.02, 1, 9, frame=trim, broken=0.45, boarded=0.1, seed=5, w=1.2, h=1.4)
    # Entrance: steps, double doors, a flat canopy, the bell cupola above.
    box("entry", (3.4, 1.0, 4.0), (0, -4.3, 2.0), trim)
    box("doors", (2.2, 0.08, 2.4), (0, -4.84, 1.4), paint("#4f6f7a", rust=0.2, seed=6))
    box("door_split", (0.05, 0.1, 2.4), (0, -4.88, 1.4), flat("#2a2a2a"))
    box("canopy", (4.4, 1.8, 0.2), (0, -5.0, 3.2), trim, rot=(math.radians(-4), 0, 0))
    for x in (-1.6, 1.6):
        cyl("canopy_post", 0.07, 3.1, (x, -5.7, 1.55), trim)
    for i in range(4):
        box(f"step{i}", (3.6 - i * 0.2, 0.4, 0.18 * (4 - i)), (0, -5.0 - i * 0.35, 0.09 * (4 - i)), paint("#8d877d", seed=7))
    box("cupola", (1.6, 1.6, 1.5), (0, 0, 7.05), trim)
    roof_x("cupola_roof", 1.6, 1.6, 0.9, 0, 0, 7.8, paint("#5c6f6a", rust=0.4, seed=8), overhang=0.15, shingles=False)
    C.sphere("bell", 0.32, (0, -0.4, 7.05), paint(BRASS, rust=0.5, seed=9))
    cyl("flagpole", 0.06, 8.0, (-6.5, -6.0, 4.0), flat("#9aa3a3"))
    box("flag_rag", (0.7, 0.02, 0.35), (-6.1, -6.0, 7.6), paint("#a8a090", grime="#7a7262", seed=10), rot=(0, 0.2, 0))
    for x, L in [(-8.6, 2.2), (-3.0, 1.6), (4.8, 2.4), (8.4, 1.8)]:
        rust_streak(x, -4.02, 5.9, L, color="#5a3a30")
    moss(7.5, -4.1, 6.2, 0.45, seed=11)


@asset("playground", 640, yaw=14, pitch=8)
def _():
    red = paint("#b0574a", grime="#7a3d33", rust=0.5, seed=1)
    yellow = paint("#c9a23a", grime="#8f7228", rust=0.45, seed=2)
    steel = paint("#8c9290", rust=0.5, seed=3)
    # Swing set: A-frames and a top bar; one swing hangs, one chain snapped.
    for x in (-2.0, 0.6):
        for sy in (-1, 1):
            cyl("leg", 0.06, 2.6, (x, sy * 0.45, 1.25), red, rot=(sy * math.radians(10), 0, 0), verts=10)
    cyl("bar", 0.06, 2.8, (-0.7, 0, 2.5), red, rot=(0, math.radians(90), 0), verts=10)
    for x, snapped in ((-1.3, False), (-0.1, True)):
        cyl("chain_l", 0.012, 1.8, (x - 0.22, 0, 1.6), steel, verts=4)
        cyl("chain_r", 0.012, 1.8 if not snapped else 0.8, (x + 0.22, 0, 1.6 if not snapped else 2.1), steel, verts=4)
        box("seat", (0.5, 0.2, 0.05), (x, 0, 0.7), flat("#262523"),
            rot=(0, math.radians(30) if snapped else 0, 0))
    # Slide on the right.
    box("ladder_l", (0.06, 0.06, 2.0), (2.0, -0.25, 1.0), yellow)
    box("ladder_r", (0.06, 0.06, 2.0), (2.0, 0.25, 1.0), yellow)
    for k in range(6):
        box("rung", (0.05, 0.5, 0.04), (2.0, 0, 0.3 + k * 0.3), steel)
    box("deck", (0.6, 0.7, 0.08), (2.3, 0, 2.0), yellow)
    box("slide", (2.6, 0.55, 0.06), (3.6, 0, 1.05), steel, rot=(0, math.radians(38), 0))
    for sy in (-1, 1):
        box("lip", (2.6, 0.04, 0.12), (3.6, sy * 0.28, 1.1), steel, rot=(0, math.radians(38), 0))
    grass_tuft(-2.5, -0.3, n=8, height=0.45, seed=4, color="#8a7f52")
    grass_tuft(4.6, -0.2, n=8, height=0.4, seed=5, color="#8a7f52")


@asset("community_center", 1000, yaw=8, pitch=6)
def _():
    wall = paint("#a9c2b5", grime="#94ad9f", rust=0.0, streaks=0.08, scale=1.0, seed=1, rust_color="#6d7a70")
    cream = paint("#e0d6bc", grime="#b2a68a", rust=0.1, seed=2, rust_color="#8a7f6a")
    glass = flat("#2a3438", shadow=0.85)
    box("hall", (14.0, 8.0, 4.2), (0, 0, 2.1), wall, bevel=0.03)
    # Butterfly roof: two slabs tipped up at the ends.
    box("roof_l", (7.6, 8.8, 0.25), (-3.6, 0, 4.55), cream, rot=(0, math.radians(8), 0))
    box("roof_r", (7.6, 8.8, 0.25), (3.6, 0, 4.55), cream, rot=(0, math.radians(-8), 0))
    # Glass front in a grid, many panes gone.
    rnd = random.Random(3)
    for c in range(8):
        for r in range(2):
            x, z = -3.5 + c * 1.0, 1.0 + r * 1.5
            box("mullion", (0.06, 0.06, 3.0), (x - 0.5, -4.05, 2.0), cream)
            if rnd.random() > 0.35:
                box("pane", (0.9, 0.04, 1.4), (x, -4.03, z + 0.25), glass)
            else:
                slab("shard", [(-0.45, -0.7), (0.1, -0.7), (-0.45, rnd.uniform(-0.2, 0.4))], 0.02, -4.06,
                     flat("#5b6a72", shadow=0.8)).location = (x, 0, z + 0.25)
    box("door_dark", (1.8, 0.05, 2.4), (-0.2, -4.02, 1.2), flat("#141414", shadow=0.9))
    # The sign board (blank: its letters fell off), a starburst clock, a bulletin case.
    box("sign", (5.0, 0.2, 0.8), (3.5, -4.2, 5.2), cream, bevel=0.04)
    for k in range(3):
        box("letter_ghost", (0.45, 0.02, 0.5), (2.0 + k * 0.7, -4.32, 5.2), flat("#c9bfa5", shadow=0.85))
    cyl("clock", 0.35, 0.08, (-5.5, -4.1, 3.5), cream, rot=(math.radians(90), 0, 0))
    for k in range(8):
        a = k * math.pi / 4
        box("ray", (0.5, 0.03, 0.04), (-5.5 + math.cos(a) * 0.55, -4.12, 3.5 + math.sin(a) * 0.55),
            flat(BRASS), rot=(0, -a, 0))
    box("case", (1.6, 0.15, 1.1), (5.6, -4.1, 1.6), paint("#6a7f8a", seed=4))
    box("awning", (6.0, 1.4, 0.12), (-0.2, -4.6, 3.0), paint("#c07a63", grime="#8f5a48", rust=0.2, seed=5),
        rot=(math.radians(-10), 0, 0))
    for x in (-3.0, 2.6):
        cyl("awning_post", 0.06, 3.0, (x, -5.2, 1.5), cream)
    moss(-6.2, -4.1, 4.3, 0.4, seed=6)


@asset("hedge", 480, yaw=8, pitch=10)
def _():
    rnd = random.Random(1)
    mats = [paint(c, grime="#3f4a33", scale=6, seed=i) for i, c in enumerate(("#5a6a46", "#4f5e3e", "#66704a"))]
    dead = paint("#7a6a48", grime="#5a4e36", scale=6, seed=9)
    for i in range(26):
        x = rnd.uniform(-1.4, 1.4)
        z = rnd.uniform(0.35, 1.15)
        C.sphere(f"leaf{i}", rnd.uniform(0.3, 0.5), (x, rnd.uniform(-0.2, 0.2), z),
                 dead if rnd.random() < 0.25 else rnd.choice(mats), scale=(1.2, 0.9, 0.9))
    for i in range(5):
        cyl("twig", 0.015, 0.5, (rnd.uniform(-1.3, 1.3), -0.3, rnd.uniform(1.0, 1.5)), dead,
            rot=(0, rnd.uniform(-0.6, 0.6), 0), verts=4)


@asset("street_lamp", 640, yaw=10, pitch=4, frames=2, fps=3, anims={"idle": [0, 1]})
def _():
    pole = paint("#6b6f6a", rust=0.45, streaks=0.4, seed=1)
    cyl("pole", 0.09, 5.0, (0, 0, 2.5), pole)
    cyl("base", 0.2, 0.4, (0, 0, 0.2), pole)
    box("arm", (1.4, 0.08, 0.08), (0.65, 0, 4.95), pole, rot=(0, math.radians(-10), 0))
    head = box("head", (0.7, 0.32, 0.18), (1.4, 0, 4.8), pole, bevel=0.06)
    on = box("lens_on", (0.55, 0.26, 0.05), (1.4, 0, 4.7), glow("#ffd9a0", 3.0))
    off = box("lens_off", (0.55, 0.26, 0.05), (1.4, 0, 4.7), flat("#6a6458"))
    off.hide_render = True
    box("flyer", (0.25, 0.02, 0.35), (0, -0.1, 1.6), paint("#ddd2b8", grime="#b3a585", scale=8, seed=2))

    def pose(i):
        on.hide_render = i == 1
        off.hide_render = i == 0
    return {"pose": pose}
