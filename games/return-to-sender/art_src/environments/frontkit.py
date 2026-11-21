"""Shared bits for Chapter 4, No-Man's Orchard: the orchard and front-line palette,
batched geometry (hundreds of leaves, apples and sandbags as a few meshes, which
renders far faster than one object each), bent 3D tubes for wire, sandbags, apples,
leaf clusters, the "fine wire without a cut edge" merge, top-down renders for flat
pieces, and periodic building for walls that tile.

Light comes from cutout.reset() like every other chapter (key from the upper left,
in front), so the orchard's golden afternoon lives in the palette, not the lamps.
"""
import math
import random

import bmesh
from mathutils import Euler, Matrix, Vector

from envkit import *  # noqa: F401,F403
import envkit as K

# --- palette -----------------------------------------------------------------------------
# Orchard: warm and golden, the most colour the game has had since the suburbs.
LEAF_DARK = "#42542e"
LEAF = "#5e7436"
LEAF_LIGHT = "#86903e"
LEAF_GOLD = "#b4a04a"
APPLE = "#b8352a"
APPLE_DEEP = "#8e2622"
APPLE_BLUSH = "#c8582f"
BARK = "#5b4a3b"
BARK_DARK = "#3f3329"
STRAW = "#b39a5a"
WOOD = "#9b7a52"            # the depot crate's wood, so old and new crates match
WOOD_DARK = "#6e5537"
CANVAS_RED = "#a8483a"
CANVAS_CREAM = "#d8ccae"
FLAG_RED = "#c83a2a"

# The front: the same browns, drained to grey and tired.
SANDBAG = "#8f8669"
SANDBAG_GREY = "#7f7c6c"
SANDBAG_DARK = "#6d6553"
TIMBER = "#6f6656"
TIMBER_DARK = "#4e473d"
MUD = "#564c3e"
MUD_DARK = "#3c352c"
OLIVE = "#5b5d40"
OLIVE_DARK = "#43452f"
STEEL = "#5d615b"
WIRE = "#7a7670"
SCORCH = "#2b2724"

# The bunker: poured concrete, CRT green and red alert lamps.
BUNKER = "#8b877c"
BUNKER_DARK = "#6a665d"
CRT = "#62e886"
CRT_DIM = "#2f5a3a"
ALERT = "#ff5236"

TRENCH_TILE = 8.0           # trench_wall repeats every 8 m
BUNKER_TILE = 8.0           # bunker_back_wall repeats every 8 m
BUNKER_CEILING = 4.0        # the `bunker` preset's ceiling_y


# --- batched geometry --------------------------------------------------------------------

