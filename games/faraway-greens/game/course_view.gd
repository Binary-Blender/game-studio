extends Node3D
## Draws one course: sky and sun, the land, water, everything growing on it, the rails,
## and each hole's flag, ring and toys. Reads the sim's Course; never changes it.

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")
const Plants := preload("res://game/plants.gd")
const Toys := preload("res://sim/toys.gd")

const TILE := 64.0
const FIELD := 54.0              # the standing grass covers a square this wide, ahead of the camera
const CLUMPS := 11500
## How the realistic trees are coloured: [one tree, another, bark, bars on the bark, sway].
const TREES := {
	"pine_a": [Color(1.05, 1.1, 0.9), Color(1.4, 1.36, 1.05), Color(0.31, 0.24, 0.19), false, 0.6],
	"pine_b": [Color(1.1, 1.2, 0.92), Color(1.5, 1.44, 1.0), Color(0.33, 0.26, 0.2), false, 0.6],
	"birch": [Color(0.72, 0.78, 0.4), Color(1.0, 0.8, 0.3), Color(0.8, 0.78, 0.73), true, 1.2],
}
const TREE_NEAR := 78.0         # past this, and for every shadow, the simpler tree
const LODS := [[64, 0.0, 120.0], [32, 120.0, 260.0], [16, 260.0, 0.0]]   # quads, from, to
## kind: [seen from (m), casts a shadow, sway, leafiness, tint spread, glow]
const KINDS := {
	"pine_a": [0.0, true, 0.6, 1.0, 0.2, 0.0], "pine_b": [0.0, true, 0.6, 1.0, 0.25, 0.0], "birch": [0.0, true, 1.2, 1.0, 0.25, 0.0],
	"palm_a": [0.0, true, 2.4, 1.0, 0.15, 0.0], "palm_b": [0.0, true, 2.2, 1.0, 0.15, 0.0], "bush": [420.0, true, 0.5, 1.0, 0.3, 0.0],
	"rock_a": [500.0, true, 0.0, 0.0, 0.15, 0.0], "rock_b": [600.0, true, 0.0, 0.0, 0.15, 0.0],
	"moonrock_a": [420.0, true, 0.0, 0.0, 0.15, 0.0], "moonrock_b": [700.0, true, 0.0, 0.0, 0.15, 0.0],
	"crystal": [600.0, false, 0.0, 0.0, 0.1, 0.9],
	"flowers": [120.0, false, 1.0, 1.0, 0.1, 0.0], "tuft": [75.0, false, 1.3, 1.0, 0.3, 0.0],
}

var course: Course
var theme := {}
var environment: Environment
var sun: DirectionalLight3D
var toy_views: Array = []          # [{toy, parts}] for the hole being played
var ring: Node3D
var flags: Array[Node3D] = []

var _clouds: Array[MeshInstance3D] = []
var _small: Array[GeometryInstance3D] = []   # grass and flowers, for the picture setting
var _well_spin := 0.0
var _grass: MultiMeshInstance3D


func build(course_: Course) -> void:
	course = course_
	theme = Look.THEMES[course.spec.theme]
	_sky()
	_land()
	if course.has_water:
		_water()
	_planting()
	_props()
	for i in course.holes.size():
		_rails(i)
		_cup(i)
		_tee(i)
		_toys(i)
	_ring()
	_make_clouds()
	course.done_reading()


# --- sky and light ----------------------------------------------------------------------------

