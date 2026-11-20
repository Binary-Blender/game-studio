"""Cut-paper sprite rendering for Blender (run inside blender.exe -b).

An art source script models something, then calls render_sprite(). We get a
transparent PNG strip, lit like painted card: toon-banded shading, then a pale
cut margin and a drop shade added around the silhouette, so it matches the
rest of the game's cutouts.

    import sys; sys.path.append(r"<repo>/tools/blender")
    import cutout as C
    C.reset()
    body = C.box("body", (0.6, 0.4, 0.8), (0, 0, 0.9), C.toon("#40708f"))
    C.render_sprite("C:/.../art/characters/thing.png", height_px=512)

Coordinates: metres, Z up, the model stands on Z=0 and faces +X (right).
"""
import math
import os

import bpy
import numpy as np
from mathutils import Vector

CUT = (0.925, 0.886, 0.796)        # the cream cut edge, #ece2cb
SHADE_ALPHA = 0.45


# --- scene ---------------------------------------------------------------------

def reset():
    """Empty scene with our render settings."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"   # keep painted colours as authored
    world = bpy.data.worlds.new("world")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.55, 0.6, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    _lights()
    return scene


def _lights():
    key = bpy.data.lights.new("key", "SUN")
    key.energy = 3.2
    key.angle = math.radians(12)
    key.color = (1.0, 0.93, 0.84)
    k = bpy.data.objects.new("key", key)
    k.rotation_euler = (math.radians(50), math.radians(-25), math.radians(-35))
    bpy.context.scene.collection.objects.link(k)
    rim = bpy.data.lights.new("rim", "SUN")
    rim.energy = 1.2
    rim.color = (0.8, 0.85, 1.0)
    r = bpy.data.objects.new("rim", rim)
    r.rotation_euler = (math.radians(60), math.radians(30), math.radians(150))
    bpy.context.scene.collection.objects.link(r)


# --- materials -----------------------------------------------------------------

def hex_rgb(h):
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


def toon(color, bands=3, shadow=0.55, name=None, emission=0.0):
    """Painted-card material: flat colour in a few hard light bands.
    shadow: how dark the darkest band is (0..1 of the base colour)."""
    rgb = hex_rgb(color)
    mat = bpy.data.materials.new(name or f"toon_{color}")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    diffuse = nt.nodes.new("ShaderNodeBsdfDiffuse")
    to_rgb = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    steps = [shadow + (1 - shadow) * i / (bands - 1) for i in range(bands)]
    els[0].position, els[0].color = 0.0, (*[c * steps[0] for c in rgb], 1)
    els[1].position, els[1].color = 0.55, (*[c * steps[-1] for c in rgb], 1)
    for i in range(1, bands - 1):
        e = els.new(0.08 + 0.4 * i / (bands - 1))
        e.color = (*[c * steps[i] for c in rgb], 1)
    nt.links.new(diffuse.outputs[0], to_rgb.inputs[0])
    nt.links.new(to_rgb.outputs[0], ramp.inputs[0])
    if emission > 0:
        emit = nt.nodes.new("ShaderNodeEmission")
        emit.inputs[0].default_value = (*rgb, 1)
        emit.inputs[1].default_value = emission
        nt.links.new(emit.outputs[0], out.inputs[0])
    else:
        emit = nt.nodes.new("ShaderNodeEmission")
        emit.inputs[1].default_value = 1.0
        nt.links.new(ramp.outputs[0], emit.inputs[0])
        nt.links.new(emit.outputs[0], out.inputs[0])
    return mat


def glow(color, strength=4.0):
    """Self-lit parts: eyes, lamps, screens."""
    return toon(color, emission=strength)


# --- primitives ------------------------------------------------------------------

def _finish(obj, name, mat, bevel):
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
    bpy.ops.object.shade_smooth() if bevel else None
    return obj


def box(name, size, loc, mat=None, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(obj, name, mat, bevel)


def cyl(name, radius, depth, loc, mat=None, rot=(0, 0, 0), verts=32, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=loc, rotation=rot, vertices=verts)
    return _finish(bpy.context.active_object, name, mat, bevel)


def sphere(name, radius, loc, mat=None, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=32, ring_count=16)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.shade_smooth()
    return _finish(obj, name, mat, 0)


def torus(name, major, minor, loc, mat=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc, rotation=rot)
    bpy.ops.object.shade_smooth()
    return _finish(bpy.context.active_object, name, mat, 0)


def parent(child, par):
    child.parent = par
    child.matrix_parent_inverse = par.matrix_world.inverted()


# --- rendering -------------------------------------------------------------------

def _bounds(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def render_sprite(out_png, height_px=512, frames=1, pose=None, yaw=20.0, pitch=8.0,
                  margin_px=None, pad=0.06):
    """Render the scene as a cut-paper sprite strip.

    frames/pose: pose(i) is called before frame i (set rotations, positions);
    every frame shares one camera framing so the strip doesn't jitter.
    yaw: degrees the camera swings from pure side-on toward the front (3/4 view).
    Writes out_png (one horizontal strip) and returns (width_px, height_px) per frame.
    """
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH" and not o.hide_render]
    # Frame bounds over every pose.
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for i in range(frames):
        if pose:
            pose(i)
        bpy.context.view_layer.update()
        a, b = _bounds(meshes)
        lo, hi = Vector(map(min, lo, a)), Vector(map(max, hi, b))

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    centre = (lo + hi) / 2
    size = hi - lo
    # Camera looks at the model from the front-side (-Y), swung by yaw, tilted by pitch.
    yr, pr = math.radians(yaw), math.radians(pitch)
    direction = Vector((math.sin(yr) * math.cos(pr), -math.cos(yr) * math.cos(pr), math.sin(pr)))
    cam.location = centre + direction * 20
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    # Project the bounding box corners to find the orthographic extent.
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    pts = [inv @ Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    w = max(p.x for p in pts) - min(p.x for p in pts)
    h = max(p.y for p in pts) - min(p.y for p in pts)
    cx = (max(p.x for p in pts) + min(p.x for p in pts)) / 2
    cy = (max(p.y for p in pts) + min(p.y for p in pts)) / 2
    cam.location = cam.matrix_world @ Vector((cx, cy, 0))
    w, h = w * (1 + 2 * pad), h * (1 + 2 * pad)
    px_h = height_px
    px_w = max(8, int(round(height_px * w / h)))
    scene.render.resolution_x, scene.render.resolution_y = px_w, px_h
    scene.render.resolution_percentage = 100
    cam_data.ortho_scale = max(w, h)
    cam_data.sensor_fit = "AUTO"

    margin = margin_px if margin_px is not None else max(3, height_px // 70)
    tmp = os.path.join(os.path.dirname(out_png), "_tmp_%s_%d.png" % (os.path.basename(out_png), os.getpid()))
    strip = []
    for i in range(frames):
        if pose:
            pose(i)
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp, check_existing=False)
        arr = np.array(img.pixels[:], dtype=np.float32).reshape(px_h, px_w, 4)[::-1]
        bpy.data.images.remove(img)
        strip.append(paper_edge(arr, margin))
    os.remove(tmp)
    sheet = np.concatenate(strip, axis=1)
    save_png(sheet, out_png)
    return sheet.shape[1] // frames, sheet.shape[0]


def paper_edge(rgba, margin):
    """Cream cut margin + drop shade around the alpha silhouette (top-down array)."""
    h, w, _ = rgba.shape
    pad = margin * 2 + 4
    a = np.zeros((h + 2 * pad, w + 2 * pad), np.float32)
    a[pad:pad + h, pad:pad + w] = rgba[..., 3]
    solid = (a > 0.4).astype(np.float32)
    cut = solid.copy()
    for dy in range(-margin, margin + 1):
        for dx in range(-margin, margin + 1):
            if dx * dx + dy * dy <= margin * margin:
                cut = np.maximum(cut, np.roll(np.roll(solid, dy, 0), dx, 1))
    shade = np.roll(cut, max(2, margin // 2), 0) * SHADE_ALPHA
    out = np.zeros((h + 2 * pad, w + 2 * pad, 4), np.float32)
    out[..., 3] = shade
    out[cut > 0] = (*CUT, 1.0)
    art = np.zeros_like(out)
    art[pad:pad + h, pad:pad + w] = rgba
    al = art[..., 3:4]
    out[..., :3] = art[..., :3] * al + out[..., :3] * (1 - al)
    out[..., 3] = np.maximum(out[..., 3], art[..., 3])
    return out


def save_png(rgba, path):
    h, w, _ = rgba.shape
    img = bpy.data.images.new("out", w, h, alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.pixels[:] = np.clip(rgba[::-1], 0, 1).ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
