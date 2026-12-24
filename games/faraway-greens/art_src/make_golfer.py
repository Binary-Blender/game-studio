"""The golfer: a MakeHuman character (the MPFB add-on and its CC0 clothes), posed by maths.

  blender --background --disable-autoexec --python art_src/make_golfer.py -- <asset folder> [preview.png]

The folder holds the unpacked CC0 packs named in docs/credits.md. Writes assets/models/golfer.glb:
one skinned body, four clubs skinned to a `club` bone, and one long action holding three swings,
61 frames each: drive, iron, putt. In each, frame 0 is the address, 20 the top of the backswing,
40 the ball, 60 the finish (game/golfer.gd steps through them with the swing bar).

Metres, Blender axes: the golfer faces -Y, and the target is to their left, +X. The ball is at
the origin once exported.
"""

import glob
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

ARGS = sys.argv[sys.argv.index("--") + 1:]
PACKS = ARGS[0]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "models", "golfer.glb")
UP = Vector((0, 0, 1))
CLOTHES = {   # part: file
    "shirt": "shirts01/clothes/namuhekam_male_polo_shirt", "trousers": "pants01/clothes/toigo_wool_pants",
    "shoes": "makehuman_system_assets/clothes/shoes05", "cap": "hats01/clothes/toigo_maga_hat",
    "hair": "makehuman_system_assets/hair/short04", "glove": "gloves01/clothes/toigo_gloves_short",
    "eyes": "makehuman_system_assets/eyes/low-poly", "brows": "makehuman_system_assets/eyebrows/eyebrow001",
}
# Length of the club, its angle to the ground, how far the plane of the swing lies back, half the
# stance, the lean of the back, and where the ball is along the stance.
STYLES = {
    "drive": {"long": 1.08, "lie": 47, "plane": 47, "stance": 0.27, "lean": 25, "ball": 0.13},
    "iron": {"long": 0.93, "lie": 57, "plane": 55, "stance": 0.21, "lean": 29, "ball": 0.02},
    "putt": {"long": 0.86, "lie": 69, "plane": 74, "stance": 0.16, "lean": 34, "ball": 0.05},
}
# At each moment: arms round, wrists cocked, hips, chest (degrees, back is minus for the body),
# change of lean, tilt from the target, hips towards it, arm length, eyes to the target, heel up.
FULL = [
    (0.00, 0, 0, 0, 0, 0, -4, 0.0, 1.0, 0, 0),
    (0.20, 22, 5, -6, -20, 0, -3, -0.01, 1.0, 0, 0),
    (0.50, 68, 42, -22, -54, 0, 0, -0.03, 1.0, 0, 0),
    (0.75, 100, 74, -35, -78, -1, 3, -0.035, 1.0, 0, 0),
    (1.00, 124, 90, -42, -93, -1, 4, -0.03, 0.97, 0, 0),
    (1.25, 110, 98, -20, -78, 0, 0, 0.0, 0.98, 0, 0),
    (1.55, 68, 94, 8, -42, 1, -6, 0.04, 1.0, 0, 0.05),
    (1.80, 28, 58, 28, -8, 1, -10, 0.06, 1.0, 0, 0.15),
    (2.00, 0, 0, 42, 14, 0, -12, 0.07, 1.0, 0, 0.25),
    (2.15, -30, -10, 52, 32, -2, -13, 0.08, 1.0, 0.05, 0.4),
    (2.40, -80, -50, 68, 62, -7, -13, 0.095, 0.97, 0.35, 0.65),
    (2.70, -122, -95, 84, 92, -15, -10, 0.11, 0.82, 0.8, 0.9),
    (3.00, -146, -122, 92, 110, -20, -7, 0.12, 0.64, 1.0, 1.0),
]
PUTT = [
    (0.0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0), (0.5, 15, 0, 0, -5, 0, 0, 0, 1, 0, 0), (1.0, 28, 2, 0, -9, 0, 0, 0, 1, 0, 0),
    (1.5, 15, 1, 0, -5, 0, 0, 0, 1, 0, 0), (2.0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0), (2.5, -20, 0, 0, 7, 0, 0, 0, 1, 0.1, 0),
    (3.0, -30, 0, 3, 11, 0, 0, 0, 1, 0.7, 0),
]


