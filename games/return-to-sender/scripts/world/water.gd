extends Node3D
## Floodwater for one area (area.gd makes one): the water zones' logic and
## look, flat water pieces, and everything that makes standing in water read:
## ripples round the feet, splashes, wading sounds, sinking to the knees, and
## mirror-image reflections. Plus small one-shot bursts (dirt for digging).
##
## Cheap on purpose (Compatibility renderer, Iris Xe): no reflection probes or
## extra viewports. The water is one alpha-blended plane per zone whose shader
## scrolls the painted surface twice, adds a view-angle sheen and a shoreline.
## A reflection is a flat quad on the water under its owner; its shader
## mirrors the camera ray off the water and looks the owner's own card texture
## up where the ray lands, so it lines up with the real card at any camera
## position, wobbles with the ripples and is hidden by anything in front.
##
## Zones ("water" in the area data): {"x": [from, to], "z": [from, to],
##   "depth": "deep" | "shallow", "art": "water_surface", "draw": true}.
##   Deep stops anyone who can't wade; shallow slows walking a little.
## Flat water pieces (a flat piece whose art is water) are cosmetic: they ripple
##   and reflect but neither block nor slow.

const Card := preload("res://scripts/world/card.gd")

## Water art in order of preference; the last resort is a painted noise.
const SURFACE_ART := ["water_surface", "creek_water"]
const SHALLOW_SLOW := 0.78
const DEEP_SLOW := 0.72
## How far a standing card sinks in deep / shallow water (metres at 2.8 m tall).
const SINK_DEEP := 0.5
const SINK_SHALLOW := 0.1
const RIPPLES := 24
const MAX_STATIC_REFLECTIONS := 22

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 rect;
uniform float tile = 4.0;
uniform vec3 tint : source_color = vec3(0.6, 0.68, 0.66);
uniform vec3 sky : source_color = vec3(0.7, 0.75, 0.78);
uniform float sky_energy = 0.5;
uniform float opacity = 0.9;
uniform float shore = 1.0;
uniform float blob = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	// One slow drift (painted debris stays crisp) with a gentle wobble.
	vec2 wobble = vec2(sin(p.y * 2.7 + t * 0.9), cos(p.x * 2.1 + t * 0.7)) * 0.012;
	vec3 water = texture(surface, p / tile + vec2(t * 0.006, t * 0.0025) + wobble).rgb * tint;
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = pow(1.0 - clamp(view.y, 0.0, 1.0), 3.0);
	// Long slow glints: the sky caught on a nearly still surface.
	float glint = sin(p.x * 0.31 + p.y * 2.3 + t * 0.35) * sin(p.x * 0.09 - p.y * 0.4 - t * 0.12);
	glint = smoothstep(0.45, 1.0, glint);
	float d = min(min(p.x - rect.x, rect.z - p.x), min(p.y - rect.y, rect.w - p.y));
	if (blob > 0.0) {
		// A puddle: a wobbly oval inside the rect instead of its square edge.
		vec2 half_size = (rect.zw - rect.xy) * 0.5;
		vec2 q = (p - (rect.xy + half_size)) / half_size;
		float a = atan(q.y, q.x);
		float edge = 1.0 + 0.07 * sin(a * 3.0 + rect.x) + 0.05 * sin(a * 7.0 + rect.y * 2.0);
		d = (edge * 0.9 - length(q)) * min(half_size.x, half_size.y);
	}
	float line = (1.0 - smoothstep(0.0, 0.06, abs(d - 0.05))) * shore;
	float sheen = clamp(fres * 0.8 + glint * 0.35 + line * 0.6, 0.0, 1.0);
	if (d >= 0.0) {
		ALBEDO = water * (1.0 - sheen * 0.5);
		EMISSION = sky * sky_energy * sheen;
		ALPHA = max(opacity * smoothstep(0.0, 0.3, d), line * 0.5);
	} else {
		// Wet, dark ground just outside the water's edge.
		ALBEDO = vec3(0.02, 0.022, 0.025);
		ALPHA = (1.0 - smoothstep(0.0, 0.6, -d)) * 0.5 * shore;
	}
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
"""

const REFLECTION_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D art : source_color, filter_linear_mipmap;
uniform vec2 uv_map = vec2(1.0, 0.0);
uniform vec3 origin;
uniform vec2 size = vec2(1.0, 1.0);
uniform vec4 rects[8];
uniform float strengths[8];
uniform int count = 0;
uniform vec3 tint : source_color = vec3(0.6, 0.66, 0.68);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float strength = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= count) {
			break;
		}
		vec4 r = rects[i];
		float d = min(min(wpos.x - r.x, r.z - wpos.x), min(wpos.z - r.y, r.w - wpos.z));
		strength = max(strength, strengths[i] * smoothstep(0.0, 0.35, d));
	}
	if (strength <= 0.001) {
		discard;
	}
	// The camera ray, mirrored off the water, meets the card's plane at `hit`.
	vec3 dir = wpos - CAMERA_POSITION_WORLD;
	dir.y = -dir.y;
	if (dir.z > -0.001) {
		discard;
	}
	float s = (origin.z - wpos.z) / dir.z;
	if (s <= 0.0) {
		discard;
	}
	vec3 hit = wpos + dir * s;
	float wob = sin(wpos.z * 9.0 + TIME * 2.3) * 0.03 + sin(wpos.x * 4.0 - TIME * 1.7) * 0.02;
	float u = (hit.x + wob - origin.x) / size.x + 0.5;
	float v = 1.0 - (hit.y - origin.y) / size.y;
	if (u < 0.0 || u > 1.0 || v < 0.0 || v > 1.0 || hit.y < 0.0) {
		discard;
	}
	vec4 c = texture(art, vec2(uv_map.y + u * uv_map.x, v));
	if (c.a < 0.5) {
		discard;
	}
	float fade = 1.0 - smoothstep(0.0, 1.0, (hit.y - max(origin.y, 0.0)) / size.y) * 0.55;
	ALBEDO = c.rgb * tint;
	ALPHA = strength * fade;
}
"""

