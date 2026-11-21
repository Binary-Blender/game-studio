"""Chapter 4, the front line and Fire Control: two trench lines a hundred metres apart,
grey and tired, and the concrete bunker in the middle that still shells the ground
between them. `sandbags`, `barbed_wire` (wire drawn without a cut edge),
`trench_wall` (tiles every 8 m), `burnt_tank`, `watchtower`, `crater` (flat),
`fire_control_bunker`, `bunker_back_wall` (tiles every 8 m, 4.0 m to fit the `bunker`
ceiling), and the far layer `front_far`.

    $B -b --factory-startup -P "$S\\front_family.py" -- [preview] [name ...]
"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K
from frontkit import *  # noqa: F401,F403
from mallkit import arc, tube
from mathutils import Vector


def timber(seed=0, grey=True):
    return paint(TIMBER if grey else "#7a6448", grime=TIMBER_DARK, scale=4, seed=seed, streaks=0.3,
                 rust_color="#3e382f")


def mud(seed=0):
    return paint(MUD, grime=MUD_DARK, scale=2, seed=seed, streaks=0.2, rust_color="#2f2a23")


# --- props ---------------------------------------------------------------------------------

@asset("sandbags", 520, yaw=10, pitch=10)
def _():
    """A breastwork of sandbags, five courses, curving back at one end, the top course
    slumped where a bag has split and spilled."""
    rnd = random.Random(3)
    mats = sandbag_mats(grey=True)
    tie = flat("#5a5242", shadow=0.7)
    bs = Batches("bags")
    sandbag_wall(bs, -1.3, 1.3, 5, 0.0, 0.0, rnd, mats, bag=0.6, tie_mat=tie, slump=0.06)
    # The return at the right end, angled back.
    for c in range(4):
        for k in range(2):
            x = 1.45 + k * 0.12 + (c % 2) * 0.05
            sandbag(bs, x, 0.3 + k * 0.45, 0.09 + c * 0.17, rnd, mats, 0.6, rot_z=math.radians(70))
    # A split bag spilling sand.
    sandbag(bs, -0.5, -0.08, 0.95, rnd, mats, 0.55, rot_z=0.15)
    bs.build()
    sand = paint("#9c8e6a", grime="#7c7054", scale=8, seed=4)
    for k in range(6):
        C.sphere(f"spill{k}", 0.08 + k * 0.01, (-0.75 + k * 0.05, -0.32, 0.03 + (5 - k) * 0.01), sand, scale=(1.6, 1, 0.4))
    for x in (-1.5, 0.4, 1.2):
        grass_tuft(x, -0.3, n=6, height=0.3, seed=int(x * 10) + 50, color="#7a7650")


@asset("barbed_wire", 520, yaw=6, pitch=8)
def _():
    """A run of wire entanglement: X-shaped timber trestles with two coils of barbed
    wire between them and strands along the top. The trestles get the cut edge; the wire
    is drawn without one (an edge would swallow it)."""
    rnd = random.Random(5)
    wood = timber(1)
    frame = []
    for x in (-1.6, 0.0, 1.6):
        for sgn in (-1, 1):
            frame.append(cyl(f"trestle{x}{sgn}", 0.045, 1.35, (x, 0, 0.58), wood,
                             rot=(0, sgn * math.radians(24), rnd.uniform(-0.05, 0.05)), verts=8))
        frame.append(cyl(f"trestle_bar{x}", 0.035, 0.9, (x, 0, 0.95), wood, rot=(math.radians(90), 0, 0), verts=8))
        frame.append(C.torus(f"lash{x}", 0.055, 0.015, (x, 0, 0.58), flat("#5a5040"), rot=(0, math.radians(90), 0)))
    frame.append(cyl("rail", 0.035, 3.4, (0, 0, 1.12), wood, rot=(0, math.radians(90), 0), verts=8))
    wire_m = paint(WIRE, rust=0.5, scale=20, seed=2, rust_color="#7a4a2a", shadow=0.6)
    bw = Batch("wire", wire_m, smooth=False)
    concertina(bw, -1.7, 1.7, -0.2, 0.42, 0.38, 0.22, rnd, r_wire=0.007, barbs=bw)
    concertina(bw, -1.6, 1.6, 0.25, 0.4, 0.36, 0.25, rnd, r_wire=0.007, barbs=bw)
    for z, y in ((1.05, -0.3), (0.7, -0.38), (0.35, -0.42)):
        strand(bw, (-1.75, y, z), (1.75, y, z), rnd, sag=0.06, r_wire=0.006, barbs=bw)
    wires = [bw.build()]
    return mesh_behind(frame, wires)


# --- trench_wall ---------------------------------------------------------------------------

@asset("trench_wall", 760, yaw=0, pitch=0, crop_x_m=TRENCH_TILE)
def _():
    """The back of a trench: a timber-revetted earth face on posts every 2 m, a firestep,
    a sandbag parapet on top, and per 8 m a ladder over the top, a periscope, a hooked
    lantern, a dugout shelf of tins and a duckboard edge. Tiles every 8 m."""
    def bay(dx):
        rnd = random.Random(11)                  # same draw every period, so it tiles
        bs = Batches(f"tw{int(dx)}", origin=(dx, 0, 0))
        earth = mud(1)
        wood = timber(2)
        dark = timber(3)
        # Earth face behind everything, ragged at the top.
        pts = [(-4.0, 0), (4.0, 0)]
        for k in range(16, -1, -1):              # periodic over 8 m, so the seam meets
            pts.append((-4.0 + k * 0.5, 2.35 + 0.08 * math.sin(k * math.tau * 3 / 16) + 0.05 * math.sin(k * math.tau * 5 / 16)))
        e = slab(f"earth{dx}", [(x, z) for x, z in pts], 0.4, 0.15, earth)
        e.location.x = dx
        # Revetment: horizontal planks (each its own 8 m object so the grain tiles).
        for k in range(9):
            z = 0.18 + k * 0.22
            if k in (3,):
                continue                         # a plank fallen out: earth shows
            box(f"plank{dx}_{k}", (8.0, 0.06, 0.2), (dx, 0.08, z), wood if k % 3 else dark)
        box(f"gap_shadow{dx}", (8.0, 0.02, 0.18), (dx, 0.12, 0.18 + 3 * 0.22), flat(MUD_DARK, shadow=0.9))
        # Posts every 2 m, a little out of true.
        for k in range(4):
            x = -3.0 + k * 2.0
            box(f"post{dx}_{k}", (0.16, 0.14, 2.5), (dx + x, 0.0, 1.2), dark,
                rot=(0, rnd.uniform(-0.04, 0.04), 0))
            for z in (0.5, 1.6):
                C.sphere(f"nail{dx}{k}{z}", 0.02, (dx + x, -0.08, z), flat("#5a5650"))
        # Firestep: a ledge of planks on the earth.
        box(f"step{dx}", (8.0, 0.4, 0.12), (dx, -0.2, 0.55), wood)
        box(f"step_face{dx}", (8.0, 0.05, 0.55), (dx, -0.4, 0.27), dark)
        for k in range(4):
            box(f"step_leg{dx}{k}", (0.1, 0.1, 0.5), (dx - 3.0 + k * 2.0 + 1.0, -0.38, 0.25), dark)
        # Sandbag parapet along the top: two courses, a little ragged.
        mats = sandbag_mats(grey=True)
        tie = flat("#5a5242", shadow=0.7)
        bag = TRENCH_TILE / 13                   # a whole number of bags per period
        for c in range(2):
            for k in range(13):
                x = -4.0 + (k + 0.5 + 0.5 * c) * bag
                sandbag(bs, dx + x, 0.05 + c * 0.04, 2.38 + c * 0.17, rnd, mats, bag * 1.02,
                        rot_z=rnd.uniform(-0.06, 0.06), tie_mat=tie if rnd.random() < 0.3 else None)
        # Ladder over the top.
        lx = dx - 1.0
        for sx in (-0.22, 0.22):
            box(f"ladder_rail{dx}{sx}", (0.07, 0.07, 2.9), (lx + sx, -0.55, 1.45), wood, rot=(math.radians(-10), 0, 0))
        for k in range(8):
            z = 0.25 + k * 0.33
            box(f"rung{dx}{k}", (0.5, 0.05, 0.05), (lx, -0.55 + (z - 1.45) * math.tan(math.radians(10)), z), dark)
        # A periscope poking over the parapet.
        steel = paint(STEEL, rust=0.4, seed=5)
        box(f"scope{dx}", (0.1, 0.1, 1.2), (dx + 2.0, -0.2, 2.2), steel)
        box(f"scope_head{dx}", (0.12, 0.2, 0.14), (dx + 2.0, -0.25, 2.85), steel)
        box(f"scope_eye{dx}", (0.08, 0.03, 0.06), (dx + 2.0, -0.36, 2.85), flat("#9ab0a8", shadow=0.9))
        box(f"scope_bot{dx}", (0.12, 0.18, 0.12), (dx + 2.0, -0.27, 1.62), steel)
        # A lantern on a hook nail (unlit: the trenches are tired of light).
        cyl(f"hook{dx}", 0.012, 0.15, (dx + 0.0, -0.05, 1.85), flat("#3a3a36"), rot=(math.radians(90), 0, 0), verts=6)
        cyl(f"lantern{dx}", 0.07, 0.18, (dx + 0.0, -0.14, 1.65), paint("#8a8466", rust=0.4, seed=6), verts=12)
        cyl(f"lantern_cap{dx}", 0.08, 0.04, (dx + 0.0, -0.14, 1.76), flat("#3a3a36"), verts=12)
        C.sphere(f"lantern_glass{dx}", 0.055, (dx + 0.0, -0.18, 1.64), flat("#b8a878", shadow=0.85), scale=(1, 0.5, 1.2))
        # A shelf cut in the earth (the plank gap) with tins and a mess kit.
        for k in range(3):
            cyl(f"tin{dx}{k}", 0.05, 0.12, (dx + 1.0 + k * 0.14, -0.05, 0.85), paint(("#7a7a68", "#8a5a3a", "#6a6e5a")[k], rust=0.3, seed=7 + k), verts=12)
        box(f"shelf{dx}", (0.6, 0.18, 0.03), (dx + 1.1, -0.04, 0.78), dark)
        # Pegs with a coat of webbing hung up.
        box(f"webbing{dx}", (0.24, 0.05, 0.45), (dx + 3.1, -0.15, 1.45), paint(OLIVE, grime=OLIVE_DARK, seed=10),
            rot=(0, 0.05, 0))
        # Duckboard edge at the foot, and run-off mud.
        for k in range(16):
            box(f"duck{dx}{k}", (0.06, 0.3, 0.04), (dx - 4.0 + 0.25 + k * 0.5, -0.65, 0.04), wood)
        box(f"duck_rail{dx}", (8.0, 0.06, 0.05), (dx, -0.55, 0.02), dark)
        bs.build()
        for xs, L in ((-3.4, 1.1), (-0.4, 0.8), (2.6, 1.3)):
            rust_streak(dx + xs, 0.04, 2.3, L, width=0.1, color="#3e372e")
    periodic(bay, TRENCH_TILE)
    clip_x(-5.0, 5.0)


# --- big pieces --------------------------------------------------------------------------

@asset("burnt_tank", 900, yaw=14, pitch=8)
def _():
    """A tank that burned here years ago: scorched hull and rust, a track thrown off its
    wheels, the turret knocked askew with its gun drooping to the ground, the hatch open
    and an apple sapling growing out of it. Faces right."""
    hull = paint("#55544a", grime="#3a3832", rust=0.22, streaks=0.4, scale=1.2, seed=1, rust_color="#6a3c24")
    scorched = paint(SCORCH, grime="#1c1a18", rust=0.3, scale=2, seed=2, rust_color="#6a3a22")
    track_m = paint("#3a3632", grime="#26231f", rust=0.5, scale=6, seed=3, rust_color="#6a3a22")
    wheel = paint("#45443c", rust=0.3, seed=4, rust_color="#6a3c24")
    # Lower hull: a long sloped-nose box.
    slab("hull", [(-3.0, 0.55), (2.6, 0.55), (3.2, 1.05), (2.8, 1.55), (-2.9, 1.6), (-3.1, 1.2)], 2.6, -1.3, hull)
    slab("hull_scorch", [(1.2, 1.0), (2.6, 0.6), (3.15, 1.05), (2.75, 1.5), (1.6, 1.55)], 0.02, -1.31, scorched)
    # Near-side track run and road wheels; the track hangs off at the back.
    box("fender", (6.0, 0.4, 0.06), (0.1, -1.45, 1.25), hull)
    for k in range(6):
        x = -2.3 + k * 0.9
        cyl(f"wheel{k}", 0.36, 0.2, (x, -1.45, 0.45), wheel, rot=(math.radians(90), 0, 0))
        cyl(f"wheel_hub{k}", 0.12, 0.24, (x, -1.45, 0.45), scorched, rot=(math.radians(90), 0, 0))
    cyl("sprocket", 0.4, 0.2, (2.75, -1.45, 0.7), wheel, rot=(math.radians(90), 0, 0))
    cyl("idler", 0.32, 0.2, (-2.95, -1.45, 0.65), wheel, rot=(math.radians(90), 0, 0))
    # Track: plates along the bottom and over the top, broken at the back and draped.
    for k in range(26):
        x = -2.7 + k * 0.21
        box(f"tread_b{k}", (0.18, 0.5, 0.06), (x, -1.45, 0.06), track_m)
    for k in range(20):
        x = -1.6 + k * 0.22
        box(f"tread_t{k}", (0.19, 0.5, 0.06), (x, -1.45, 0.86 + 0.02 * math.sin(k)), track_m)
    for k in range(8):
        a = k * 0.25
        box(f"tread_off{k}", (0.19, 0.5, 0.06), (-3.3 - k * 0.2, -1.6, 0.06 + 0.05 * math.sin(a)), track_m,
            rot=(0, -0.1 * k, 0))
    # Turret: knocked round toward us, gun drooping to the turf.
    t = slab("turret", [(-1.1, 0), (1.0, 0), (1.3, 0.35), (1.0, 0.75), (-0.9, 0.8), (-1.3, 0.4)], 1.7, -0.85, hull)
    t.location = (-0.2, 0, 1.6)
    t.rotation_euler = (0, math.radians(-3), math.radians(18))
    box("mantlet", (0.35, 0.55, 0.5), (1.25, -0.35, 1.95), scorched, bevel=0.03)
    g = Batch("gun", hull)
    g.rod((1.35, -0.4, 1.95), (3.9, -1.1, 0.35), 0.085, 0.075, segs=12)
    g.build()
    mz = Batch("muzzle", scorched)
    mz.rod((3.75, -1.06, 0.45), (4.05, -1.14, 0.26), 0.13, 0.13, segs=12)
    mz.build()
    # The open hatch and a young apple tree growing out of it.
    cyl("cupola", 0.32, 0.25, (-0.5, -0.1, 2.5), hull)
    box("hatch", (0.6, 0.06, 0.6), (-0.85, 0.15, 2.85), hull, rot=(0, math.radians(-55), 0))
    bark = paint(BARK, grime=BARK_DARK, scale=8, seed=5)
    bs = Batches("sapling")
    tube3d(bs(bark), [Vector((-0.5, -0.1, 2.5)), Vector((-0.45, -0.12, 3.0)), Vector((-0.55, -0.15, 3.5)),
                      Vector((-0.5, -0.15, 3.9))], 0.05, 0.025)
    for tip in ((-0.9, -0.2, 3.7), (-0.15, -0.2, 3.8), (-0.5, -0.2, 4.2)):
        bs(bark).rod((-0.5, -0.15, 3.5), tip, 0.025, 0.012, segs=6)
    rnd = random.Random(6)
    leaves = leaf_mats()
    for c in ((-0.85, -0.3, 3.75), (-0.2, -0.3, 3.85), (-0.5, -0.3, 4.2), (-0.55, -0.3, 3.75)):
        leaf_cluster(bs, *c, 0.24, rnd, leaves, fringe=12, blobs=3)
    apple(bs, (-0.3, -0.55, 3.65), 0.07, rnd, apple_mats(), flat("#4a3a2a"))
    bs.build()
    # Grass grown up round the wheels, a few rivets and weld seams.
    for x in (-2.8, -1.2, 0.4, 1.9, 3.0):
        grass_tuft(x, -1.75, n=9, height=0.5, seed=int(x * 10) + 70, color="#6f6e48")
    for k in range(10):
        C.sphere(f"rivet{k}", 0.025, (-2.6 + k * 0.55, -1.32, 1.45), flat("#3a3832"))


@asset("watchtower", 1000, yaw=10, pitch=6)
def _():
    """A timber lookout tower: four splayed legs braced in X, a sandbagged platform with a
    corrugated roof, a ladder, a dead searchlight and a faded rag of a pennant."""
    wood = timber(1)
    dark = timber(2)
    rnd = random.Random(7)
    H = 5.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            b = Batch(f"leg{sx}{sy}", wood)
            b.rod((sx * 1.3, sy * 1.1, 0), (sx * 0.95, sy * 0.85, H), 0.1, 0.09)
            b.build()
    # X-bracing in two stages on the near and side faces.
    br = Batch("brace", dark)
    for z0, z1 in ((0.3, 2.5), (2.5, 4.7)):
        w0 = 1.3 - (1.3 - 0.95) * z0 / H
        w1 = 1.3 - (1.3 - 0.95) * z1 / H
        d0 = 1.1 - (1.1 - 0.85) * z0 / H
        d1 = 1.1 - (1.1 - 0.85) * z1 / H
        for sy in (-1, 1):
            br.rod((-w0, sy * d0, z0), (w1, sy * d1, z1), 0.05)
            br.rod((w0, sy * d0, z0), (-w1, sy * d1, z1), 0.05)
        for sx in (-1, 1):
            br.rod((sx * w0, -d0, z0), (sx * w1, d1, z1), 0.05)
        br.rod((-w1, -d1, z1), (w1, -d1, z1), 0.06)
    br.build()
    # Platform and its sandbag walls.
    box("floor", (2.4, 2.1, 0.15), (0, 0, H + 0.05), dark)
    mats = sandbag_mats(grey=True)
    bs = Batches("tower_bags")
    for c in range(4):
        x = -1.15 + (0.25 if c % 2 else 0)
        while x < 1.15:
            sandbag(bs, x + 0.25, -1.0, H + 0.2 + c * 0.17, rnd, mats, 0.5, rot_z=rnd.uniform(-0.05, 0.05))
            x += 0.5
    bs.build()
    # Corner posts and the roof of corrugated sheet, tilted, one sheet slipped.
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"roof_post{sx}{sy}", (0.1, 0.1, 1.7), (sx * 1.1, sy * 0.95, H + 0.95), wood)
    tin = paint("#6a6e66", grime="#4f524c", rust=0.5, streaks=0.4, seed=3, rust_color="#7a3f22")
    for k in range(4):
        r = corrugated(f"roof{k}", 0.72, 2.5, -1.08 + k * 0.72, 0, 0, tin, pitch=0.12, amp=0.03)
        r.rotation_euler = (math.radians(-78), 0, 0)
        r.location = (-1.08 + k * 0.72, 1.25, H + 1.75 + (0.04 if k == 2 else 0))
    # Searchlight on its yoke, dead.
    steel = paint(STEEL, rust=0.4, seed=4)
    cyl("lamp", 0.28, 0.4, (0.6, -0.9, H + 1.2), steel, rot=(math.radians(80), 0, math.radians(-20)))
    cyl("lamp_glass", 0.24, 0.04, (0.62, -1.1, H + 1.17), flat("#9aa098", shadow=0.85), rot=(math.radians(80), 0, math.radians(-20)))
    # Ladder up the near face.
    for sx in (-0.25, 0.25):
        box(f"ladder{sx}", (0.07, 0.07, H + 0.3), (-0.4 + sx, -1.45, H / 2), wood, rot=(math.radians(-8), 0, 0))
    for k in range(14):
        z = 0.3 + k * 0.36
        box(f"lrung{k}", (0.55, 0.05, 0.05), (-0.4, -1.45 + (z - H / 2) * math.tan(math.radians(8)), z), dark)
    # A thin pole with a faded rag of a pennant.
    cyl("flagpole", 0.03, 1.6, (1.15, 0.95, H + 2.4), wood, verts=6)
    slab("pennant", [(0, 0), (0.6, -0.08), (0.45, -0.2), (0.62, -0.3), (0, -0.32)], 0.01, 0.95,
         paint("#8a8070", grime="#6a6456", streaks=0.4, seed=5)).location = (1.17, 0, H + 3.15)


@asset("fire_control_bunker", 1000, yaw=8, pitch=6)
def _():
    """Fire Control from outside: a squat poured-concrete pillbox, its long front cut with
    three gun slits (barrels in two, green screen-light leaking from the middle one), an
    earth and turf roof, a mast of aerials, a steel door down a step, sandbags round
    its foot, and stencilled range numbers. Gritty, chipped, rebar showing."""
    conc = paint(BUNKER, grime=BUNKER_DARK, streaks=0.45, scale=0.9, seed=1, rust_color="#5a554c")
    conc_dark = paint(BUNKER_DARK, grime="#55524a", streaks=0.3, scale=1.2, seed=2, rust_color="#4a463f")
    soot = flat("#1a1a18", shadow=0.95)
    # Body: a wide block with chamfered front corners, set into the ground.
    slab("body", [(-4.0, 0), (4.0, 0), (4.0, 2.9), (3.5, 3.2), (-3.5, 3.2), (-4.0, 2.9)], 4.0, -1.6, conc)
    for sx in (-1, 1):
        slab(f"cheek{sx}", [(0, 0), (0.9, 0), (0.9, 2.9), (0, 3.2)] if sx > 0 else [(-0.9, 0), (0, 0), (0, 3.2), (-0.9, 2.9)],
             3.0, -1.4, conc_dark).location = (sx * 4.4, 0, 0)
    # Board-form lines in the concrete.
    for z in (0.7, 1.4, 2.1, 2.8):
        box(f"lift{z}", (8.0, 0.02, 0.025), (0, -1.61, z), flat("#5e5a52", shadow=0.8))
    # Roof slab and turf on it.
    box("roof", (8.6, 4.4, 0.45), (0, 0.4, 3.35), conc_dark, bevel=0.04)
    earth = mud(3)
    for k in range(9):
        C.sphere(f"turf{k}", 0.9, (-3.6 + k * 0.9, 0.5, 3.6), earth, scale=(1.1, 2.2, 0.35))
    turf = paint("#5f6440", grime="#4c5034", scale=3, seed=14)
    for k in range(10):
        C.sphere(f"sod{k}", 0.55, (-3.9 + k * 0.85, -1.05, 3.68), turf, scale=(1.2, 0.8, 0.35))
    for k in range(14):
        grass_tuft(-3.9 + k * 0.6, -1.5, z=3.55, n=9, height=0.7, seed=80 + k, color=("#6e6c46", "#7f7a4c")[k % 2])
    # Three gun slits: deep dark recesses with sloped sills; two barrels, one green glow.
    for k, x in enumerate((-2.4, 0.0, 2.4)):
        box(f"slit{k}", (1.6, 0.3, 0.46), (x, -1.62, 2.0), soot)
        slab(f"sill{k}", [(-0.95, 0), (0.95, 0), (0.75, 0.18), (-0.75, 0.18)], 0.4, -1.95, conc_dark).location = (x, 0, 1.62)
        slab(f"hood{k}", [(-0.95, 0.18), (0.95, 0.18), (0.75, 0), (-0.75, 0)], 0.45, -2.0, conc_dark).location = (x, 0, 2.2)
        if k == 1:
            box("slit_glow", (1.2, 0.05, 0.2), (x, -1.75, 2.0), glow(CRT, 1.6))
            for j in range(4):
                box(f"scan{j}", (1.2, 0.02, 0.012), (x, -1.78, 1.92 + j * 0.05), flat("#204a2a", shadow=0.9))
        else:
            side = -1 if x < 0 else 1
            gb = Batch(f"barrel{k}", paint(STEEL, rust=0.3, seed=4 + k))
            tip = (x + side * 0.9, -3.1, 1.95)
            gb.rod((x, -1.6, 2.02), tip, 0.1, 0.09, segs=12)
            gb.build()
            bb = Batch(f"brake{k}", paint("#45474a", rust=0.3, seed=6 + k))
            bb.rod((x + side * 0.8, -2.95, 1.96), (x + side * 0.95, -3.25, 1.95), 0.15, 0.15, segs=12)
            bb.build()
    # Chipped corners showing rebar.
    for x, z in ((-3.9, 2.6), (3.8, 0.7)):
        box(f"chip{x}", (0.5, 0.05, 0.35), (x, -1.63, z), flat("#5a564e", shadow=0.85), rot=(0, 0.3, 0))
        for j in range(3):
            cyl(f"rebar{x}{j}", 0.015, 0.45, (x - 0.15 + j * 0.12, -1.66, z), paint(RUST, seed=8 + j), rot=(0, 0.2 * (j - 1), 0), verts=5)
    # Stencilled range numbers: blocky dark bars standing for digits (nothing readable).
    ink = flat("#2e2c28", shadow=0.85)
    for k, x in enumerate((-3.4, -3.15, -2.9)):
        box(f"num{k}", (0.12, 0.02, 0.3), (x, -1.63, 0.8), ink)
        box(f"numb{k}", (0.12, 0.02, 0.05), (x, -1.63, 0.97 - 0.17 * (k % 2)), ink)
    hazard_band(1.0, 3.6, 0.05, 0.3, -1.63, stripe=0.25)
    # Steel door at the right, down a step, a red lamp over it.
    door = paint("#4f5654", grime="#3a403e", rust=0.5, streaks=0.4, seed=10, rust_color="#7a3f22")
    box("door_frame", (1.1, 0.1, 2.0), (3.15, -1.63, 1.0), conc_dark)
    box("door", (0.9, 0.08, 1.85), (3.15, -1.68, 0.93), door)
    for z in (0.45, 1.45):
        box(f"hinge{z}", (0.1, 0.05, 0.12), (2.72, -1.73, z), flat("#2a2a28"))
    cyl("wheel", 0.15, 0.04, (3.3, -1.74, 1.05), paint(RUST_LIGHT, rust=0.4, seed=11), rot=(math.radians(90), 0, 0), verts=16)
    C.sphere("alarm", 0.1, (3.15, -1.7, 2.18), glow(ALERT, 1.4), scale=(1, 0.6, 0.8))
    C.torus("alarm_cage", 0.11, 0.012, (3.15, -1.72, 2.18), flat("#2a2826"), rot=(math.radians(90), 0, 0))
    # Aerial mast on the roof, guyed with wire.
    steel = paint(STEEL, rust=0.4, seed=12)
    cyl("mast", 0.05, 3.4, (-2.6, 0.8, 5.2), steel, verts=8)
    for k in range(3):
        box(f"aerial{k}", (0.9 - k * 0.2, 0.03, 0.03), (-2.6, 0.8, 5.6 + k * 0.5), steel)
    cyl("whip", 0.015, 2.2, (1.5, 1.0, 4.6), steel, rot=(0, math.radians(8), 0), verts=5)
    box("periscope", (0.15, 0.15, 0.6), (0.9, 0.0, 3.85), steel)
    box("periscope_head", (0.18, 0.28, 0.16), (0.9, -0.05, 4.18), steel)
    # Sandbags along the foot of the front, broken at the door.
    mats = sandbag_mats(grey=True)
    rnd = random.Random(13)
    bs = Batches("bunker_bags")
    sandbag_wall(bs, -4.6, 2.3, 3, -2.1, 0.0, rnd, mats, bag=0.6, slump=0.03)
    bs.build()
    for xs, L in ((-3.0, 1.6), (-1.1, 1.3), (1.3, 1.9), (3.6, 1.2)):
        rust_streak(xs, -1.62, 3.0, L, width=0.12, color="#5a5246")


# --- flat ---------------------------------------------------------------------------------

@asset("crater", 800, **flat_kw(800, 3.6))
def _():
    """A shell crater from above: a ragged lip of thrown earth, lighter where it caught the
    sun, darker churned mud inside, a puddle of grey water at the bottom, clods and a
    twisted shell fragment scattered round."""
    rnd = random.Random(21)

    def ragged(r, wob, n=36, seed=0):
        rr = random.Random(seed)
        out = []
        for k in range(n):
            a = k * math.tau / n
            out.append((math.cos(a) * r * (1 + rr.uniform(-wob, wob)), math.sin(a) * r * (1 + rr.uniform(-wob, wob)) * 0.92))
        return out

    def disc(name, pts, z, mat):
        m = bpy.data.meshes.new(name)
        m.from_pydata([(x, y, z) for x, y in pts], [], [list(range(len(pts)))])
        o = bpy.data.objects.new(name, m)
        bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(mat)
        return o

    disc("spray", ragged(1.75, 0.16, 40, 1), 0.0, paint("#6a5e4a", grime="#584e3e", scale=3, seed=1))
    disc("lip", ragged(1.4, 0.1, 36, 2), 0.02, paint("#7a6c54", grime="#665a46", scale=4, seed=2))
    disc("bowl", ragged(1.05, 0.08, 30, 3), 0.04, paint(MUD, grime=MUD_DARK, scale=4, seed=3))
    disc("deep", ragged(0.7, 0.1, 24, 4), 0.06, paint(MUD_DARK, grime="#2e2922", scale=5, seed=4))
    disc("water", ragged(0.42, 0.15, 20, 5), 0.08, paint("#5c6462", grime="#4a524f", scale=6, seed=5))
    box("glint", (0.35, 0.03, 0.01), (-0.08, 0.1, 0.09), flat("#9aa4a2", shadow=0.9), rot=(0, 0, 0.3))
    # Clods on the lip, lit tops.
    clods = [paint("#7e705a", grime="#5e5444", scale=8, seed=6), paint("#5e5444", scale=8, seed=7)]
    bs = Batches("clods")
    for k in range(34):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(1.1, 1.8)
        bs(rnd.choice(clods)).ico((math.cos(a) * r, math.sin(a) * r * 0.92, 0.05), rnd.uniform(0.05, 0.12),
                                  scale=(1.3, 1.0, 0.5), rot=(0, 0, a), subdiv=1)
    # Broken grass round the outside.
    for k in range(20):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(1.55, 1.85)
        x, y = math.cos(a) * r, math.sin(a) * r * 0.92
        for j in range(4):
            bs(flat("#6f6c46", shadow=0.7), smooth=False).rod((x, y, 0.01), (x + math.cos(a) * 0.12 + rnd.uniform(-0.04, 0.04),
                                                                y + math.sin(a) * 0.12 + rnd.uniform(-0.04, 0.04), 0.02), 0.012, 0.0, segs=3)
    bs.build()
    # A twisted shell fragment.
    slab("shard", [(0, 0), (0.25, 0.05), (0.3, 0.12), (0.1, 0.1)], 0.02, 0, paint(STEEL, rust=0.6, seed=8)).rotation_euler = \
        (math.radians(90), 0, 0.8)
    bpy.data.objects["shard"].location = (0.9, -0.95, 0.07)


# --- the bunker inside --------------------------------------------------------------------

@asset("bunker_back_wall", 900, yaw=0, pitch=0, crop_x_m=BUNKER_TILE)
def _():
    """Fire Control's inside back wall, 4.0 m to fit the `bunker` ceiling: poured concrete
    in board-form lifts between squat buttresses, a run of conduit and a cable tray under
    the ceiling, and per 8 m a bank of green CRT screens, a plotting board of the front
    (two trench lines, a hatched no-man's land and red target pins), a caged red alert
    lamp and a stencilled bay mark. Tiles every 8 m."""
    def bay(dx):
        conc = paint(BUNKER, grime=BUNKER_DARK, streaks=0.4, scale=1.0, seed=1, rust_color="#5a554c")
        conc_d = paint(BUNKER_DARK, grime="#55524a", streaks=0.3, scale=1.2, seed=2, rust_color="#4a463f")
        steel = paint(STEEL, grime="#4a4d48", rust=0.35, seed=3)
        dark = flat("#1c1e1c", shadow=0.95)
        box(f"wall{dx}", (8.0, 0.4, BUNKER_CEILING), (dx, 0.2, BUNKER_CEILING / 2), conc)
        for z in (0.8, 1.6, 2.4, 3.2):
            box(f"lift{dx}{z}", (8.0, 0.02, 0.025), (dx, -0.01, z), flat("#5e5a52", shadow=0.8))
        box(f"skirt{dx}", (8.0, 0.2, 0.3), (dx, -0.08, 0.15), conc_d)
        for x in (-4.0, 0.0):
            slab(f"butt{dx}{x}", [(-0.35, 0), (0.35, 0), (0.3, BUNKER_CEILING), (-0.3, BUNKER_CEILING)], 0.45, -0.45,
                 conc_d).location = (dx + x, 0, 0)
        # Conduit and cable tray along the top.
        cyl(f"conduit{dx}", 0.06, 8.0, (dx, -0.15, 3.65), steel, rot=(0, math.radians(90), 0), verts=10)
        box(f"tray{dx}", (8.0, 0.3, 0.05), (dx, -0.25, 3.4), steel)
        for k in range(4):
            cyl(f"cable{dx}{k}", 0.025, 8.0, (dx, -0.15 - k * 0.05, 3.45), flat(("#2a2826", "#3a3a32", "#5a3a2a", "#2a3a2a")[k]),
                rot=(0, math.radians(90), 0), verts=6)
        for k in range(4):
            box(f"clamp{dx}{k}", (0.06, 0.3, 0.3), (dx - 3.0 + k * 2.0, -0.2, 3.55), steel)
        # The CRT bank: a steel cabinet set in the wall, six green screens, dials below.
        cx = dx - 2.0
        box(f"bank{dx}", (2.8, 0.3, 1.7), (cx, -0.12, 1.95), paint("#4a524c", grime="#3a403b", rust=0.25, seed=4))
        for r in range(2):
            for c in range(3):
                x = cx - 0.9 + c * 0.9
                z = 2.35 - r * 0.72
                box(f"bezel{dx}{r}{c}", (0.78, 0.05, 0.6), (x, -0.29, z), dark)
                box(f"crt{dx}{r}{c}", (0.64, 0.05, 0.46), (x, -0.31, z), glow(CRT if (r + c) % 3 else "#b8f2a0", 1.5))
                # Phosphor traces: a grid, a sweep or a waveform drawn dim on each screen.
                tr = flat(CRT_DIM, shadow=0.95)
                kind = (r * 3 + c) % 3
                if kind == 0:
                    for j in range(3):
                        box(f"grid{dx}{r}{c}{j}", (0.6, 0.01, 0.008), (x, -0.34, z - 0.15 + j * 0.15), tr)
                        box(f"gridv{dx}{r}{c}{j}", (0.008, 0.01, 0.42), (x - 0.2 + j * 0.2, -0.34, z), tr)
                    box(f"blip{dx}{r}{c}", (0.05, 0.01, 0.05), (x + 0.12, -0.345, z + 0.08), flat("#e8ffe0", shadow=1.0))
                elif kind == 1:
                    for j in range(12):
                        t = j / 11
                        box(f"wave{dx}{r}{c}{j}", (0.06, 0.01, 0.012), (x - 0.27 + t * 0.54, -0.34, z + 0.12 * math.sin(t * 9)), tr,
                            rot=(0, -math.cos(t * 9) * 0.9, 0))
                else:
                    for j in range(5):
                        box(f"line{dx}{r}{c}{j}", (0.2 + 0.08 * (j % 3), 0.01, 0.02), (x - 0.15 + 0.04 * (j % 2), -0.34, z + 0.16 - j * 0.08), tr)
        for k in range(8):
            cyl(f"dial{dx}{k}", 0.05, 0.04, (cx - 1.1 + k * 0.31, -0.29, 1.25), paint("#d8ccb0", seed=5 + k % 2),
                rot=(math.radians(90), 0, 0), verts=12)
            box(f"needle{dx}{k}", (0.006, 0.01, 0.045), (cx - 1.1 + k * 0.31, -0.32, 1.27), dark, rot=(0, 0.6 - k * 0.2, 0))
        for k in range(5):
            C.sphere(f"lamp{dx}{k}", 0.025, (cx - 0.6 + k * 0.3, -0.29, 1.15 - 0.05), glow(("#ffb060", CRT, ALERT)[k % 3], 1.5))
        # The plotting board of the front.
        px = dx + 1.6
        box(f"board{dx}", (2.2, 0.05, 1.4), (px, -0.05, 2.1), paint("#c8c0a4", grime="#a89f86", scale=4, seed=6))
        box(f"board_frame{dx}", (2.32, 0.04, 1.52), (px, -0.03, 2.1), paint("#5a4a38", seed=7))
        ink = flat("#4a5a4a", shadow=0.85)
        red = flat("#b8382a", shadow=0.85)
        blue = flat("#3a5a7a", shadow=0.85)
        for j in range(5):
            box(f"bgrid{dx}{j}", (2.1, 0.01, 0.006), (px, -0.085, 1.5 + j * 0.3), flat("#9a947e", shadow=0.85))
            box(f"bgridv{dx}{j}", (0.006, 0.01, 1.3), (px - 0.9 + j * 0.45, -0.085, 2.1), flat("#9a947e", shadow=0.85))
        for j in range(14):                       # the two trench lines, zigzagging
            t = j / 13
            for line, (zz, mat) in enumerate(((2.55, blue), (1.65, ink))):
                box(f"trench{dx}{line}{j}", (0.16, 0.01, 0.025), (px - 1.0 + t * 2.0, -0.09, zz + 0.05 * ((j % 2) * 2 - 1)), mat,
                    rot=(0, 0.5 * ((j % 2) * 2 - 1), 0))
        for j in range(10):                       # no-man's land hatching
            box(f"hatch{dx}{j}", (0.2, 0.01, 0.01), (px - 0.9 + j * 0.2, -0.09, 2.1), flat("#8a6a5a", shadow=0.85), rot=(0, 0.7, 0))
        for k, (ox, oz) in enumerate(((-0.6, 2.2), (-0.1, 1.95), (0.35, 2.25), (0.7, 2.0))):
            C.sphere(f"pin{dx}{k}", 0.035, (px + ox, -0.11, oz), red)
            box(f"pin_ring{dx}{k}", (0.1, 0.01, 0.1), (px + ox, -0.09, oz), flat("#c88a6a", shadow=0.85), rot=(0, 0.785, 0))
        # Caged red alert lamp over the bay, and a stencilled bay mark.
        ax = dx + 0.0
        cyl(f"alert_base{dx}", 0.12, 0.08, (ax, -0.05, 3.05), steel, rot=(math.radians(90), 0, 0))
        C.sphere(f"alert{dx}", 0.12, (ax, -0.16, 3.05), glow(ALERT, 1.5), scale=(1, 0.8, 1.15))
        for j in range(3):
            C.torus(f"alert_cage{dx}{j}", 0.14, 0.01, (ax, -0.16, 3.05), dark, rot=(0, j * math.pi / 3, math.radians(90)))
        box(f"bay_plate{dx}", (0.5, 0.02, 0.6), (dx + 3.4, -0.02, 1.5), flat("#c9a23a", shadow=0.75))
        box(f"bay_bar{dx}", (0.08, 0.02, 0.42), (dx + 3.4, -0.035, 1.5), flat("#1b1a18", shadow=0.8))
        hazard_band(dx - 4.0, dx + 4.0, 0.3, 0.45, -0.03, stripe=0.3)
        for xs, L in ((-3.3, 1.6), (0.6, 1.2), (3.0, 2.0)):
            rust_streak(dx + xs, -0.02, 3.3, L, width=0.12, color="#5a5246")
    periodic(bay, BUNKER_TILE)
    clip_x(-5.0, 5.0)


# --- far layer ---------------------------------------------------------------------------

@asset("front_far", 640, yaw=0, pitch=0)
def _():
    """Far layer for the trenches: a flat, blasted horizon of shattered tree stumps, a far
    watchtower and the other line's parapet, with grey smoke climbing.
    Low contrast, cool grey, to sit back in the overcast."""
    rnd = random.Random(31)
    W = 44.0
    ground = paint("#6a665a", grime="#5c584e", scale=0.5, seed=1)
    pts = [(-W / 2, -0.4)] + [(-W / 2 + W * i / 60, 0.8 + 0.35 * math.sin(i * 0.7) + rnd.uniform(-0.1, 0.1))
                              for i in range(61)] + [(W / 2, -0.4)]
    slab("land", pts, 0.2, 0.0, ground)
    stump = paint("#4f4a42", grime="#3e3a34", scale=2, seed=2)
    bs = Batches("far")
    for k in range(26):
        x = -W / 2 + rnd.uniform(0, W)
        h = rnd.uniform(0.8, 3.2)
        b = rnd.uniform(0.6, 1.0)
        bs(stump).rod((x, -0.2, 0.6), (x + rnd.uniform(-0.2, 0.2), -0.2, 0.6 + h), 0.12, 0.05, segs=6)
        if h > 2.0:
            for j in range(rnd.randint(1, 2)):
                s = rnd.choice((-1, 1))
                z = 0.6 + h * rnd.uniform(0.5, 0.85)
                bs(stump).rod((x, -0.2, z), (x + s * rnd.uniform(0.4, 0.9), -0.2, z + rnd.uniform(0.2, 0.6)), 0.05, 0.02, segs=5)
    # The other line's parapet: a long low hump of grey bags.
    mats = sandbag_mats(grey=True)
    for k in range(70):
        x = -W / 2 + k * W / 70
        sandbag(bs, x, 0.4, 1.15 + 0.15 * math.sin(k * 0.3), rnd, mats, 0.8)
    # Smoke: tall soft columns of stacked grey puffs, leaning with the wind.
    smoke = [paint("#8a8884", grime="#7a7874", scale=0.6, seed=5, shadow=0.75),
             paint("#9a9690", grime="#8a8680", scale=0.6, seed=6, shadow=0.75)]
    for cx, n in ((-12.0, 8), (14.0, 6)):
        for j in range(n):
            r = 0.35 + j * 0.09
            px, pz = cx + j * j * 0.09, 1.2 + j * 0.62
            for k in range(3):                     # lumpy puffs, not a smooth column
                bs(rnd.choice(smoke)).ico((px + rnd.uniform(-1, 1) * r * 0.7, 1.0 + k * 0.05, pz + rnd.uniform(-0.4, 0.5) * r),
                                          r * rnd.uniform(0.55, 0.85), scale=(1.2, 0.4, 1.0), subdiv=2)
    bs.build()
    # A far watchtower.
    wood = flat("#4f4a42", shadow=0.7)
    for sx in (-1, 1):
        cyl(f"tw_leg{sx}", 0.06, 4.0, (8.0 + sx * 0.6, 0.2, 2.6), wood, rot=(0, sx * math.radians(-5), 0), verts=6)
    box("tw_box", (1.6, 1.0, 0.8), (8.0, 0.2, 4.9), wood)
    box("tw_roof", (1.9, 1.2, 0.1), (8.0, 0.2, 5.5), flat("#5a5a54", shadow=0.7), rot=(0, 0.08, 0))