def table(rows, u):
    """The row at `u`, by a smooth curve that never overshoots a key (monotone cubic)."""
    n = len(rows)
    i = max(0, min(n - 2, next((k for k in range(n - 1) if u <= rows[k + 1][0]), n - 2)))
    h = rows[i + 1][0] - rows[i][0]
    t = (u - rows[i][0]) / h
    out = []
    for c in range(1, len(rows[0])):
        def slope(k):
            return (rows[k + 1][c] - rows[k][c]) / (rows[k + 1][0] - rows[k][0])

        def tangent(k):
            if k == 0 or k == n - 1:
                return 0.0
            a, b = slope(k - 1), slope(k)
            return 0.0 if a * b <= 0 else 2 * a * b / (a + b)
        a, b = rows[i][c], rows[i + 1][c]
        out.append((2 * t ** 3 - 3 * t * t + 1) * a + (t ** 3 - 2 * t * t + t) * h * tangent(i) + (3 * t * t - 2 * t ** 3) * b + (t ** 3 - t * t) * h * tangent(i + 1))
    return out


def rot(axis, degrees):
    return Matrix.Rotation(math.radians(degrees), 3, axis)


def frame(a, b):
    """Axes from a direction and a second one to lean towards."""
    x = a.normalized()
    z = x.cross(b).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def about(r, pivot, to):
    """Turn by r about a rest point, and put that point somewhere."""
    return Matrix.Translation(to) @ r.to_4x4() @ Matrix.Translation(-pivot)


# --- the character ------------------------------------------------------------------------------

def person():
    look = TargetService.get_default_macro_info_dict()
    look.update({"gender": 1.0, "age": 0.52, "muscle": 0.66, "weight": 0.48, "proportions": 0.75, "height": 0.62,
                 "race": {"asian": 0.1, "caucasian": 0.65, "african": 0.25}})
    body = HumanService.create_human(macro_detail_dict=look)
    rig = HumanService.add_builtin_rig(body, "game_engine")
    parts = {"skin": body}
    for name, folder in CLOTHES.items():
        path = glob.glob(os.path.join(PACKS, folder, "*.mhclo"))[0]
        parts[name] = HumanService.add_mhclo_asset(path, body, asset_type="Clothes", subdiv_levels=0)
    # MakeHuman's shape sliders are shape keys: settle them.
    bpy.context.view_layer.objects.active = body
    if body.data.shape_keys:
        body.shape_key_add(name="all", from_mix=True)
        for k in list(body.data.shape_keys.key_blocks)[:-1]:
            body.shape_key_remove(k)
        body.shape_key_remove(body.data.shape_keys.key_blocks[0])
    return rig, parts


def groups_of(obj, v):
    return {obj.vertex_groups[g.group].name: g.weight for g in v.groups}


