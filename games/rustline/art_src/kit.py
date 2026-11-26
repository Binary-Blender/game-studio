"""Rustline's Blender kit, adapted from Iron East's art_src/toytown.py (itself from
Boomtown), so the camera matches the board exactly: a true 2:1 isometric view where one
tile (1 x 1 Blender units) is a diamond 2 x HALF_TILE_PX wide, centred on ANCHOR in a
CANVAS-sized PNG. Board cell (x, y) is Blender (x, -y). The light is fixed to the
camera, so every model is lit the same way from every side.

Used by art_src/robots.py and art_src/structures.py, which set CANVAS, ANCHOR and
HALF_TILE_PX before reset() (stack/04-art-and-audio.md).
"""

import math
import os

import bpy
from mathutils import Vector

CANVAS = (224, 336)
ANCHOR = (112, 300)         # where the tile centre lands, in pixels from the top left
HALF_TILE_PX = 64           # half the diamond's width
PX_PER_UNIT = 2 * HALF_TILE_PX / math.sqrt(2)
ELEVATION = math.radians(30)  # 2:1 isometric

_materials = {}


# --- the scene -------------------------------------------------------------------------

def reset():
    """An empty scene with the camera, the light, a shadow catcher and the render settings."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = CANVAS
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"   # toy colours as picked, not filmic
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.78, 0.86, 1.0, 1.0)
    bg.inputs["Strength"].default_value = 0.55
    scene.world = world

    cam_data = bpy.data.cameras.new("iso")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(CANVAS) / PX_PER_UNIT
    cam_data.sensor_fit = "AUTO"
    # Shift so the tile centre (the world origin) lands on ANCHOR, not the middle.
    cam_data.shift_x = -(ANCHOR[0] - CANVAS[0] / 2) / max(CANVAS)
    cam_data.shift_y = (ANCHOR[1] - CANVAS[1] / 2) / max(CANVAS)
    cam = bpy.data.objects.new("iso", cam_data)
    scene.collection.objects.link(cam)
    cam.rotation_euler = (math.pi / 2 - ELEVATION, 0, math.radians(45))
    direction = cam.rotation_euler.to_matrix() @ Vector((0, 0, -1))
    cam.location = -direction * 30
    cam_data.clip_end = 100
    scene.camera = cam

    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 3.2
    sun_data.angle = math.radians(8)   # soft-edged shadows
    sun = bpy.data.objects.new("sun", sun_data)
    scene.collection.objects.link(sun)
    # From the camera's upper left: the -Y (left) walls lit, the +X (right) walls in shade.
    sun.rotation_euler = Vector((0.35, -0.85, 1.9)).to_track_quat("Z", "Y").to_euler()

    bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, 0))
    ground = bpy.context.active_object
    ground.name = "shadow_catcher"
    ground.is_shadow_catcher = True


def clear_models():
    """Removes everything but the camera, light and shadow catcher."""
    keep = {"iso", "sun", "shadow_catcher"}
    for obj in list(bpy.data.objects):
        if obj.name not in keep:
            bpy.data.objects.remove(obj, do_unlink=True)


# --- materials and shapes -----------------------------------------------------------------

def mat(hex_colour, rough=0.65, emit=0.0):
    key = (hex_colour, rough, emit)
    if key not in _materials:
        m = bpy.data.materials.new(hex_colour)
        m.use_nodes = True
        p = m.node_tree.nodes["Principled BSDF"]
        rgb = tuple(int(hex_colour.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
        linear = tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb)
        p.inputs["Base Color"].default_value = (*linear, 1)
        p.inputs["Roughness"].default_value = rough
        if emit > 0:
            p.inputs["Emission Color"].default_value = (*linear, 1)
            p.inputs["Emission Strength"].default_value = emit
        _materials[key] = m
    return _materials[key]


def _object(name, verts, faces, material, bevel):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(material)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return obj


def box(size, at, material, bevel=0.012, name="box"):
    """A box `size` (x, y, z) standing with its base centre at `at`."""
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2]
    x, y, z = at
    v = [(x - sx, y - sy, z), (x + sx, y - sy, z), (x + sx, y + sy, z), (x - sx, y + sy, z),
         (x - sx, y - sy, z + sz), (x + sx, y - sy, z + sz), (x + sx, y + sy, z + sz), (x - sx, y + sy, z + sz)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return _object(name, v, f, material, bevel)


def gable(size, at, material, along_x=True, name="roof"):
    """A gable roof sitting on top of height at[2], ridge along x (or y), `size` = (x, y, rise)."""
    sx, sy, rise = size[0] / 2, size[1] / 2, size[2]
    x, y, z = at
    if along_x:
        v = [(x - sx, y - sy, z), (x + sx, y - sy, z), (x + sx, y + sy, z), (x - sx, y + sy, z), (x - sx, y, z + rise), (x + sx, y, z + rise)]
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]
    else:
        v = [(x - sx, y - sy, z), (x + sx, y - sy, z), (x + sx, y + sy, z), (x - sx, y + sy, z), (x, y - sy, z + rise), (x, y + sy, z + rise)]
        f = [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (0, 3, 2, 1)]
    return _object(name, v, f, material, 0.008)


def cylinder(radius, height, at, material, segments=20, name="cyl"):
    x, y, z = at
    v = [(x + radius * math.cos(2 * math.pi * i / segments), y + radius * math.sin(2 * math.pi * i / segments), z) for i in range(segments)]
    v += [(px, py, z + height) for px, py, _ in v]
    f = [tuple(range(segments - 1, -1, -1)), tuple(range(segments, 2 * segments))]
    f += [(i, (i + 1) % segments, segments + (i + 1) % segments, segments + i) for i in range(segments)]
    obj = _object(name, v, f, material, 0.006)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def sphere(radius, at, material, name="ball"):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=at, segments=16, ring_count=10)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def marker(name, at):
    """An empty that marks a point to record (a chimney top, where smoke rises)."""
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    return obj


def rod(a, b, radius, material, name="rod"):
    """A cylinder from point a to point b (a limb, a barrel, a piston)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=d.length, location=(a + b) / 2, vertices=16)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def _group():
    """Parents every model object to one empty, so the whole building turns together."""
    root = bpy.data.objects.new("root", None)
    bpy.context.scene.collection.objects.link(root)
    for obj in bpy.data.objects:
        if obj.name not in {"iso", "sun", "shadow_catcher", "root"} and obj.parent is None:
            obj.parent = root
    return root