func _sky() -> void:
	var s: Array = course.spec.sun
	var to_sun := Vector3(s[0], s[1], s[2]).normalized()
	sun = DirectionalLight3D.new()
	sun.light_color = theme.sun
	sun.light_energy = theme.sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_normal_bias = 1.6
	sun.shadow_bias = 0.06
	sun.light_angular_distance = 0.0
	add_child(sun)
	sun.look_at_from_position(to_sun * 100.0, Vector3.ZERO)

	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.sky_material = Look.shader("sky", {
		"top": theme.sky_top, "middle": theme.sky_middle, "horizon": theme.sky_horizon, "ground": theme.sky_ground,
		"sun_tint": theme.sun, "wisps": theme.wisps, "space": course.spec.theme == "lunar", "noise_map": Look.noise(),
	})
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	if course.spec.theme == "lunar":
		# Earthlight: a faint blue fill, or the shadows are pure black.
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.62, 0.7, 0.9)
	else:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = theme.ambient
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 5.0
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.15
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if course.spec.theme != "lunar" else Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.ssao_enabled = true
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.6
	environment.adjustment_enabled = true
	environment.adjustment_saturation = theme.get("saturation", 1.12)
	environment.adjustment_contrast = 1.04
	if theme.fog_density > 0.0:
		environment.fog_enabled = true
		environment.fog_light_color = theme.fog
		environment.fog_density = theme.fog_density
		environment.fog_aerial_perspective = theme.fog_aerial
		environment.fog_sun_scatter = theme.fog_sun
		environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _make_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(course.spec.seed)
	var s: Array = course.spec.sun
	var m := Look.shader("cloud", {"sun": Vector3(s[0], s[1], s[2]), "bright": Color(1.0, 0.99, 0.96), "dim": (theme.sky_middle as Color).lerp(Color.WHITE, 0.45)})
	for i in int(theme.clouds):
		var c := MeshInstance3D.new()
		c.mesh = Look.mesh("cloud_a" if i % 2 == 0 else "cloud_b")
		c.material_override = m
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := rng.randf() * TAU
		var r := rng.randf_range(380.0, 1500.0)
		var size := rng.randf_range(38.0, 95.0) * (0.6 + r / 1500.0)
		c.position = Vector3(cos(a) * r, rng.randf_range(150.0, 330.0), sin(a) * r)
		c.rotation.y = rng.randf() * TAU
		c.scale = Vector3(size, size * rng.randf_range(0.45, 0.7), size)
		add_child(c)
		_clouds.append(c)


# --- land and water ------------------------------------------------------------------------------