def drop(obj, test):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    gone = {v.index for v in obj.data.vertices if test(v, groups_of(obj, v))}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.index in gone for v in f.verts)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def tuck(parts):
    """The shirt goes into the trousers, under a belt."""
    trousers, shirt = parts["trousers"], parts["shirt"]
    hem = min(v.co.z for v in shirt.data.vertices)
    top = min(max(v.co.z for v in trousers.data.vertices), hem + 0.17) - 0.012
    print("TUCK hem", round(hem, 3), "waist", round(top, 3), "trousers to", round(max(v.co.z for v in trousers.data.vertices), 3))
    bm = bmesh.new()
    bm.from_mesh(trousers.data)
    everything = lambda: bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=everything(), plane_co=(0, 0, top), plane_no=(0, 0, 1), clear_outer=True)
    bmesh.ops.bisect_plane(bm, geom=everything(), plane_co=(0, 0, top - 0.042), plane_no=(0, 0, 1))
    bm.normal_update()
    bm.to_mesh(trousers.data)
    # The belt is the trousers' own top edge, standing a little proud of them.
    belt = trousers.copy()
    belt.data = trousers.data.copy()
    bpy.context.scene.collection.objects.link(belt)
    band = [f for f in bm.faces if f.calc_center_median().z < top - 0.042]
    bmesh.ops.delete(bm, geom=band, context="FACES")
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0004)
    bm.normal_update()
    for v in bm.verts:
        flat = Vector((v.normal.x, v.normal.y, 0)).normalized()
        v.co += flat * 0.009
    bm.to_mesh(belt.data)
    bm.free()
    parts["belt"] = belt
    middle = Vector((0, sum(v.co.y for v in belt.data.vertices) / len(belt.data.vertices), 0))
    drop(shirt, lambda v, g: v.co.z < top - 0.05)
    # Just above the belt the shirt blouses out; behind it, it's drawn in.
    for v in shirt.data.vertices:
        if v.co.z < top + 0.09:
            inward = min(1.0, max(0.0, (top + 0.022 - v.co.z) / 0.05))
            t = (v.co.z - top) / 0.09
            puff = 0.0 if t < 0 else 0.012 * math.sin(t * math.pi)
            out = Vector((v.co.x, v.co.y - middle.y, 0))
            v.co += out.normalized() * (puff - 0.028 * inward)


def tidy(rig, parts):
    body = parts["skin"]
    under = ("pelvis", "spine_01", "spine_02", "thigh_l", "thigh_r", "calf_l", "calf_r")
    helpers = [g.name for g in body.vertex_groups if g.name.startswith(("helper", "joint", "Helper", "Joint"))]
    bones = {b.name for b in rig.data.bones}
    chin = rig.data.bones["neck_01"].head_local.z - 0.05

    def hidden(v, g):
        if "body" in g and g["body"] < 0.5 or "body" not in g and any(h in g for h in helpers):
            return True
        w = {k: x for k, x in g.items() if k in bones}
        main = max(w, key=w.get) if w else ""
        if main in under or g.get("Delete.shoes05", 0) > 0.5 or main.startswith(("foot", "ball")):
            return True
        if v.co.x > 0 and g.get("Delete.toigo_gloves_short", 0) > 0.5:
            return True
        # Under the shirt, short of the collar and the sleeve's edge.
        return main in ("spine_03", "clavicle_l", "clavicle_r") and v.co.z < chin - 0.06
    for m in list(body.modifiers):
        if m.type == "MASK":
            body.modifiers.remove(m)
    drop(body, hidden)
    drop(parts["glove"], lambda v, g: v.co.x < 0)         # a golfer wears one, on the leading hand
    brim = min(v.co.z for v in parts["cap"].data.vertices)
    top = max(v.co.z for v in parts["cap"].data.vertices)
    drop(parts["hair"], lambda v, g: v.co.z > brim + (top - brim) * 0.42)
    mid = sum((v.co for v in parts["cap"].data.vertices), Vector()) / len(parts["cap"].data.vertices)
    for v in parts["cap"].data.vertices:                  # room for the head
        v.co = mid + (v.co - mid) * 1.03
    tuck(parts)
    drop(parts["shoes"], lambda v, g: v.co.z > 0.12)       # their tongues poke through the trousers
    less = parts["cap"].modifiers.new("less", "DECIMATE")
    less.ratio = 0.8
    bpy.context.view_layer.objects.active = parts["cap"]
    bpy.ops.object.modifier_move_to_index(modifier="less", index=0)
    bpy.ops.object.modifier_apply(modifier="less")
    for name, obj in parts.items():
        bm = bmesh.new()                                  # the creases need tangents, and those triangles
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.materials.clear()
        obj.data.materials.append(bpy.data.materials.new(name))
        for p in obj.data.polygons:
            p.material_index = 0
            p.use_smooth = True
        for m in list(obj.modifiers):
            if m.type != "ARMATURE":
                obj.modifiers.remove(m)
        keep = obj.data.uv_layers.active.name if obj.data.uv_layers.active else None
        for uv in [u.name for u in obj.data.uv_layers]:
            if uv != keep:
                obj.data.uv_layers.remove(obj.data.uv_layers[uv])
        if keep:
            obj.data.uv_layers[0].name = "UVMap"
        for g in [g for g in obj.vertex_groups if g.name not in bones]:
            obj.vertex_groups.remove(g)
        print("PART", name, sum(len(p.vertices) - 2 for p in obj.data.polygons))