static var _water_shader: Shader
static var _reflection_shader: Shader
static var _ring: Texture2D
static var _noise_surface: Texture2D

var area   # area.gd, for depth lookups that include wade actors
## Logic zones: [{"rect": Rect2 (x, z, w, d), "deep": bool}]
var zones: Array = []
## Everything that looks like water (zones that draw, flat water pieces):
## [{"rect": Rect2, "strength": reflection alpha}]
var surfaces: Array = []
var tint := Color("adbab6")
var sky := Color("a9b5bb")
var sky_energy := 0.5
## Random ripples (drips from the roof, rain) on water near the camera.
var drips := false
## Set by the area when it has deep-water actors ("requires": "wade").
var wade_actors := false

var _walkers: Array = []     # [{"node", "kind", "depth", "clock", "reflection", "sink"}]
var _statics: Array = []     # [{"card", "reflection"}]
var _ripples: Array = []     # [{"mesh", "life", "size", "strength"}]
var _next_ripple := 0
var _bursts: Array = []      # CPUParticles3D pool
var _drip_clock := 0.0
var _flat_count := 0


## zones_data: the area's "water" list. p: the backdrop preset (water colours).
func setup(owner_area, zones_data: Array, p: Dictionary) -> void:
	area = owner_area
	tint = Color(str(p.get("water_tint", "adbab6")))
	sky = Color(str(p.get("water_sky", p.get("horizon", "a9b5bb"))))
	sky_energy = float(p.get("water_sky_energy", 0.5))
	drips = p.get("drips", false)
	for z in zones_data:
		if not (z is Dictionary):
			continue
		var xs: Array = z.get("x", [0, 0])
		var zs: Array = z.get("z", [0, 0])
		var rect := Rect2(minf(float(xs[0]), float(xs[1])), minf(float(zs[0]), float(zs[1])),
			absf(float(xs[1]) - float(xs[0])), absf(float(zs[1]) - float(zs[0])))
		var deep := str(z.get("depth", "deep")) == "deep"
		zones.append({"rect": rect, "deep": deep})
		if z.get("draw", true):
			_draw_surface(rect, deep, str(z.get("art", "")), 0.024 if deep else 0.02, true)
	for i in RIPPLES:
		var mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		mesh.mesh = plane
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_texture = _ring_texture()
		material.albedo_color = Color(sky.lightened(0.35), 0.0)
		material.render_priority = 2
		material.no_depth_test = false
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visible = false
		add_child(mesh)
		_ripples.append({"mesh": mesh, "life": 1.0, "size": 1.0, "strength": 0.0})