func _texture(name: String, size: int, format: Image.Format, mips: bool) -> ImageTexture:
	var img := Image.create_from_data(size, size, false, format, course.section(name))
	if mips:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _land() -> void:
	var far_half: float = course.header.far_half
	var far_n := int(far_half * 2.0 / float(course.header.far_step)) + 1
	var height := _texture("height", course.n, Image.FORMAT_RF, false)
	var far_height := _texture("far_height", far_n, Image.FORMAT_RF, false)
	var shared := {"noise_map": Look.noise(), "theme": theme.index, "water_level": course.water, "sdf_range": course.sdf_range, "snow_line": theme.snow_line, "trim": theme.trim, "trim_glow": theme.trim_glow}
	for key: String in ["grass_low", "grass_high", "fairway_a", "fairway_b", "green_a", "green_b", "rock_a", "rock_b", "sand_a", "top_a"]:
		shared[key] = theme[key]
	var real: bool = theme.get("real", false)
	if real:
		shared.erase("theme")
		shared.erase("trim_glow")
		shared["ground_colour"] = Look.ground(true)
		shared["ground_shape"] = Look.ground(false)
	var kind := "land_real" if real else "land"
	var near := Look.shader(kind, shared)
	near.set_shader_parameter("height_map", height)
	near.set_shader_parameter("light_map", _texture("light", course.n, Image.FORMAT_RGBA8, true))
	near.set_shader_parameter("edge_map", _texture("edges", course.n, Image.FORMAT_RGBA8, false))
	var far := Look.shader(kind, shared)
	far.set_shader_parameter("height_map", far_height)
	far.set_shader_parameter("light_map", _texture("far_light", far_n, Image.FORMAT_RGBA8, true))
	far.set_shader_parameter("far_land", true)
	far.set_shader_parameter("half_size", far_half)
	far.set_shader_parameter("samples", float(far_n))
	if real:
		_standing_grass(near)
	set_meta("height", height)
	set_meta("far_height", far_height)
	set_meta("far_n", far_n)

	var grids: Array[ArrayMesh] = []
	for lod: Array in LODS:
		grids.append(_grid(TILE, lod[0], 3.0))
	var tiles := int(course.half * 2 / TILE)
	for tz in tiles:
		for tx in tiles:
			var corner := Vector3(tx * TILE - course.half, 0, tz * TILE - course.half)
			var low := 1e9
			var high := -1e9
			for z in range(0, 65, 8):
				for x in range(0, 65, 8):
					var h := course.height(corner.x + x, corner.z + z)
					low = minf(low, h)
					high = maxf(high, h)
			for i in LODS.size():
				var m := _tile(grids[i], near, corner, AABB(Vector3(0, low - 6.0, 0), Vector3(TILE, high - low + 12.0, TILE)))
				m.visibility_range_begin = LODS[i][1]
				m.visibility_range_end = LODS[i][2]
				# The bake already has the land's own shade (light_map), so it needn't cast.
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The backdrop: twelve tiles by twelve, leaving out the middle four, where the near land is.
	var far_tile := far_half * 2.0 / 12.0
	var fine := _grid(far_tile, 32, 30.0)
	for tz in 12:
		for tx in 12:
			if tx in [5, 6] and tz in [5, 6]:
				continue
			var corner := Vector3(tx * far_tile - far_half, 0, tz * far_tile - far_half)
			var m := _tile(fine, far, corner, AABB(Vector3(0, -60, 0), Vector3(far_tile, 760, far_tile)))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Grass that stands up round the camera, matched to the land under it.
func _standing_grass(land: ShaderMaterial) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Plants.mesh("clump")
	mm.instance_count = CLUMPS
	for i in CLUMPS:
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(turn, Vector3(rng.randf() * FIELD, 0, rng.randf() * FIELD)))
	_grass = MultiMeshInstance3D.new()
	_grass.name = "Grass"
	_grass.multimesh = mm
	var m := Look.shader("grass", {"field": FIELD})
	for key: String in ["height_map", "light_map", "edge_map", "noise_map", "sdf_range", "water_level", "snow_line", "grass_low", "grass_high", "rock_b"]:
		m.set_shader_parameter(key, land.get_shader_parameter(key))
	_grass.material_override = m
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves every clump, so the box has to be wherever the camera could look.
	_grass.custom_aabb = AABB(Vector3(-course.half, -100, -course.half), Vector3(course.half * 2, 600, course.half * 2))
	add_child(_grass)


func _tile(grid: Mesh, m: Material, at: Vector3, box: AABB) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = grid
	node.material_override = m
	node.position = at
	node.custom_aabb = box
	add_child(node)
	return node