# --- clubs --------------------------------------------------------------------------------------

def add_club(rig, name, style, long):
    """Butt at the origin, shaft down -Z, facing +X, toe towards -Y; the sole flat at the lie."""
    lie = math.radians(STYLES[style]["lie"])
    up, toe = Vector((0, -math.cos(lie), math.sin(lie))), Vector((0, -math.sin(lie), -math.cos(lie)))
    foot = Vector((0, 0, -long))
    local = Matrix((Vector((1, 0, 0)), toe, up)).transposed()          # x face, y toe, z up
    bm = bmesh.new()

    def paint(faces, i):
        for f in faces:
            f.material_index = i
            f.smooth = True

    def rod(a, b, r0, r1, i, sides=10):
        before = set(bm.faces)
        d = b - a
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r0, radius2=r1, depth=d.length,
                              matrix=Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
        paint(set(bm.faces) - before, i)

    def blob(size, at, i, shape=None):
        before = set(bm.faces)
        made = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)["verts"]
        for v in made:
            p = v.co.copy()
            if shape:
                p = shape(p)
            v.co = foot + local @ (Vector((p.x * size[0], p.y * size[1], p.z * size[2])) + Vector(at))
        paint(set(bm.faces) - before, i)

    def boxy(k):
        def f(p):
            m = max((abs(p.x) ** k + abs(p.y) ** k + abs(p.z) ** k) ** (1 / k), 1e-6)
            return p / m
        return f
    rod(Vector((0, 0, 0.012)), Vector((0, 0, -0.27)), 0.0165, 0.012, 0)     # grip
    rod(Vector((0, 0, -0.27)), foot, 0.0075, 0.0055, 1, 8)
    # The heads are generous, for a ball this size.
    if name == "driver":
        blob((0.075, 0.085, 0.045), (-0.045, 0.045, 0.045), 2, lambda p: Vector((min(p.x, 0.62), p.y, max(p.z, -0.75))))
        blob((0.006, 0.07, 0.034), (0.002, 0.045, 0.046), 1, boxy(4))
    elif name == "putter":
        blob((0.022, 0.085, 0.02), (-0.018, 0.035, 0.024), 1, boxy(8))
        blob((0.03, 0.03, 0.012), (-0.05, 0.035, 0.016), 2, boxy(6))
    else:
        loft = 0.35 if name == "iron" else 0.6

        def blade(p):
            q = boxy(6)(p)
            z = q.z * (0.75 + 0.25 * q.y)                                   # taller at the toe
            return Vector((q.x * (0.35 if z > 0 else 1.0) - z * loft * 3.2, q.y, z))
        blob((0.011, 0.062, 0.04), (-0.012, 0.05, 0.042), 1, blade)
        rod(foot + Vector((0, 0, 0.07)), foot + local @ Vector((-0.006, 0.0, 0.03)), 0.008, 0.009, 1, 10)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in ("grip", "steel", "paint"):
        mesh.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    mesh.uv_layers.new(name="UVMap")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.vertex_groups.new(name="club").add(range(len(mesh.vertices)), 1.0, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig
    return obj


# --- the swing ----------------------------------------------------------------------------------

class Poser:
    """Works out where every bone goes, as a turn-and-move from its rest place (`d`)."""

    def __init__(self, rig):
        self.rig = rig
        self.rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
        self.head = {b.name: b.head_local.copy() for b in rig.data.bones}
        self.tail = {b.name: b.tail_local.copy() for b in rig.data.bones}
        self.order = [b.name for b in rig.data.bones]
        self.hand = {}
        for s in "lr":
            wrist = self.head["hand_" + s]
            f = (self.head["middle_01_" + s] - wrist).normalized()
            k = (self.head["index_01_" + s] - self.head["pinky_01_" + s]).normalized()
            p = f.cross(k).normalized()
            if (self.tail["middle_03_" + s] - self.head["middle_01_" + s]).dot(p) < 0:
                p = -p                                             # fingers curl towards the palm
            self.hand[s] = (f, p, (self.head["middle_01_" + s] - wrist).length)

    def reach(self, a, b, c):
        h = self.head
        return (h[b] - h[a]).length + (h[c] - h[b]).length

    def limb(self, d, names, base, end, pole):
        """Two bones from a base to an end, bending towards `pole`."""
        a, b, c = names
        r1, r2 = self.head[b] - self.head[a], self.head[c] - self.head[b]
        l1, l2 = r1.length, r2.length
        line = end - base
        far = min(max(line.length, 0.05), (l1 + l2) * 0.9995)
        way = line.normalized()
        side = (pole - way * pole.dot(way)).normalized()
        cos_ = (l1 * l1 + far * far - l2 * l2) / (2 * l1 * far)
        joint = base + way * l1 * cos_ + side * l1 * math.sqrt(max(0.0, 1 - cos_ * cos_))
        stop = base + way * far
        n_rest = r1.cross(r2).normalized()
        n_pose = (joint - base).cross(stop - joint).normalized()
        for name, rest, at, to in ((a, r1, base, joint), (b, r2, joint, stop)):
            turn = frame(to - at, n_pose) @ frame(rest, n_rest).inverted()
            d[name] = about(turn, self.head[name], at)
        return stop

    def pose(self, style, u):
        st = STYLES[style]
        theta, cock, hips, chest, lean, tilt, shift, arm, gaze, heel = table(PUTT if style == "putt" else FULL, u)
        h, d = self.head, {"Root": Matrix.Identity(4)}
        crouch = 0.045 if style != "putt" else 0.03

        def trunk(lean_, tilt_, hips_, chest_, shift_, rise):
            out = {}
            bend = max(0.0, st["lean"] + lean_)
            rp = rot("Z", hips_) @ rot("X", bend * 0.55)
            rc = rot("Y", tilt_) @ rot("X", bend) @ rot("Z", chest_)
            at = h["pelvis"] + Vector((shift_, 0.055 * bend / 25 + 0.02, -crouch + rise))
            out["pelvis"] = about(rp, h["pelvis"], at)
            qa, qb = rp.to_quaternion(), rc.to_quaternion()
            parent = "pelvis"
            for name, k in (("spine_01", 0.3), ("spine_02", 0.65), ("spine_03", 1.0)):
                out[name] = about(qa.slerp(qb, k).to_matrix(), h[name], out[parent] @ h[name])
                parent = name
            return out, rc
        still, _ = trunk(0, -4 if style != "putt" else 0, 0, 0, 0, 0)
        c0 = (still["spine_03"] @ h["upperarm_l"] + still["spine_03"] @ h["upperarm_r"]) / 2
        lie = math.radians(st["lie"])
        shaft0 = Vector((0, -math.cos(lie), -math.sin(lie)))
        butt0 = Vector((st["ball"] - 0.02, 0, st["long"] * math.sin(lie) + 0.004))
        butt0.y = c0.y - (0.10 if style == "putt" else 0.2)
        grip0 = butt0 + shaft0 * 0.09
        # Out in front, under the middle of the club's face; moved to the origin at the end.
        ball = Vector((st["ball"], butt0.y - math.cos(lie) * st["long"] - 0.045 * math.sin(lie), 0))
        plane = math.radians(st["plane"])
        axis = Vector((1, 0, 0)).cross(Vector((0, -math.cos(plane), -math.sin(plane)))).normalized()
        if (Matrix.Rotation(0.1, 3, axis) @ shaft0).x > 0:
            axis = -axis                                           # a plus angle is the backswing
        now, rc = trunk(lean, tilt, hips, chest, shift, 0.035 * heel)
        d.update(now)
        middle = (d["spine_03"] @ h["upperarm_l"] + d["spine_03"] @ h["upperarm_r"]) / 2
        # The middle of the shoulders drifts a little; the arc hangs from where it is now, and
        # comes home to the ball at 0 whatever the body does.
        home = max(0.0, 1.0 - abs(theta) / 50.0)
        hub = middle.lerp(c0, home)
        grip = hub + Matrix.Rotation(math.radians(theta), 3, axis) @ (grip0 - c0) * arm
        shaft = Matrix.Rotation(math.radians(theta + cock), 3, axis) @ shaft0
        # Shoulders: the collar bones follow the hands a little.
        for s in "lr":
            name = "clavicle_" + s
            to = grip - d["spine_03"] @ h[name]
            rest = d["spine_03"].to_3x3() @ (h["upperarm_" + s] - h[name])
            q = rest.rotation_difference(to)
            part = Quaternion().slerp(q, 0.12)
            d[name] = about(part.to_matrix() @ d["spine_03"].to_3x3(), h[name], d["spine_03"] @ h[name])
        lead, trail = d["clavicle_l"] @ h["upperarm_l"], d["clavicle_r"] @ h["upperarm_r"]
        full = self.reach("upperarm_l", "lowerarm_l", "hand_l") * 0.992

        def hands(grip_):
            """Where both wrists are for a grip on the shaft, and the club's own axes."""
            arms = (grip_ - (lead + trail) / 2).normalized()
            q = -(arms - shaft * arms.dot(shaft))
            q.normalize()
            face = q.cross(shaft).normalized()
            fold = min(max(arms.angle(shaft), math.radians(34)), math.radians(88))
            f = shaft * math.cos(fold) - q * math.sin(fold)
            out_ = {}
            for s, along, palm in (("l", -0.035, -face), ("r", 0.05, face)):
                palm = (palm + q * (0.25 if s == "l" else -0.1)).normalized()
                palm = (palm - f * palm.dot(f)).normalized()
                at = grip_ + shaft * along - f * (self.hand[s][2] * 0.86) - palm * 0.024
                out_[s] = (at, f, palm)
            return out_, q, face
        for _ in range(12):                                         # keep both arms long enough
            both, q, face = hands(grip)
            push = Vector()
            for s, base in (("l", lead), ("r", trail)):
                over = (both[s][0] - base)
                if over.length > full:
                    push -= over.normalized() * (over.length - full)
            if push.length < 1e-4:
                break
            grip += push * 0.7
        both, q, face = hands(grip)
        for s, base in (("l", lead), ("r", trail)):
            at, f, palm = both[s]
            out = Vector((1 if s == "l" else -1, 0, 0))
            elbow = (UP * -0.8 + rc @ (out * 0.45) + rc @ Vector((0, 0.25, 0)))
            stop = self.limb(d, ("upperarm_" + s, "lowerarm_" + s, "hand_" + s), base, at, elbow)
            f0, p0, _ = self.hand[s]
            turn = frame(f, palm) @ frame(f0, p0).inverted()
            d["hand_" + s] = about(turn, h["hand_" + s], stop)
            curl = f.cross(palm).normalized()
            for finger in ("index", "middle", "ring", "pinky", "thumb"):
                parent = "hand_" + s
                for k, a in ((1, 80), (2, 86), (3, 56)) if finger != "thumb" else ((1, 0), (2, 0), (3, 0)):
                    name = "%s_0%d_%s" % (finger, k, s)
                    r = Matrix.Rotation(math.radians(a), 3, curl) @ d[parent].to_3x3()
                    if finger == "thumb" and k == 1:                # laid along the top of the grip
                        points = r @ (self.tail["thumb_03_" + s] - h[name])
                        root = d[parent] @ h[name]
                        beside = grip + shaft * (root - grip).dot(shaft) + q * 0.024
                        along = math.sqrt(max(0.0004, points.length_squared - (beside - root).length_squared))
                        rest_on = beside + shaft * along        # just where its tip reaches
                        r = points.rotation_difference(rest_on - root).to_matrix() @ r
                    d[name] = about(r, h[name], d[parent] @ h[name])
                    parent = name
        butt = grip - shaft * 0.09
        # The head keeps still and watches the ball, then lets go of it.
        neck_at = d["spine_03"] @ h["neck_01"]
        eyes = neck_at + Vector((0, 0, 0.16))

        def look(at, nod):
            """Turn the head to a place; the eyes do the rest of the nod."""
            way = (at - eyes).normalized()
            flat = math.degrees(math.atan2(way.x, -way.y))
            down = math.degrees(math.asin(max(-1, min(1, -way.z))))
            return (rot("Z", flat) @ rot("X", down * nod)).to_quaternion()
        turn_ = look(ball + Vector((-0.12 * min(1, abs(theta) / 90), 0, 0)), 0.72).slerp(look(Vector((40, -4, 6)), 0.6), gaze)
        rq = rc.to_quaternion()
        d["neck_01"] = about(rq.slerp(turn_, 0.45).to_matrix(), h["neck_01"], neck_at)
        d["head"] = about(turn_.to_matrix(), h["head"], d["neck_01"] @ h["head"])
        # Feet: planted, but the back heel comes up and round.
        for s, sign in (("l", 1), ("r", -1)):
            foot, toe, ball_ = h["foot_" + s], h["ball_" + s], "ball_" + s
            out = (20 if s == "l" else -12) * (0.5 if style == "putt" else 1)
            place = Vector((sign * st["stance"], h["ball_" + s].y + 0.0, toe.z))
            r = rot("Z", out)
            lift = 0.0
            if s == "r" and heel > 0:
                r = rot("Z", out + 52 * heel) @ rot("X", 58 * heel ** 1.2)
                lift = 0.012 * heel
                place.x += 0.05 * heel
            d["foot_" + s] = about(r, toe, place + UP * lift)
            flat = rot("Z", out + (52 * heel if s == "r" else 0))
            d[ball_] = about(flat, toe, place + UP * lift)
            hip = d["pelvis"] @ h["thigh_" + s]
            ankle = d["foot_" + s] @ foot
            knee = flat @ Vector((0, -1, 0)) + Vector((sign * 0.12, 0, 0))
            self.limb(d, ("thigh_" + s, "calf_" + s, "foot_" + s), hip, ankle, knee)
        d["club"] = Matrix.Translation(butt) @ (Matrix((face, -q, -shaft)).transposed()).to_4x4()
        # The ball to the origin.
        for name in d:
            d[name] = Matrix.Translation(-ball) @ d[name]
        return d

    def apply(self, d, frame_):
        full = {}
        for name in self.order:
            bone = self.rig.data.bones[name]
            up = bone.parent.name if bone.parent else None
            full[name] = d.get(name, full.get(up, Matrix.Identity(4)))
            pb = self.rig.pose.bones[name]
            rest, parent = self.rest[name], full[up] @ self.rest[up] if up else Matrix.Identity(4)
            offset = self.rest[up].inverted() @ rest if up else rest
            basis = (parent @ offset).inverted() @ (full[name] @ rest)
            pb.rotation_mode = "QUATERNION"
            q = basis.to_quaternion()
            if getattr(self, "last", {}).get(name) and q.dot(self.last[name]) < 0:
                q.negate()
            self.last = getattr(self, "last", {})
            self.last[name] = q
            pb.location, pb.rotation_quaternion = basis.to_translation(), q
            pb.keyframe_insert("location", frame=frame_)
            pb.keyframe_insert("rotation_quaternion", frame=frame_)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    rig, parts = person()
    tidy(rig, parts)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    b = rig.data.edit_bones.new("club")
    b.head, b.tail = (0, 0, 0), (0, 0, 0.1)
    b.parent = rig.data.edit_bones["Root"]
    bpy.ops.object.mode_set(mode="OBJECT")
    clubs = [add_club(rig, n, s, STYLES[s]["long"]) for n, s in (("driver", "drive"), ("iron", "iron"), ("wedge", "iron"), ("putter", "putt"))]
    # One body, several materials.
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts.values():
        o.select_set(True)
    body = parts["skin"]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "body"
    poser = Poser(rig)
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start, scene.frame_end = 0, 182
    for k, style in enumerate(STYLES):
        for i in range(61):
            poser.apply(poser.pose(style, i / 20.0), k * 61 + i)
    print("GOLFER", sum(len(p.vertices) - 2 for p in body.data.polygons), "triangles", len(rig.data.bones), "bones", "tall", round(max((body.matrix_world @ v.co).z for v in body.data.vertices), 2))
    if len(ARGS) > 1:
        preview(rig, body, clubs, ARGS[1])
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig, body] + clubs:
        o.hide_set(False)
        o.hide_render = False
        o.select_set(True)
    scene.frame_set(0)
    bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_materials="EXPORT", export_image_format="NONE", export_yup=True,
                              export_animations=True, export_animation_mode="ACTIVE_ACTIONS", export_force_sampling=False, export_optimize_animation_size=True,
                              export_skins=True, export_all_influences=False, export_tangents=True, export_morph=False, export_def_bones=False)