# --- what's where ------------------------------------------------------------------------

## "deep", "shallow" or "" for a point, from the zones alone.
func depth_at(pos: Vector3) -> String:
	var found := ""
	for zone in zones:
		if (zone.rect as Rect2).has_point(Vector2(pos.x, pos.z)):
			if zone.deep:
				return "deep"
			found = "shallow"
	return found


func is_deep(pos: Vector3) -> bool:
	return depth_at(pos) == "deep"


## Walking speed multiplier at a point (deep only matters for those who wade).
func speed_scale(pos: Vector3) -> float:
	match depth_at(pos):
		"deep":
			return DEEP_SLOW
		"shallow":
			return SHALLOW_SLOW
	return 1.0


func _on_surface(pos: Vector3) -> bool:
	for s in surfaces:
		if (s.rect as Rect2).has_point(Vector2(pos.x, pos.z)):
			return true
	return false


# --- the water itself ------------------------------------------------------------------------

## A water plane over rect (x, z, w, d) at height y, with a soft shoreline;
## blob: an irregular oval puddle inside the rect instead.
func _draw_surface(rect: Rect2, deep: bool, art: String, y: float, shore: bool, blob := false) -> void:
	var margin := 0.7 if shore else 0.0
	var plane := PlaneMesh.new()
	plane.size = rect.size + Vector2(margin, margin) * 2.0
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.position = Vector3(rect.get_center().x, y, rect.get_center().y)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = _shader("water")
	var picked := _surface_texture(art)
	material.set_shader_parameter("surface", picked[0])
	material.set_shader_parameter("tile", picked[1])
	material.set_shader_parameter("rect", Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	material.set_shader_parameter("tint", (tint if deep else tint.lightened(0.25)))
	material.set_shader_parameter("sky", sky)
	material.set_shader_parameter("sky_energy", sky_energy if deep else sky_energy * 0.8)
	material.set_shader_parameter("opacity", 0.93 if deep else 0.6)
	material.set_shader_parameter("shore", 1.0 if shore else 0.0)
	material.set_shader_parameter("blob", 1.0 if blob else 0.0)
	material.render_priority = 1 if deep else 0
	mesh.material_override = material
	add_child(mesh)
	# Reflections clip to rects: for a puddle, the box inside its oval.
	var mirror := rect.grow_individual(-rect.size.x * 0.17, -rect.size.y * 0.17, -rect.size.x * 0.17, -rect.size.y * 0.17) if blob else rect
	surfaces.append({"rect": mirror, "strength": 0.5 if deep else 0.3})


## [texture, tile metres] for a water art name, with fallbacks.
func _surface_texture(art: String) -> Array:
	var names := ([art] if art != "" else []) + SURFACE_ART
	for name in names:
		var info: Dictionary = DB.art(name)
		var file := str(info.get("file", ""))
		if file != "" and ResourceLoader.exists(file):
			var tile_spec = info.get("tile", info.get("height", 4.0))
			var tile := float(info.get("height", 4.0)) if tile_spec is bool else float(tile_spec)
			return [load(file), maxf(tile, 0.5)]
	if _noise_surface == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, Color("26332f"))
		ramp.set_color(1, Color("6b7d74"))
		var texture := NoiseTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.seamless = true
		texture.noise = noise
		texture.color_ramp = ramp
		texture.generate_mipmaps = true
		_noise_surface = texture
	return [_noise_surface, 4.0]