class Batch:
    """Many small solids gathered into one mesh (one material), built in bmesh."""

    def __init__(self, name, mat, smooth=True, origin=(0, 0, 0)):
        self.name, self.mat, self.smooth, self.origin = name, mat, smooth, Vector(origin)
        self.bm = bmesh.new()

    def _m(self, loc, rot=(0, 0, 0), scale=(1, 1, 1)):
        r = Euler(rot).to_matrix().to_4x4() if not isinstance(rot, Matrix) else rot
        return Matrix.Translation(Vector(loc)) @ r @ Matrix.Diagonal((*scale, 1.0))

    def ico(self, loc, radius, scale=(1, 1, 1), rot=(0, 0, 0), subdiv=2):
        bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius, matrix=self._m(loc, rot, scale))

    def cube(self, loc, size, rot=(0, 0, 0)):
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=self._m(loc, rot, size))

    def rod(self, p0, p1, r0, r1=None, segs=8, caps=True):
        """A tapered rod between two 3D points."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        L = d.length
        if L < 1e-5:
            return
        q = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        m = Matrix.Translation((p0 + p1) / 2) @ q
        bmesh.ops.create_cone(self.bm, cap_ends=caps, segments=segs, radius1=r0,
                              radius2=r1 if r1 is not None else r0, depth=L, matrix=m)

    def leaf(self, loc, size, rot):
        """A flat almond leaf card."""
        m = self._m(loc, rot, (size, size, size))
        pts = [(-0.5, 0), (-0.25, 0.17), (0.15, 0.2), (0.5, 0), (0.15, -0.2), (-0.25, -0.17)]
        vs = [self.bm.verts.new(m @ Vector((x, 0, z))) for x, z in pts]
        self.bm.faces.new(vs)

    def poly(self, pts, y, depth=0.0):
        """A flat polygon in the X-Z plane at y (optionally extruded toward +Y)."""
        vs = [self.bm.verts.new((x, y, z)) for x, z in pts]
        f = self.bm.faces.new(vs)
        if depth:
            ext = bmesh.ops.extrude_face_region(self.bm, geom=[f])
            moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
            bmesh.ops.translate(self.bm, verts=moved, vec=(0, depth, 0))

    def build(self):
        if not self.bm.verts:
            self.bm.free()
            return None
        if self.smooth:
            for f in self.bm.faces:
                f.smooth = True
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.translate(self.bm, verts=self.bm.verts, vec=-self.origin)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.location = self.origin
        obj.data.materials.append(self.mat)
        return obj



class Batches:
    """A set of Batch objects keyed by material, built together."""

    def __init__(self, prefix="b", origin=(0, 0, 0)):
        self.prefix, self.by, self.origin = prefix, {}, origin

    def __call__(self, mat, smooth=True):
        key = (mat.name, smooth)
        if key not in self.by:
            self.by[key] = Batch(f"{self.prefix}_{len(self.by)}", mat, smooth, self.origin)
        return self.by[key]

    def build(self):
        return [o for o in (b.build() for b in self.by.values()) if o]


def tube3d(batch, pts, r, r_end=None, segs=8):
    """A bent tube through 3D points, tapering from r to r_end."""
    r_end = r if r_end is None else r_end
    n = len(pts) - 1
    for i in range(n):
        ra = r + (r_end - r) * i / n
        rb = r + (r_end - r) * (i + 1) / n
        batch.rod(pts[i], pts[i + 1], ra, rb, segs=segs)
        if i:
            batch.ico(pts[i], ra * 1.0, subdiv=1)


# --- orchard things ----------------------------------------------------------------------

def leaf_mats():
    return [paint(c, grime=g, scale=7, seed=i, shadow=0.5) for i, (c, g) in
            enumerate(((LEAF_DARK, "#36472a"), (LEAF, "#506432"), (LEAF_LIGHT, "#76823a"), (LEAF_GOLD, "#9c8c42")))]


def apple_mats():
    return [paint(APPLE, grime=APPLE_DEEP, scale=9, seed=11, shadow=0.55),
            paint(APPLE_BLUSH, grime=APPLE, scale=9, seed=12, shadow=0.55),
            paint(APPLE_DEEP, grime="#6e1e1a", scale=9, seed=13, shadow=0.55)]


def apple(bs, loc, r, rnd, mats, stem_mat, leaf_mat=None):
    bs(rnd.choice(mats)).ico(loc, r, scale=(1.05, 1.0, 0.92), subdiv=2)
    x, y, z = loc
    bs(stem_mat, smooth=False).rod((x, y, z + r * 0.7), (x + r * 0.2, y - r * 0.1, z + r * 1.35), r * 0.12, r * 0.08, segs=4)
    if leaf_mat is not None and rnd.random() < 0.5:
        bs(leaf_mat, smooth=False).leaf((x + r * 0.6, y - r * 0.2, z + r * 1.2), r * 1.4,
                                        (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.6, 0.2), rnd.uniform(-0.4, 0.4)))


def leaf_cluster(bs, cx, cy, cz, r, rnd, mats, fringe=22, blobs=5, gold_top=True):
    """A clump of foliage: a few toon blobs, fringed with leaf cards so the outline is leafy.
    The top and the sun side lean golden; the underside leans dark."""
    dark, mid, light, gold = mats
    for i in range(blobs):
        ox, oy, oz = rnd.uniform(-r, r) * 0.6, rnd.uniform(-r, r) * 0.4, rnd.uniform(-r, r) * 0.45
        m = dark if oz < -r * 0.2 else (light if oz > r * 0.15 else mid)
        if oz > r * 0.25 and ox < r * 0.2 and rnd.random() < 0.45:
            m = gold
        bs(m).ico((cx + ox, cy + oy, cz + oz), r * rnd.uniform(0.45, 0.7), scale=(1.25, 0.8, 0.9), subdiv=2)
    for i in range(fringe):
        a = rnd.uniform(0, math.tau)
        rr = r * rnd.uniform(0.8, 1.15)
        lx, lz = cx + math.cos(a) * rr * 1.1, cz + math.sin(a) * rr * 0.85
        top = math.sin(a)
        m = gold if (gold_top and top > 0.3 and math.cos(a) < 0.5) else (light if top > 0.1 else (mid if top > -0.5 else dark))
        bs(m, smooth=False).leaf((lx, cy + rnd.uniform(-r, r) * 0.5 - 0.05, lz), rnd.uniform(0.13, 0.2),
                                 (rnd.uniform(-0.5, 0.5), rnd.uniform(0, math.tau), rnd.uniform(-0.5, 0.5)))


# --- front things ------------------------------------------------------------------------

def sandbag_mats(grey=False):
    cols = ((SANDBAG_GREY, "#6a685a"), (SANDBAG_DARK, "#5a5444"), (SANDBAG, "#77705a")) if grey else \
           ((SANDBAG, "#77705a"), (SANDBAG_DARK, "#5a5444"), ("#9c9070", "#80775c"))
    return [paint(c, grime=g, scale=5, seed=20 + i, streaks=0.2, rust_color="#4f483a") for i, (c, g) in enumerate(cols)]


def sandbag(bs, x, y, z, rnd, mats, length=0.62, rot_z=0.0, tie_mat=None):
    """One filled sack lying long-side to the camera: a squashed pillow with a tied end."""
    m = rnd.choice(mats)
    L = length * rnd.uniform(0.92, 1.06)
    bs(m).ico((x, y, z), 0.5, scale=(L, 0.34, 0.2 * rnd.uniform(0.92, 1.08)),
              rot=(rnd.uniform(-0.04, 0.04), rnd.uniform(-0.06, 0.06), rot_z), subdiv=2)
    if tie_mat is not None:
        ex = x + math.cos(rot_z) * L * 0.47 * (1 if rnd.random() < 0.5 else -1)
        bs(tie_mat).ico((ex, y - 0.02, z), 0.05, scale=(0.7, 1.2, 1.2), subdiv=1)


def sandbag_wall(bs, x0, x1, courses, y, z0, rnd, mats, bag=0.6, tie_mat=None, slump=0.0, y_jitter=0.03):
    """Courses of bags in a stretcher bond. slump: how much the top course sags in the middle."""
    for c in range(courses):
        off = (bag / 2) * (c % 2)
        x = x0 + off + bag / 2
        z = z0 + 0.09 + c * 0.17
        while x < x1 - bag * 0.3:
            t = (x - x0) / max(0.01, x1 - x0)
            sag = slump * math.sin(t * math.pi) * (c / max(1, courses - 1))
            sandbag(bs, x, y + rnd.uniform(-y_jitter, y_jitter) + c * 0.02, z - sag, rnd, mats, bag * 1.04,
                    rot_z=rnd.uniform(-0.06, 0.06), tie_mat=tie_mat if rnd.random() < 0.3 else None)
            x += bag


def concertina(bs_wire, x0, x1, y, zc, radius, pitch, rnd, r_wire=0.006, barbs=None):
    """A coil of barbed wire along X: a helix that sags between pickets."""
    pts = []
    turns = (x1 - x0) / pitch
    n = int(turns * 18)
    for i in range(n + 1):
        t = i / n
        a = t * turns * math.tau
        x = x0 + (x1 - x0) * t + math.cos(a) * radius * 0.25
        sag = 0.06 * math.sin(t * math.pi * 3) + rnd.uniform(-0.01, 0.01)
        pts.append((x, y + math.sin(a) * radius, zc + math.cos(a) * radius * 0.92 - sag))
    for i in range(n):
        bs_wire.rod(pts[i], pts[i + 1], r_wire, segs=4, caps=False)
        if barbs is not None and i % 4 == 0:
            p = Vector(pts[i])
            for k in range(2):
                d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized() * 0.035
                barbs.rod(p - d, p + d, r_wire * 0.9, segs=3, caps=False)


def strand(bs_wire, p0, p1, rnd, sag=0.04, r_wire=0.006, barbs=None, step=0.12):
    """A straight-ish strand of barbed wire between two points, with barbs."""
    p0, p1 = Vector(p0), Vector(p1)
    n = max(2, int((p1 - p0).length / step))
    pts = []
    for i in range(n + 1):
        t = i / n
        p = p0.lerp(p1, t)
        p.z -= sag * math.sin(t * math.pi)
        pts.append(p)
    for i in range(n):
        bs_wire.rod(pts[i], pts[i + 1], r_wire, segs=4, caps=False)
        if barbs is not None:
            q = pts[i]
            for k in range(2):
                d = Vector((rnd.uniform(-1, 1), rnd.uniform(-0.4, 0.4), rnd.uniform(-1, 1))).normalized() * 0.03
                barbs.rod(q - d, q + d, r_wire * 0.9, segs=3, caps=False)


def mesh_behind(frame, wires):
    """pose/post pair for fine wire drawn without a cut edge (see the depot fence):
    frame 0 renders the solid parts, frame 1 the wire, then post() gives the solids
    their cut edge and lays the wire behind them."""
    def pose(i):
        for o in frame:
            o.hide_render = i == 1
        for o in wires:
            o.hide_render = i == 0

    def post(arr, fw, frames, px_per_m):
        solid, mesh = arr[:, :fw], arr[:, fw:2 * fw]
        m = int(min(12, max(3, round(K.EDGE_M * px_per_m))))
        edged = C.paper_edge(solid, m)
        pad = (edged.shape[0] - solid.shape[0]) // 2
        mesh = np.pad(mesh, ((pad, pad), (pad, pad), (0, 0)))
        a = edged[..., 3:4]
        out = edged.copy()
        out[..., :3] = edged[..., :3] * a + mesh[..., :3] * (1 - a)
        out[..., 3] = np.maximum(edged[..., 3], mesh[..., 3])
        return out, out.shape[1], 1

    return {"pose": pose, "post": post, "frames": 2, "margin_px": 0}


def flat_kw(height_px, depth_m):
    """Render keywords for a flat piece seen from straight above: the cut edge is set
    from the piece's depth (the usual estimate uses its height, which is near zero)."""
    px_per_m = height_px * K.SCALE / (depth_m * 1.12)
    return {"yaw": 0.0, "pitch": 89.9, "margin_px": int(min(12, max(3, round(K.EDGE_M * px_per_m)))),
            "extra": {"flat": True}}


def periodic(build, period, reach=1):
    """Call build(dx) for each copy of one period, so a tiling wall's every feature
    (and its painted noise, which follows each object) repeats exactly."""
    for k in range(-reach, reach + 1):
        build(k * period)


def clip_x(x0, x1):
    """Trim the scene to x0..x1 in the world: objects wholly outside go, objects across
    the line are cut there. Lets a tiling wall build three periods (so its edges are
    right) without rendering wider than the GPU can manage."""
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH" or o.hide_render:
            continue
        ws = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo, hi = min(v.x for v in ws), max(v.x for v in ws)
        if hi < x0 or lo > x1:
            bpy.data.objects.remove(o)
            continue
        if lo >= x0 and hi <= x1:
            continue
        inv = o.matrix_world.inverted()
        nm = o.matrix_world.to_3x3().transposed()
        bm = bmesh.new()
        bm.from_mesh(o.data)
        for x, n in ((x1, Vector((1, 0, 0))), (x0, Vector((-1, 0, 0)))):
            if (x == x1 and hi > x1) or (x == x0 and lo < x0):
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=inv @ Vector((x, 0, 0)),
                                       plane_no=(nm @ n).normalized(), clear_outer=True)
        bm.to_mesh(o.data)
        bm.free()