def preview(rig, body, clubs, path):
    """A contact sheet: each moment from behind the ball and from in front."""
    scene = bpy.context.scene
    tints = {"skin": (0.62, 0.4, 0.3), "shirt": (0.1, 0.25, 0.5), "trousers": (0.6, 0.55, 0.45), "shoes": (0.9, 0.9, 0.9), "cap": (0.9, 0.9, 0.9), "hair": (0.1, 0.06, 0.04), "glove": (0.95, 0.95, 0.95), "eyes": (0.9, 0.9, 0.9), "brows": (0.1, 0.06, 0.04), "belt": (0.9, 0.9, 0.9), "grip": (0.05, 0.05, 0.05), "steel": (0.6, 0.6, 0.65), "paint": (0.7, 0.1, 0.1)}
    for m in bpy.data.materials:
        m.diffuse_color = (*tints.get(m.name.split(".")[0], (0.5, 0.5, 0.5)), 1)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 300, 380
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.07, location=(0, 0, 0.07))
    bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, 0))
    cam = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 50
    shots = [(0, u) for u in (0, 0.5, 1, 1.55, 1.9, 2, 2.4, 3)] + [(1, 0), (1, 1), (2, 0), (2, 1), (2, 2), (2, 3)]
    n = 0
    for view, at in (("back", Vector((-4.6, 0.5, 1.5))), ("front", Vector((0.0, -4.4, 1.2)))):
        cam.location = at
        cam.rotation_euler = (Vector((0, 0.45, 0.95)) - at).to_track_quat("-Z", "Y").to_euler()
        for style, u in shots:
            for i, c in enumerate(clubs):
                c.hide_render = i != {0: 0, 1: 1, 2: 3}[style]
            scene.frame_set(style * 61 + round(u * 20))
            scene.render.filepath = "%s_%02d.png" % (path, n)
            bpy.ops.render.render(write_still=True)
            n += 1


main()