## A flat square of quads with a hanging edge (y < 0), which hides the cracks where tiles
## of different detail meet.
func _grid(size: float, quads: int, skirt: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	var side := quads + 3
	for z in side:
		for x in side:
			var gx := clampi(x - 1, 0, quads)
			var gz := clampi(z - 1, 0, quads)
			var hang := x == 0 or z == 0 or x == side - 1 or z == side - 1
			verts.append(Vector3(gx * size / quads, -skirt if hang else 0.0, gz * size / quads))
	for z in side - 1:
		for x in side - 1:
			var i := z * side + x
			index.append_array([i, i + 1, i + side, i + 1, i + side + 1, i + side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _water() -> void:
	var m := Look.shader("water", {
		"noise_map": Look.noise(), "height_map": get_meta("height"), "far_height_map": get_meta("far_height"),
		"half_size": float(course.half), "samples": float(course.n), "far_half": float(course.header.far_half), "far_samples": float(get_meta("far_n")),
		"shallow": theme.shallow, "middle": theme.middle, "deep": theme.deep, "clear_depth": theme.clear_depth, "wave": theme.wave,
	})
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 9000) if course.spec.theme == "tropic" else Vector2(3800, 3800)
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = plane
	node.material_override = m
	node.position.y = course.water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- everything standing on it ------------------------------------------------------------------------

func _planting() -> void:
	for kind: String in course.header.scatter:
		var k: Array = KINDS[kind]
		var real: bool = theme.get("real", false)
		if real and kind == "tuft":
			continue                   # the standing grass does this better
		var data := course.section("scatter_" + kind).to_float32_array()
		var m := Look.shader("nature", {"sway": k[2], "leaf": k[3], "tint_spread": k[4], "glow": k[5], "petals": kind == "flowers"})
		if kind == "tuft":
			m.set_shader_parameter("tint", theme.tuft)
			m.set_shader_parameter("upright", 0.9)
		if kind == "flowers":
			m.set_shader_parameter("upright", 0.7)
		if k[0] > 0.0:
			m.set_shader_parameter("fade_from", k[0])
		var shape: Mesh = Look.mesh(kind)
		if real and TREES.has(kind):
			var t: Array = TREES[kind]
			shape = Plants.mesh(kind)
			m = Look.shader("tree", {"leaves": Look.leaves(), "tint_a": t[0], "tint_b": t[1], "bark": t[2], "banded": t[3], "sway": t[4]})
		elif real and kind.begins_with("rock"):
			m = Look.shader("stone", {"ground_colour": Look.ground(true), "rock_a": theme.rock_a, "rock_b": theme.rock_b, "moss": theme.grass_low})
		elif real and kind == "flowers":
			m.set_shader_parameter("size", 0.6)
		for group: Array in course.header.scatter[kind]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = shape
			mm.instance_count = int(group[2])
			mm.buffer = data.slice(int(group[1]) * 12, (int(group[1]) + int(group[2])) * 12)
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = m
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k[0] > 0.0:
				node.visibility_range_end = k[0] + 46.0      # measured to the tile's middle
			add_child(node)
			if real and TREES.has(kind):
				_simpler_tree(node, Plants.mesh(kind + "_far"))
			if kind in ["tuft", "flowers"]:
				_small.append(node)


## The same trees again with a quarter of the leaves: what you see far off, and what casts
## the shadow close up.
func _simpler_tree(near: MultiMeshInstance3D, shape: Mesh) -> void:
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.visibility_range_end = TREE_NEAR
	for shadow: bool in [false, true]:
		var node := near.duplicate() as MultiMeshInstance3D
		node.multimesh = near.multimesh.duplicate()
		node.multimesh.mesh = shape
		node.visibility_range_begin = 0.0 if shadow else TREE_NEAR
		node.visibility_range_end = 0.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _props() -> void:
	for p: Dictionary in course.spec.get("props", []):
		var node := Look.model(p.model)
		var at := course.on_ground(float(p.at[0]), float(p.at[1]))
		if p.get("float", false):
			at.y = course.water
			node.set_meta("bob", at.x)
			node.add_to_group("bobbing")
		node.position = at
		node.rotation.y = deg_to_rad(float(p.yaw))
		add_child(node)


func _rails(hole: int) -> void:
	for line: Array in course.rails(hole):
		var points := PackedVector3Array()
		for p: Array in line:
			points.append(Vector3(p[0], p[1], p[2]))
		var node := MeshInstance3D.new()
		node.mesh = tube(points, 0.42, 10)
		node.material_override = Look.mat(theme.rail)
		add_child(node)


## A round bar through some points, with rounded-off ends.
static func tube(points: PackedVector3Array, radius: float, sides: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var rows: Array = []        # [centre, radius, tangent]
	var n := points.size()
	for i in n:
		var t := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		if i == 0:
			rows.append([points[0] - t * radius * 0.9, 0.02, t])
			rows.append([points[0] - t * radius * 0.6, radius * 0.75, t])
		rows.append([points[i], radius, t])
		if i == n - 1:
			rows.append([points[i] + t * radius * 0.6, radius * 0.75, t])
			rows.append([points[i] + t * radius * 0.9, 0.02, t])
	for r: Array in rows:
		var t: Vector3 = r[2]
		var a := t.cross(Vector3.UP).normalized()
		var b := a.cross(t)
		for k in sides:
			var out := a * cos(k * TAU / sides) + b * sin(k * TAU / sides)
			verts.append(r[0] + out * float(r[1]))
			normals.append(out)
	for i in rows.size() - 1:
		for k in sides:
			var p := i * sides + k
			var q := i * sides + (k + 1) % sides
			index.append_array([p, q, p + sides, q, q + sides, p + sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _cup(hole: int) -> void:
	var at := course.cup(hole)
	var up := course.normal(at.x, at.z)
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var tilt := Node3D.new()
	tilt.quaternion = Quaternion(Vector3.UP, up)
	root.add_child(tilt)
	for layer: Array in [[Defs.CUP_R + 0.16, 0.035, Color(1, 1, 1)], [Defs.CUP_R, 0.05, Color(0.015, 0.02, 0.02)]]:
		var disc := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = layer[0]
		shape.bottom_radius = layer[0]
		shape.height = 0.02
		shape.radial_segments = 40
		disc.mesh = shape
		var m := StandardMaterial3D.new()
		m.albedo_color = layer[2]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc.material_override = m
		disc.position.y = layer[1]
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(disc)
	var pole := Look.model("flag")
	root.add_child(pole)
	var cloth := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(3.2, 1.9)
	sheet.subdivide_width = 10
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.center_offset = Vector3(1.65, 6.6, 0)
	cloth.mesh = sheet
	cloth.material_override = Look.shader("flag", {"colour": Color(0.95, 0.16, 0.1), "number": hole})
	pole.add_child(cloth)
	var w: Array = course.holes[hole].wind
	pole.rotation.y = -atan2(w[1], w[0]) if Vector2(w[0], w[1]).length() > 0.01 else 0.6
	flags.append(pole)


func _tee(hole: int) -> void:
	var at := course.tee(hole) - Vector3(0, Defs.BALL_R, 0)
	var next := course.route(hole)[1]
	var dir := Vector3(next.x - at.x, 0, next.z - at.z).normalized()
	var side := dir.cross(Vector3.UP)
	for s: float in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.38
		ball.height = 0.76
		marker.mesh = ball
		marker.material_override = Look.mat("Red" if course.spec.theme != "lunar" else "Neon")
		marker.position = course.on_ground(at.x + side.x * s * 3.2, at.z + side.z * s * 3.2, 0.25)
		add_child(marker)


# --- toys ------------------------------------------------------------------------------------------------

func _toys(hole: int) -> void:
	for toy: Dictionary in course.toys(hole):
		var parts := {}
		var root := Node3D.new()
		root.transform = toy.frame
		add_child(root)
		if toy.kind != "rover":
			var body := Look.model(toy.kind)
			root.add_child(body)
			parts.body = body
		match toy.kind:
			"windmill":
				parts.sails = Look.model("mill_sails")
				parts.sails.position = Vector3(-Toys.MILL_FRONT, Toys.MILL_HUB, 0)
				root.add_child(parts.sails)
			"cannon":
				parts.barrel = Look.model("cannon_barrel")
				parts.barrel.position = Vector3(0, 4.0, 0)
				root.add_child(parts.barrel)
				var aim: Vector3 = toy.aim
				root.rotation = Vector3(0, -atan2(aim.z, aim.x), 0)
				parts.barrel.rotation.z = deg_to_rad(Toys.CANNON_LOFT)
			"rover":
				parts.body = Look.model("rover")
				root.add_child(parts.body)
			"well":
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(0.7, 0.4, 1.0)
				lamp.light_energy = 5.0
				lamp.omni_range = 45.0
				root.add_child(lamp)
			"lighthouse":
				parts.body.rotation.y = 2.2
		toy_views.append({"toy": toy, "parts": parts, "hole": hole})
	if course.spec.theme == "alpine" and hole == 2:
		_waterfall()


## A side stream dropping into the gorge, just up from the bridge.
func _waterfall() -> void:
	var x := 14.0
	var z := -118.0
	while course.height(x, z) > 24.0 and x < 40.0:
		x += 0.5
	var top := Vector3(x - 1.0, course.height(x - 1.0, z) + 0.2, z)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var rows := 14
	for i in rows + 1:
		var t := float(i) / rows
		var y := lerpf(top.y, course.water - 0.3, t * t * 0.9 + t * 0.1)
		var out := 1.0 + 7.5 * sqrt(t)
		for s in 2:
			verts.append(Vector3(top.x + out, y, z + (s * 2 - 1) * (3.4 + t * 1.6)))
			uvs.append(Vector2(s, t * 3.0))
		if i < rows:
			var k := i * 2
			index.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Look.shader("fall", {"noise_map": Look.noise()})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _ring() -> void:
	ring = Node3D.new()
	var hoop := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.7
	torus.outer_radius = 5.7
	torus.rings = 48
	torus.ring_segments = 12
	hoop.mesh = torus
	hoop.rotation.x = PI / 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.75, 0.2)
	m.metallic = 0.8
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1.0, 0.62, 0.1)
	m.emission_energy_multiplier = 0.9
	hoop.material_override = m
	ring.add_child(hoop)
	add_child(ring)
	ring.visible = false


func show_ring(hole: int, there: bool) -> void:
	var r: Array = course.holes[hole].ring
	ring.position = Vector3(r[0], r[1], r[2])
	ring.visible = there


# --- every frame --------------------------------------------------------------------------------------------

func animate(clock: float, delta: float) -> void:
	for v: Dictionary in toy_views:
		match v.toy.kind:
			"windmill": v.parts.sails.rotation.x = Toys.mill_angle(clock)
			"rover":
				var at := Toys.rover_at(v.toy, clock)
				var frame: Transform3D = v.toy.frame
				var ground := course.height(at.origin.x, at.origin.z)
				v.parts.body.transform = frame.affine_inverse() * Transform3D(at.basis, Vector3(at.origin.x, ground, at.origin.z))
			"well":
				v.parts.body.rotation.y += delta * 0.5
	if ring.visible:
		ring.rotation.y += delta * 0.9
	for c in _clouds:
		c.position.x += delta * 1.6
		if c.position.x > 1550.0:
			c.position.x -= 3100.0
	var t := Time.get_ticks_msec() / 1000.0
	for boat: Node3D in get_tree().get_nodes_in_group("bobbing"):
		var off: float = boat.get_meta("bob")
		boat.position.y = course.water + sin(t * 0.8 + off) * 0.18
		boat.rotation.z = sin(t * 0.6 + off) * 0.05


## 0 fast, 1 balanced, 2 best: what the picture setting changes in the world itself.
func set_picture(level: int) -> void:
	# The land carries its own baked occlusion, so SSAO only adds contact shade under props;
	# glow matters where things are lit up against the dark.
	environment.ssao_enabled = level >= 2
	environment.glow_enabled = level >= 2 or (level == 1 and course.spec.theme == "lunar")
	sun.directional_shadow_max_distance = [80.0, 130.0, 190.0][level]
	for node in _small:
		node.visible = level >= 1 or node.multimesh.mesh != Look.mesh("tuft")
	if _grass != null:
		_grass.multimesh.visible_instance_count = [CLUMPS / 3, CLUMPS, -1][level]
