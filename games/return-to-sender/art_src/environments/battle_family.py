"""Battle backgrounds: real 3D dioramas built from the finished cutouts.

Every piece is a standing card textured with its rendered PNG, with a shaped
shadow lying behind it; haze thickens with distance; the painted dusk sky and
the Halo hang at the back. Rendered opaque and wide, with the middle of the
floor left open for the fight. Needs the other families rendered first.
"""
import json
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K

ART = os.path.join(K.GAME, "art", "environments")
MANIFEST = {}
for part in os.listdir(K.PARTS):
    with open(os.path.join(K.PARTS, part)) as f:
        MANIFEST.update(json.load(f))


def _card_material(name, img, haze_color, haze_near, haze_far, haze_max, dim=1.0, shadow=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    out = N("ShaderNodeOutputMaterial")
    tex = N("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    emit = N("ShaderNodeEmission")
    transparent = N("ShaderNodeBsdfTransparent")
    mix_shader = N("ShaderNodeMixShader")
    if shadow:
        col = N("ShaderNodeRGB")
        col.outputs[0].default_value = (0.05, 0.04, 0.035, 1)
        L(col.outputs[0], emit.inputs[0])
        alpha = N("ShaderNodeMath")
        alpha.operation = "MULTIPLY"
        alpha.inputs[1].default_value = 0.38
        L(tex.outputs["Alpha"], alpha.inputs[0])
        L(alpha.outputs[0], mix_shader.inputs[0])
    else:
        # Haze: mix toward the horizon colour by distance from the camera.
        cam = N("ShaderNodeCameraData")
        mr = N("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = haze_near
        mr.inputs["From Max"].default_value = haze_far
        mr.inputs["To Max"].default_value = haze_max
        L(cam.outputs["View Distance"], mr.inputs["Value"])
        mix = N("ShaderNodeMix")
        mix.data_type = "RGBA"
        L(mr.outputs["Result"], mix.inputs["Factor"])
        L(tex.outputs["Color"], mix.inputs["A"])
        mix.inputs["B"].default_value = (*C.hex_rgb(haze_color), 1)
        emit.inputs[1].default_value = dim
        L(mix.outputs["Result"], emit.inputs[0])
        L(tex.outputs["Alpha"], mix_shader.inputs[0])
    L(transparent.outputs[0], mix_shader.inputs[1])
    L(emit.outputs[0], mix_shader.inputs[2])
    L(mix_shader.outputs[0], out.inputs[0])
    for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        try:
            setattr(mat, attr, val)
            break
        except (AttributeError, TypeError):
            continue
    return mat


class Stage:
    def __init__(self, haze="#b98a68", near=15.0, far=160.0, haze_max=0.45):
        self.haze, self.near, self.far, self.haze_max = haze, near, far, haze_max
        # Every card is self-lit, so lights only cost time (and shadow-map memory).
        for obj in [o for o in bpy.context.scene.objects if o.type == "LIGHT"]:
            bpy.data.objects.remove(obj)
        bpy.context.scene.eevee.taa_render_samples = 16

    def card(self, name, x, y, height=None, mirror=False, dim=1.0, z=0.0, shadow=True, haze=True, scale=1.0):
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        w, h = img.size
        if entry.get("frames"):
            w //= entry["frames"]    # strips: show frame 0 only
        height = (height or entry["height"]) * scale
        width = height * w / h
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, z + height / 2), rotation=(math.pi / 2, 0, 0))
        obj = bpy.context.active_object
        obj.scale = (width * (-1 if mirror else 1), height, 1)
        if entry.get("frames"):
            # Crop UVs to the first frame of the strip.
            for loop in obj.data.uv_layers.active.data:
                loop.uv.x = loop.uv.x / entry["frames"]
        mat = _card_material(name, img, self.haze, self.near, self.far, self.haze_max if haze else 0.0, dim)
        obj.data.materials.append(mat)
        if shadow and z == 0.0:
            # The same silhouette laid flat behind the piece: a shaped cast shadow.
            bpy.ops.mesh.primitive_plane_add(size=1, location=(x + width * 0.08, y + height * 0.3, 0.01))
            sh = bpy.context.active_object
            sh.scale = (width * (-1 if mirror else 1), height * 0.6, 1)
            sh.rotation_euler = (0, 0, 0)
            if entry.get("frames"):
                for loop in sh.data.uv_layers.active.data:
                    loop.uv.x = loop.uv.x / entry["frames"]
            # Flip V so the piece's foot meets its shadow's near edge.
            for loop in sh.data.uv_layers.active.data:
                loop.uv.y = 1.0 - loop.uv.y
            sh.data.materials.append(_card_material(name + "_sh", img, self.haze, 0, 1, 0, shadow=True))
        return obj

    def ground(self, name, size=260.0, dim=0.92):
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        bpy.ops.mesh.primitive_plane_add(size=size, location=(0, size / 2 - 20, 0))
        obj = bpy.context.active_object
        reps = size / entry["height"]
        for loop in obj.data.uv_layers.active.data:
            loop.uv *= reps
        obj.data.materials.append(_card_material(name, img, self.haze, self.near, self.far, self.haze_max, dim))
        return obj

    def sky(self, dim=1.0, halo=True, sun=True, sun_x=14.0):
        self.card("sky_dusk", 0, 130, height=95, z=-12, dim=dim, shadow=False, haze=False)
        if halo:
            self.card("halo", 0, 120, height=44, z=2, dim=dim, shadow=False, haze=False)
        if sun:
            self.card("sun", sun_x, 125, height=20, z=10, dim=dim, shadow=False, haze=False)

    def room(self, color="#0e0c0b"):
        """Indoors: no sky, a dark room colour behind everything."""
        bg = bpy.context.scene.world.node_tree.nodes["Background"]
        bg.inputs[0].default_value = (*C.hex_rgb(color), 1)
        bg.inputs[1].default_value = 1.0

    def _glow_plane(self, name, color, strength, alpha, gradient):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        N, L = nt.nodes.new, nt.links.new
        out = N("ShaderNodeOutputMaterial")
        coord = N("ShaderNodeTexCoord")
        grad = N("ShaderNodeTexGradient")
        grad.gradient_type = gradient
        mapping = N("ShaderNodeMapping")
        if gradient == "SPHERICAL":
            mapping.inputs["Location"].default_value = (-0.5, -0.5, 0)
            mapping.inputs["Scale"].default_value = (2, 2, 2)
        L(coord.outputs["UV"], mapping.inputs["Vector"])
        L(mapping.outputs[0], grad.inputs["Vector"])
        mul = N("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = alpha
        L(grad.outputs["Fac"], mul.inputs[0])
        emit = N("ShaderNodeEmission")
        emit.inputs[0].default_value = (*C.hex_rgb(color), 1)
        emit.inputs[1].default_value = strength
        transparent = N("ShaderNodeBsdfTransparent")
        mix = N("ShaderNodeMixShader")
        L(mul.outputs[0], mix.inputs[0])
        L(transparent.outputs[0], mix.inputs[1])
        L(emit.outputs[0], mix.inputs[2])
        L(mix.outputs[0], out.inputs[0])
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(mat, attr, val)
                break
            except (AttributeError, TypeError):
                continue
        return mat

    def _flat_emit(self, name, color, strength=1.0):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        emit.inputs[0].default_value = (*C.hex_rgb(color), 1)
        emit.inputs[1].default_value = strength
        nt.links.new(emit.outputs[0], out.inputs[0])
        return mat

    def ceiling(self, z, color, beam_color, beams="truss", y_back=12.0):
        """Close the room overhead: a dark ceiling plane plus structure the eye can read.
        beams: "truss" (steel roof trusses running front to back) or "tiles" (acoustic grid)."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, y_back / 2 - 10, z))
        plane = bpy.context.active_object
        plane.scale = (90, y_back + 20, 1)
        plane.data.materials.append(self._flat_emit("ceiling", color))
        line = self._flat_emit("ceiling_line", beam_color)
        if beams == "truss":
            for x in range(-36, 37, 6):
                C.box("truss", (0.35, y_back + 20, 0.5), (x, y_back / 2 - 10, z - 0.3), line)
            for y in (-4.0, 2.0, 8.0):
                C.box("purlin", (90, 0.25, 0.25), (0, y, z - 0.6), line)
        else:
            for x in range(-40, 41, 2):
                C.box("grid_x", (0.06, y_back + 20, 0.05), (x, y_back / 2 - 10, z - 0.03), line)
            for y in range(-10, int(y_back) + 1, 2):
                C.box("grid_y", (90, 0.06, 0.05), (0, y, z - 0.03), line)

    def pool(self, x, y, radius, color="#ffbf73", strength=1.0, alpha=0.4):
        """A soft disc of lamplight on the floor."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, 0.02))
        obj = bpy.context.active_object
        obj.scale = (radius * 2, radius * 1.4, 1)
        obj.data.materials.append(self._glow_plane("pool", color, strength, alpha, "SPHERICAL"))

    def beam(self, x, y, z_top, width, length, tilt_deg, color="#8fa3c8", alpha=0.12):
        """A shaft of window light: a slanted quad fading toward the floor."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, z_top - length / 2),
                                         rotation=(math.pi / 2, 0, math.radians(tilt_deg)))
        obj = bpy.context.active_object
        obj.scale = (width, length, 1)
        obj.rotation_euler = (math.pi / 2, math.radians(tilt_deg), 0)
        obj.data.materials.append(self._glow_plane("beam", color, 1.0, alpha, "LINEAR"))

    def render(self, name, w=2400, h=1100, cam=(0, -15, 2.6), look=(0, 10, 3.5), lens=30):
        scene = bpy.context.scene
        scene.render.film_transparent = False
        scene.render.resolution_x, scene.render.resolution_y = int(w * K.SCALE), int(h * K.SCALE)
        scene.render.resolution_percentage = 100
        cam_data = bpy.data.cameras.new("cam")
        cam_data.lens = lens
        cam_obj = bpy.data.objects.new("cam", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        cam_obj.location = cam
        from mathutils import Vector
        cam_obj.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(K.OUT, f"{name}.png")
        scene.render.filepath = path
        scene.render.image_settings.color_mode = "RGB"
        bpy.ops.render.render(write_still=True)
        if not K.PREVIEW:
            with open(os.path.join(K.PARTS, f"{name}.json"), "w") as f:
                json.dump({name: {"file": f"res://art/environments/{name}.png", "height": 9.0, "background": True}}, f)
        print(f"RENDERED {name}", flush=True)


def scene(name):
    def wrap(fn):
        if K.wanted(name):
            C.reset()
            fn(Stage())
        return fn
    return wrap


@scene("battle_yard")
def _(s):
    s.sky()
    s.ground("ground_dirt")
    s.card("skyline_far", -10, 85, scale=0.6)
    s.card("skyline_far", 60, 90, mirror=True, scale=0.6)
    s.card("skyline_near", 8, 55, scale=0.5)
    s.card("scrap_heaps", -22, 32, scale=0.7)
    s.card("scrap_heaps", 26, 34, mirror=True, scale=0.7)
    s.card("depot", -13, 16)
    s.card("titan_head", 13, 19)
    s.card("fence", -2.5, 10)
    s.card("fence", 3.8, 10.4)
    s.card("generator", 7.5, 8)
    s.card("sign_depot", -6.5, 5)
    s.card("barrel", -9, -1.5)
    s.card("barrel", -8.3, -0.6)
    s.card("crate", -10.2, -0.2)
    s.card("tires", 9.5, -0.8)
    s.render("battle_yard")


@scene("battle_road")
def _(s):
    s.sky(sun_x=-12)
    s.ground("ground_asphalt")
    s.card("skyline_far", 10, 90, scale=0.6)
    s.card("skyline_near", -12, 58, mirror=True, scale=0.5)
    s.card("scrap_heaps", 18, 36, scale=0.7)
    s.card("bridge_broken", -5, 24)
    s.card("road_sign", -8, 7)
    s.card("wrecked_car", 9, 8)
    s.card("rubble_pile", -8.0, 1.5)
    s.card("rubble_pile", 10, -0.5, mirror=True)
    s.card("barrel", 7.8, 2.5)
    s.render("battle_road")


@scene("battle_tower")
def _(s):
    s.haze = "#6f6878"
    s.sky(dim=0.62, sun=False)
    s.ground("ground_dirt", dim=0.7)
    s.card("skyline_far", 0, 90, dim=0.7, scale=0.6)
    s.card("scrap_heaps", -18, 34, dim=0.75, scale=0.7)
    s.card("scrap_heaps", 24, 36, mirror=True, dim=0.75, scale=0.7)
    s.card("relay_tower", 7, 26, dim=0.85, scale=0.8)
    s.card("cable_car", -9, 20, z=7.5, dim=0.8)
    s.card("generator", -7, 6, dim=0.85)
    s.card("fence", -3, 11, dim=0.8)
    s.card("crate", -9.5, 0.5, dim=0.85)
    s.card("crate", 9.5, 0, dim=0.85)
    s.render("battle_tower")


@scene("battle_suburb")
def _(s):
    s.haze = "#b4a08a"
    s.sky(sun_x=16)
    s.ground("ground_lawn")
    s.card("suburb_far", 0, 70, scale=0.7)
    s.card("suburb_far", 75, 75, mirror=True, scale=0.7)
    s.card("house_b", -14, 18)
    s.card("school", 12, 24)
    s.card("house_a", 0, 26, mirror=True)
    s.card("tree_dead", -5, 13)
    s.card("picket_fence", -2, 9)
    s.card("picket_fence", 4.5, 9.3)
    s.card("street_lamp", 7.5, 7)
    s.card("mailbox", -8.5, 2)
    s.card("hedge", 8.2, 1.5)
    s.card("lawn_patch", -8.5, 0.5)
    s.render("battle_suburb")


@scene("battle_depot")
def _(s):
    """Inside Depot Seven at night: lamplight pools, cold window light, the sorting floor."""
    s.haze, s.near, s.far, s.haze_max = "#171310", 10.0, 45.0, 0.55
    s.room("#0e0c0b")
    s.ceiling(6.4, "#120f0d", "#2a2420", beams="truss", y_back=10.0)
    s.ground("ground_concrete", dim=0.62)
    for x in (-24, -12, 0, 12, 24):
        s.card("interior_back_wall", x, 10, dim=0.62, shadow=False)
    for x in (-9.5, 9.5):
        s.card("interior_pillar", x, 7, dim=0.7)
    s.card("pigeonhole_rack", -4.6, 8.4, dim=0.75)
    s.card("shelf", 4.4, 8.3, dim=0.75)
    s.card("sorting_machine", -10.5, 4.2, dim=0.72)
    s.card("mail_sacks", 8.2, 3.0, dim=0.78)
    s.card("mail_sacks", -9.0, 0.6, mirror=True, dim=0.78)
    s.card("crate", 10.3, 0.2, dim=0.75)
    for x in (-6.0, 0.0, 6.0):
        s.card("hanging_lamp", x, 4.5, z=3.9, height=2.5, shadow=False, haze=False)
        s.pool(x, 4.0, 3.2, strength=1.0, alpha=0.32)
    for x in (-7.5, 2.0, 7.0):
        s.beam(x, 8.8, 5.6, 1.4, 6.5, 22, alpha=0.1)
    s.render("battle_depot", cam=(0, -15, 2.6), look=(0, 10, 3.0))


@scene("battle_hoa")
def _(s):
    """Chairman Prim's clubhouse: the meeting room as a stage, chairs in rows."""
    s.haze, s.near, s.far, s.haze_max = "#3a2e26", 12.0, 50.0, 0.35
    s.room("#1c1714")
    s.ceiling(4.75, "#3a3530", "#2a2622", beams="tiles", y_back=11.0)
    s.ground("ground_linoleum", dim=0.72)
    for x in (-16, -8, 0, 8, 16):
        s.card("clubhouse_wall", x, 11, dim=0.85, shadow=False)
    s.card("stage_curtain", 0, 9.0, dim=0.9)
    s.card("trophy_case", -7.5, 8.0, dim=0.85)
    s.card("trophy_case", 7.8, 8.0, mirror=True, dim=0.85)
    s.card("folding_chairs", -7.0, 2.0, dim=0.9)
    s.card("folding_chairs", 7.0, 2.4, mirror=True, dim=0.9)
    for x in (-5.0, 5.0):
        s.card("hanging_lamp", x, 5.0, z=2.85, shadow=False, haze=False)
        s.pool(x, 4.5, 3.0, strength=1.0, alpha=0.25)
    for x in (-9.0, -3.0, 3.5, 9.5):
        s.beam(x, 10.6, 3.6, 1.5, 4.8, -18, color="#e8c890", alpha=0.1)
    s.render("battle_hoa", cam=(0, -15, 2.6), look=(0, 10, 3.0))
