"""Buildings in pieces, for build_motel.py and build_cannery.py. Each kind of panel (a wall, a floor
slab) is cut once into jagged cells that fit together exactly, then repeated along the building.

write() puts out one mesh per distinct piece and a JSON of every piece's mesh, place, size and
volume, and which pieces it touches. sim/building.gd decides what stands. The JSON is in Godot's
axes (x along the front, y up, z towards the front); Blender's y is -z.
"""
import json
import os

from parts import *  # noqa: F401,F403

rng = random.Random(4)

meshes = []        # names, in the order the game numbers them
modules = {}       # name -> [(mesh, centre (Blender axes), size, volume)]
pieces = []


def jag(p, seed, amount):
    """The same point always moves the same way, so neighbours still meet."""
    q = Vector((p[0] * 2.3 + seed * 7.1, p[1] * 2.3, seed * 3.3))
    return (p[0] + noise.noise(q) * amount, p[1] + noise.noise(q + Vector((31.7, 5.1, 9.2))) * amount)


def clip(poly, a, b, c):
    """The part of a convex polygon where a*x + b*y <= c."""
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        dp, dq = a * p[0] + b * p[1] - c, a * q[0] + b * q[1] - c
        if dp <= 0:
            out.append(p)
        if dp * dq < 0:
            t = dp / (dp - dq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def cells(x0, y0, x1, y1, size):
    """A rectangle in rough, uneven cells."""
    w, h = x1 - x0, y1 - y0
    nx, ny = max(1, round(w / size)), max(1, round(h / size))
    if nx * ny == 1:
        return [[(x0, y0), (x1, y0), (x1, y1), (x0, y1)]]
    seeds = [(x0 + (i + 0.5 + rng.uniform(-0.3, 0.3)) * w / nx, y0 + (j + 0.5 + rng.uniform(-0.3, 0.3)) * h / ny) for i in range(nx) for j in range(ny)]
    out = []
    for s in seeds:
        poly = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        for t in seeds:
            if t is not s:
                a, b = t[0] - s[0], t[1] - s[1]
                poly = clip(poly, a, b, (t[0] ** 2 + t[1] ** 2 - s[0] ** 2 - s[1] ** 2) / 2)
        if len(poly) > 2:
            out.append(poly)
    return out


def panel(name, rects, thick, place, faces, size=1.25, bars=True):
    """rects: the solid parts, in the panel's own (u, v). place(u, v, d) -> Blender axes, d through
    the thickness. faces: materials of the near side, the far side and the finished edges."""
    out = []
    bounds = (min(r[0] for r in rects), min(r[1] for r in rects), max(r[2] for r in rects), max(r[3] for r in rects))
    openings = []
    seed = len(modules) + 1
    for r in rects:
        for poly in cells(*r, size):
            # Break each edge up; the ones on the panel's own outline stay straight.
            line, broken = [], []
            for i in range(len(poly)):
                p, q = poly[i], poly[(i + 1) % len(poly)]
                on = any(abs(p[k] - r[m]) < 1e-5 and abs(q[k] - r[m]) < 1e-5 for k, m in ((0, 0), (1, 1), (0, 2), (1, 3)))
                n = 1 if on else max(2, round(math.dist(p, q) / 0.28))
                for t in range(n):
                    x = (p[0] + (q[0] - p[0]) * t / n, p[1] + (q[1] - p[1]) * t / n)
                    line.append(x if t == 0 or on else jag(x, seed, 0.11))
                    broken.append(not on)
            bm = bmesh.new()
            uv = bm.loops.layers.uv.new("UVMap")
            near = [bm.verts.new(place(u, v, 0)) for u, v in line]
            far = [bm.verts.new(place(u, v, thick)) for u, v in line]
            n = len(line)
            fs = []
            f = bm.faces.new(near)
            fs.append((f, faces[0], line))
            f = bm.faces.new(far[::-1])
            fs.append((f, faces[1], line[::-1]))
            for f, m, pts in fs:
                for lp, p in zip(f.loops, pts):
                    lp[uv].uv = p
            along = 0.0
            for i in range(n):
                j = (i + 1) % n
                step = math.dist(line[i], line[j])
                f = bm.faces.new((near[j], near[i], far[i], far[j]))
                for lp, p in zip(f.loops, ((along + step, 0), (along, 0), (along, thick), (along + step, thick))):
                    lp[uv].uv = p
                along += step
                fs.append((f, "Broken" if broken[i] else faces[2], None))
            mats = []
            for f, m, _ in fs:
                if m not in mats:
                    mats.append(m)
                f.material_index = mats.index(m)
            # Rebar and wire, standing out of the broken edges, bent.
            vol = abs(sum(line[i][0] * line[(i + 1) % n][1] - line[(i + 1) % n][0] * line[i][1] for i in range(n))) / 2 * thick
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new("p")
            bm.to_mesh(me)
            bm.free()
            for m in mats:
                me.materials.append(mat(m))
            o = bpy.data.objects.new("p", me)
            bpy.context.scene.collection.objects.link(o)
            parts = [o]
            lo = Vector([min(v.co[k] for v in me.vertices) for k in range(3)])
            hi = Vector([max(v.co[k] for v in me.vertices) for k in range(3)])
            mid = (lo + hi) / 2
            if bars:
                edges = [i for i in range(n) if broken[i]]
                rng.shuffle(edges)
                cu, cv = sum(p[0] for p in line) / n, sum(p[1] for p in line) / n
                for i in edges[: 3 if thick > 0.15 else 1]:
                    p = line[i]
                    du, dv = p[0] - cu, p[1] - cv
                    k = math.hypot(du, dv) or 1
                    du, dv = du / k, dv / k
                    # Tucked just inside while the panel is whole; see game/pieces.gd.
                    a = place(p[0] - du * 0.24, p[1] - dv * 0.24, thick * 0.5)
                    b = place(p[0] - du * 0.03, p[1] - dv * 0.03, thick * 0.5)
                    parts.append(tube([a, b], 0.011, "Rebar", 4))
            nm = "%s_%d" % (name, len(out))
            join(nm, parts, mid)
            meshes.append(nm)
            out.append((nm, mid, hi - lo, vol))
    modules[name] = out


def single(name, objs, volume):
    bpy.context.view_layer.update()
    pts = [o.matrix_basis @ v.co for o in objs for v in o.data.vertices]
    lo = Vector([min(p[k] for p in pts) for k in range(3)])
    hi = Vector([max(p[k] for p in pts) for k in range(3)])
    mid = (lo + hi) / 2
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    join(name, objs, mid)
    meshes.append(name)
    modules[name] = [(name, mid, hi - lo, volume)]


def put(module, x, z, kind, colour=0, ground=False, y=0.0):
    for nm, mid, size, vol in modules[module]:
        c = mid + Vector((x, y, z))
        pieces.append({"m": meshes.index(nm), "p": [round(c.x, 4), round(c.z, 4), round(-c.y, 4)], "s": [round(size.x, 3), round(size.z, 3), round(size.y, 3)],
                       "v": round(vol, 4), "k": kind, "c": colour, "g": ground and c.z - size.z / 2 < z + 0.05})


def write(name, size, sign=None):
    """Works out who touches whom (boxes that meet, near enough, over a real area) and writes it all."""
    for a in pieces:
        a["n"] = []
    for i, a in enumerate(pieces):
        for j in range(i + 1, len(pieces)):
            b = pieces[j]
            gap = [abs(a["p"][k] - b["p"][k]) - (a["s"][k] + b["s"][k]) / 2 for k in range(3)]
            if max(gap) < 0.06 and sorted(gap)[0] < -0.1 and sorted(gap)[1] < -0.08:
                a["n"].append(j)
                b["n"].append(i)
    line = lambda ps: ",\n".join(json.dumps(p, separators=(",", ":")) for p in ps)  # noqa: E731
    text_ = '{\n"meshes": %s,\n"size": %s,\n"pieces": [\n%s\n]' % (json.dumps(meshes), json.dumps(size), line(pieces))
    if sign:
        text_ += ',\n"sign": [\n%s\n]' % line(sign)
    os.makedirs(os.path.join(ROOT, "data"), exist_ok=True)
    with open(os.path.join(ROOT, "data", name + ".json"), "w", newline="\n") as f:
        f.write(text_ + "\n}\n")
    alone = [p["k"] for p in pieces if not p["n"] and not p["g"]]
    print("%s %d pieces, %d kinds of mesh, %.0f m3 solid, %d touching nothing %s" % (name.upper(), len(pieces), len(meshes), sum(p["v"] for p in pieces if p["k"] != "base"), len(alone), set(alone)))
    export(name)