def _pixel(world):
    from bpy_extras.object_utils import world_to_camera_view
    scene = bpy.context.scene
    co = world_to_camera_view(scene, scene.camera, world)
    return (round(co.x * CANVAS[0] - ANCHOR[0], 1), round((1 - co.y) * CANVAS[1] - ANCHOR[1], 1))


def _top_px(path):
    """How far above the anchor the highest visible pixel is."""
    img = bpy.data.images.load(path)
    w, h = img.size
    px = list(img.pixels)
    bpy.data.images.remove(img)
    for row in range(h - 1, -1, -1):   # Blender rows start at the bottom
        if any(px[(row * w + col) * 4 + 3] > 0.25 for col in range(w)):
            return round(ANCHOR[1] - (h - 1 - row), 1)
    return 0.0


def render_turns(name, out_dir):
    """Renders the current model from all four sides: <name>_0.png .. <name>_3.png.
    Turn t shows the building rotated -90 degrees x t (scripts/board.gd picks
    (map turn + the lot's facing) % 4). Returns its manifest entry."""
    root = _group()
    entry = {"files": [], "top": [], "smoke": []}
    for turn in range(4):
        root.rotation_euler = (0, 0, -math.pi / 2 * turn)
        bpy.context.view_layer.update()
        path = os.path.join(out_dir, f"{name}_{turn}.png")
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        entry["files"].append(os.path.basename(path))
        entry["top"].append(_top_px(path))
        entry["smoke"].append([list(_pixel(o.matrix_world.translation)) for o in bpy.data.objects if o.name.startswith("smoke")])
    return entry