## A piece laid on the ground ("flat": true). Water art gets the water shader
## and counts as a (cosmetic) water surface; anything else is a flat cutout.
## size [w, d] defaults to the art's own proportions; "tile" repeats it.
func add_flat(piece: Dictionary, visible_now: bool) -> Node3D:
	var art := str(piece.get("art", ""))
	var info: Dictionary = DB.art(art)
	var pos: Array = piece.get("pos", [0, 0])
	_flat_count += 1
	var y := 0.008 + 0.002 * (_flat_count % 5)
	if art.contains("water") or info.get("water", false) or piece.get("water", false):
		var sz: Array = piece.get("size", [4.0, 4.0])
		var rect := Rect2(float(pos[0]) - float(sz[0]) / 2.0, float(pos[1]) - float(sz[1]) / 2.0, float(sz[0]), float(sz[1]))
		var before := get_child_count()
		_draw_surface(rect, str(piece.get("depth", "deep")) == "deep", art, y + 0.01, piece.get("shore", true), piece.get("shape", "puddle") != "rect")
		var node: Node3D = get_child(before)
		node.visible = visible_now
		return node
	var card := Card.new()
	card.setup(art, float(piece.get("height", 0.0)), 2.0, true)
	if card.mesh == null:
		return card
	var quad := card.mesh.mesh as QuadMesh
	var size := Vector2(quad.size.x, quad.size.y)
	if piece.has("size"):
		size = Vector2(float(piece.size[0]), float(piece.size[1]))
	quad.size = size
	quad.center_offset = Vector3.ZERO
	card.mesh.rotation_degrees = Vector3(-90, 0, 0)
	card.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tile_spec = piece.get("tile", info.get("tile", 0.0))
	var tile := 0.0
	if tile_spec is bool:
		tile = float(info.get("height", 4.0)) if tile_spec else 0.0
	else:
		tile = float(tile_spec)
	card.set_mirrored(piece.get("mirror", false))
	if tile > 0.0:
		# After mirroring: that sets the u scale's sign, tiling multiplies it.
		var material := card.mesh.material_override as StandardMaterial3D
		material.uv1_scale = Vector3(material.uv1_scale.x * size.x / tile, size.y / tile, 1)
		material.texture_repeat = true
	card.position = Vector3(float(pos[0]), y, float(pos[1]))
	card.visible = visible_now
	add_child(card)
	return card


# --- people and things in the water --------------------------------------------------------

## Follow a walker (anything with a `card`): kind "player", "follower", "enemy".
func track(node: Node3D, kind: String) -> void:
	_walkers.append({"node": node, "kind": kind, "depth": "", "clock": 0.0, "reflection": null, "sink": 0.0})


func untrack(node: Node3D) -> void:
	for w in _walkers.duplicate():
		if w.node == node:
			if w.reflection != null and is_instance_valid(w.reflection):
				w.reflection.queue_free()
			_walkers.erase(w)


## A standing piece that may be mirrored in the water (static: built once).
func add_reflector(card: Node3D) -> void:
	if surfaces.is_empty() or _statics.size() >= MAX_STATIC_REFLECTIONS or not "mesh" in card or card.mesh == null:
		return
	var reach := _reach(card.global_position.z if card.is_inside_tree() else card.position.z, card.height)
	var box := Rect2(card.position.x - card.width / 2.0 - 2.0, card.position.z, card.width + 4.0, reach)
	var hits := false
	for s in surfaces:
		if (s.rect as Rect2).intersects(box):
			hits = true
	if not hits:
		return
	var reflection := _reflection_quad()
	_statics.append({"card": card, "reflection": reflection, "reach": reach})
	_update_reflection(reflection, card, reach, true)


## How far towards the camera a card's reflection can reach on the water.
func _reach(z: float, height: float) -> float:
	var cam_z := 9.0
	var cam_h := 2.6
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		cam_z = camera.global_position.z
		cam_h = maxf(0.5, camera.global_position.y)
	var dist := maxf(1.0, cam_z - z)
	return clampf(dist * height / (cam_h + height) + 0.5, 1.0, 12.0)


func _reflection_quad() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	mesh.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = _shader("reflection")
	material.render_priority = 3
	var rects := PackedVector4Array()
	var strengths := PackedFloat32Array()
	for s in surfaces.slice(0, 8):
		var r: Rect2 = s.rect
		rects.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		strengths.append(float(s.strength))
	while rects.size() < 8:
		rects.append(Vector4.ZERO)
		strengths.append(0.0)
	material.set_shader_parameter("rects", rects)
	material.set_shader_parameter("strengths", strengths)
	material.set_shader_parameter("count", mini(surfaces.size(), 8))
	material.set_shader_parameter("tint", tint.darkened(0.3).lerp(Color.WHITE, 0.2))
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh


## Points the reflection quad at its card: texture, frame, size and base.
func _update_reflection(reflection: MeshInstance3D, card: Node3D, reach: float, full := false) -> void:
	var mesh: MeshInstance3D = card.mesh
	var quad := mesh.mesh as QuadMesh
	var basis := mesh.global_transform.basis if mesh.is_inside_tree() else card.transform.basis * mesh.transform.basis
	var origin := (mesh.global_position if mesh.is_inside_tree() else card.position + mesh.position)
	origin.y += quad.center_offset.y - quad.size.y / 2.0
	var width := quad.size.x * basis.x.length()
	var material := reflection.material_override as ShaderMaterial
	var source := mesh.material_override as StandardMaterial3D
	if full or material.get_shader_parameter("art") != source.albedo_texture:
		material.set_shader_parameter("art", source.albedo_texture)
	material.set_shader_parameter("uv_map", Vector2(source.uv1_scale.x, source.uv1_offset.x))
	material.set_shader_parameter("origin", origin)
	material.set_shader_parameter("size", Vector2(maxf(width, 0.01), quad.size.y))
	reflection.position = Vector3(origin.x, 0.04, origin.z + reach / 2.0)
	reflection.scale = Vector3(width + 4.0, 1.0, reach)


func _process(delta: float) -> void:
	if zones.is_empty() and surfaces.is_empty() and not wade_actors:
		return   # a dry area: nothing to do
	for w in _walkers:
		_update_walker(w, delta)
	for s in _statics:
		var card: Node3D = s.card
		s.reflection.visible = is_instance_valid(card) and card.is_visible_in_tree()
		if s.reflection.visible and card.scale != Vector3.ONE:
			_update_reflection(s.reflection, card, s.reach)
	for r in _ripples:
		if r.life >= 1.0:
			continue
		r.life = minf(1.0, r.life + delta / 1.1)
		var k: float = r.life
		var mesh: MeshInstance3D = r.mesh
		var s: float = r.size * (0.25 + 0.75 * sqrt(k))
		mesh.scale = Vector3(s, 1, s * 0.92)
		(mesh.material_override as StandardMaterial3D).albedo_color.a = r.strength * (1.0 - k) * (1.0 - k)
		mesh.visible = k < 1.0
	if drips and not surfaces.is_empty():
		_drip_clock -= delta
		if _drip_clock <= 0.0:
			_drip_clock = randf_range(0.15, 0.55)
			var camera := get_viewport().get_camera_3d()
			if camera != null:
				var p := Vector3(camera.global_position.x + randf_range(-9, 9), 0, randf_range(-6, 3))
				if depth_at(p) != "" or _on_surface(p):
					ripple(p, randf_range(0.35, 0.7), 0.5)


func _update_walker(w: Dictionary, delta: float) -> void:
	var node: Node3D = w.node
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var card = node.get("card")
	if card == null or card.mesh == null:
		return
	var riding: bool = node.position.y > 0.2
	var depth := ""
	if node.visible and not riding:
		depth = area.water_depth(node.position) if area != null else depth_at(node.position)
		if depth == "" and _on_surface(node.position):
			depth = "surface"
	var moving: bool = node.get("moving") if "moving" in node else false
	if not "moving" in node and "_last" in w:
		moving = node.position.distance_to(w._last) > 0.004
	w["_last"] = node.position
	if depth != "" and w.depth == "" and node.visible:
		burst(node.position + Vector3(0, 0.05, 0.1), "splash")
		if w.kind == "player":
			Audio.sfx("splash")
	w.depth = depth
	if "step_sound" in node:
		node.step_sound = "wade" if depth != "" else "step"
	# Knee-deep: the card sinks below the surface (the ground hides the rest).
	var scale_h: float = card.height / 2.8
	var want := 0.0
	if depth == "deep":
		want = -SINK_DEEP * clampf(scale_h, 0.5, 1.2)
	elif depth == "shallow":
		want = -SINK_SHALLOW
	w.sink = move_toward(w.sink, want, delta * 1.6)
	card.mesh.position.y = w.sink
	if depth != "":
		w.clock -= delta
		if w.clock <= 0.0:
			w.clock = 0.26 if moving else 1.1
			var size: float = clampf(card.width * 0.9, 0.6, 1.8) * (1.0 if moving else 0.8)
			ripple(node.position + Vector3(0, 0, 0.05), size, 0.55 if depth == "deep" else 0.4)
	# The reflection follows while the walker is anywhere near water.
	var reach := _reach(node.position.z, card.height)
	var box := Rect2(node.position.x - 3.0, node.position.z, 6.0, reach)
	var near := false
	if node.is_visible_in_tree():
		for s in surfaces:
			if (s.rect as Rect2).intersects(box):
				near = true
				break
	if near and w.reflection == null:
		w.reflection = _reflection_quad()
	if w.reflection != null:
		w.reflection.visible = near
		if near:
			_update_reflection(w.reflection, card, reach)


# --- ripples and bursts --------------------------------------------------------------------

## A ring spreading on the water at pos.
func ripple(pos: Vector3, size := 1.0, strength := 0.5) -> void:
	var r: Dictionary = _ripples[_next_ripple]
	_next_ripple = (_next_ripple + 1) % _ripples.size()
	r.life = 0.0
	r.size = size
	r.strength = strength
	var mesh: MeshInstance3D = r.mesh
	mesh.position = Vector3(pos.x, 0.045, pos.z)
	mesh.scale = Vector3(size * 0.25, 1, size * 0.25)
	mesh.visible = true


## A one-shot spray: "splash" (water droplets) or "dirt" (clods from digging).
func burst(pos: Vector3, kind := "splash") -> void:
	var emitter: CPUParticles3D = null
	for e in _bursts:
		if not e.emitting and e.get_meta("kind") == kind:
			emitter = e
			break
	if emitter == null:
		emitter = _make_burst(kind)
	emitter.position = pos
	emitter.restart()


func _make_burst(kind: String) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.set_meta("kind", kind)
	emitter.one_shot = true
	emitter.emitting = false
	emitter.explosiveness = 0.92
	emitter.local_coords = false
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	emitter.direction = Vector3(0, 1, 0)
	emitter.gravity = Vector3(0, -9.8, 0)
	if kind == "dirt":
		emitter.amount = 22
		emitter.lifetime = 0.8
		emitter.spread = 55.0
		emitter.initial_velocity_min = 2.2
		emitter.initial_velocity_max = 4.2
		quad.size = Vector2(0.09, 0.08)
		emitter.color = Color("5b4532")
		emitter.scale_amount_min = 0.6
		emitter.scale_amount_max = 1.6
	else:
		emitter.amount = 14
		emitter.lifetime = 0.55
		emitter.spread = 28.0
		emitter.initial_velocity_min = 1.4
		emitter.initial_velocity_max = 2.6
		quad.size = Vector2(0.035, 0.05)
		material.albedo_texture = _drop_texture()
		emitter.color = Color(sky.lightened(0.45), 0.7)
		emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		emitter.emission_sphere_radius = 0.25
	quad.material = material
	emitter.mesh = quad
	add_child(emitter)
	_bursts.append(emitter)
	return emitter


# --- shared resources -----------------------------------------------------------------------

static func _shader(which: String) -> Shader:
	if which == "water":
		if _water_shader == null:
			_water_shader = Shader.new()
			_water_shader.code = WATER_SHADER
		return _water_shader
	if _reflection_shader == null:
		_reflection_shader = Shader.new()
		_reflection_shader.code = REFLECTION_SHADER
	return _reflection_shader


## A soft round drop, for splashes.
static func _drop_texture() -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
			image.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d * d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


## A soft white ring on transparent, for ripples.
static func _ring_texture() -> Texture2D:
	if _ring != null:
		return _ring
	var n := 96
	var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			var a := clampf(1.0 - absf(d - 0.8) / 0.12, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			image.set_pixel(x, y, Color(1, 1, 1, a))
	image.generate_mipmaps()
	_ring = ImageTexture.create_from_image(image)
	return _ring
