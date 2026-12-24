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
## The scanned trees: [sheet, row in it, height, picture heights low and from above, reach,
## one tint, another, close-up mesh, its size]. Sizes make each as tall as what the ball hits.
const TREES := {
	"pine_a": ["tree", 0, 8.74, Vector2(9.549, 9.748), 2.8, Color(0.86, 1.0, 0.74), Color(1.06, 1.06, 0.74), "fir_a", 0.98],
	"pine_b": ["tree", 2, 7.68, Vector2(8.351, 8.378), 2.3, Color(0.9, 1.02, 0.74), Color(1.12, 1.1, 0.74), "fir_b", 0.84],
	"birch": ["tree", 4, 4.53, Vector2(7.643, 7.643), 2.6, Color(0.92, 1.0, 0.8), Color(1.3, 1.02, 0.62), "", 1.45],
	"quiver_a": ["desert", 0, 2.67, Vector2(2.875, 2.760), 0.08, Color(1, 1, 1), Color(1.1, 1.05, 0.9), "quiver_a", 2.6],
	"quiver_b": ["desert", 2, 1.42, Vector2(1.561, 1.631), 0.08, Color(1, 1, 1), Color(1.1, 1.05, 0.9), "quiver_b", 2.9],
	"shrub": ["desert", 4, 2.31, Vector2(2.946, 3.033), 0.08, Color(0.9, 1.0, 0.75), Color(1.25, 1.1, 0.8), "", 1.0],
}
const TREE_NEAR := 36.0         # nearer than this, a fir is a mesh; further, a picture of one
## Whose photographs a close-up mesh wears: [leaves, bark].
const WEAR := {"fir_a": ["fir_twigs", "fir_bark"], "fir_b": ["fir_twigs", "fir_bark"], "quiver_a": ["quiver_a_leaf", "quiver_a_bark"], "quiver_b": ["quiver_b_leaf", "quiver_b_leaf"]}
const TREE_MOST := 60           # of each kind, close up
const LODS := [[64, 0.0, 120.0], [32, 120.0, 260.0], [16, 260.0, 0.0]]   # quads, from, to
## kind: [seen from (m), casts a shadow, sway, leafiness, tint spread, glow]
const KINDS := {
	"pine_a": [0.0, true, 0.6, 1.0, 0.2, 0.0], "pine_b": [0.0, true, 0.6, 1.0, 0.25, 0.0], "birch": [0.0, true, 1.2, 1.0, 0.25, 0.0],
	"palm_a": [0.0, true, 2.4, 1.0, 0.15, 0.0], "palm_b": [0.0, true, 2.2, 1.0, 0.15, 0.0], "bush": [420.0, true, 0.5, 1.0, 0.3, 0.0],
	"rock_a": [500.0, true, 0.0, 0.0, 0.15, 0.0], "rock_b": [600.0, true, 0.0, 0.0, 0.15, 0.0],
	"quiver_a": [0.0, true, 0.0, 0.0, 0.1, 0.0], "quiver_b": [0.0, true, 0.0, 0.0, 0.1, 0.0], "shrub": [0.0, true, 0.0, 0.0, 0.1, 0.0],
	"cactus": [0.0, true, 0.0, 0.0, 0.2, 0.0],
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
var _grass: MultiMeshInstance3D
var _wood: Array = []             # [close-up node, every tree of its kind] for the scanned firs
var _wood_at := Vector3.INF       # where the camera was when the close-up trees were last chosen
var _scenery := PackedByteArray()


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
		"sun_tint": theme.sun, "wisps": theme.wisps, "noise_map": Look.noise(),
	})
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = theme.ambient
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 5.0
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.15
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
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
	var near: ShaderMaterial
	var far: ShaderMaterial
	if theme.get("real", false):
		var id: String = course.spec.id
		_scenery = FileAccess.get_file_as_bytes("res://data/courses/%s.scenery" % id).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var img := Image.create_from_data(far_n, far_n, false, Image.FORMAT_RF, _scenery.slice(8, 8 + far_n * far_n * 4))
		far_height = ImageTexture.create_from_image(img)
		for key: String in ["theme", "trim_glow", "snow_line", "top_a"]:
			shared.erase(key)
		shared["earth"] = theme.earth
		if theme.get("bare", false):
			shared["earth_layer"] = Look.SAND_LAYER
			shared["beds"] = Look.scenery(id, "beds")
			shared["banded"] = 1.0
		shared["ground_colour"] = Look.ground(true)
		shared["ground_shape"] = Look.ground(false)
		near = Look.shader("land_real", shared)
		near.set_shader_parameter("tone_map", Look.scenery(id, "near"))
		near.set_shader_parameter("light_map", Look.scenery(id, "near_lie"))
		far = Look.shader("far_land", {"ground_colour": Look.ground(true), "colour_map": Look.scenery(id, "far"), "lie_map": Look.scenery(id, "far_lie")})
	else:
		near = Look.shader("land", shared)
		near.set_shader_parameter("light_map", _texture("light", course.n, Image.FORMAT_RGBA8, true))
		far = Look.shader("land", shared)
		far.set_shader_parameter("light_map", _texture("far_light", far_n, Image.FORMAT_RGBA8, true))
		far.set_shader_parameter("far_land", true)
	near.set_shader_parameter("height_map", height)
	near.set_shader_parameter("edge_map", _texture("edges", course.n, Image.FORMAT_RGBA8, false))
	far.set_shader_parameter("height_map", far_height)
	far.set_shader_parameter("half_size", far_half)
	far.set_shader_parameter("samples", float(far_n))
	if theme.get("real", false):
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
	for key: String in ["height_map", "tone_map", "light_map", "edge_map", "noise_map", "sdf_range", "water_level", "grass_low", "grass_high"]:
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
	if not _scenery.is_empty():
		_far_woods()
	for kind: String in course.header.scatter:
		var k: Array = KINDS[kind]
		var real: bool = theme.get("real", false)
		if real and kind == "tuft":
			continue                   # the standing grass does this better
		if real and TREES.has(kind):
			_scanned_trees(kind)
			continue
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
		if real and kind.begins_with("rock"):
			m = _stone()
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
			if kind in ["tuft", "flowers"]:
				_small.append(node)


## A kind of tree from the scans: pictures that face you, the same pictures for shadows, and
## for firs a real mesh that _choose_trees hands to the nearest few.
func _scanned_trees(kind: String) -> void:
	var data := course.section("scatter_" + kind).to_float32_array()
	var groups: Array = course.header.scatter[kind]
	var up_close: bool = TREES[kind][7] != ""
	var m := _tree_picture(kind)
	m.set_shader_parameter("near", TREE_NEAR if up_close else 0.0)
	var shade := _tree_picture(kind)
	shade.set_shader_parameter("shadow_only", true)
	for group: Array in groups:
		var rows := data.slice(int(group[1]) * 12, (int(group[1]) + int(group[2])) * 12)
		_tree_group(rows, float(TREES[kind][8]), m, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_tree_group(rows, float(TREES[kind][8]), shade, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if not up_close:
		return
	var all: Array[Transform3D] = []
	for i in range(0, data.size(), 12):
		all.append(Transform3D(Basis(Vector3(data[i], data[i + 4], data[i + 8]), Vector3(data[i + 1], data[i + 5], data[i + 9]), Vector3(data[i + 2], data[i + 6], data[i + 10])), Vector3(data[i + 3], data[i + 7], data[i + 11])))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Look.mesh(TREES[kind][7])
	mm.instance_count = TREE_MOST
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-course.half, -100, -course.half), Vector3(course.half * 2, 600, course.half * 2))
	node.material_override = Look.shader("tree", {"leaves": Look.texture(WEAR[TREES[kind][7]][0]), "bark_map": Look.texture(WEAR[TREES[kind][7]][1]), "tint_a": TREES[kind][5], "tint_b": TREES[kind][6], "far": TREE_NEAR,
		"bark_light": 1.5 if TREES[kind][0] == "desert" else 0.8, "shaded": 0.0 if TREES[kind][0] == "desert" else 1.0, "sway": 0.1 if TREES[kind][0] == "desert" else 0.6})
	add_child(node)
	_wood.append([node, all])


func _tree_picture(kind: String) -> ShaderMaterial:
	var t: Array = TREES[kind]
	return Look.shader("far_tree", {"colour_sheet": Look.texture(t[0] + "_colour"), "facing_sheet": Look.texture(t[0] + "_facing"),
		"row": float(t[1]), "height": t[2], "frame": t[3], "reach": t[4], "tint_a": t[5], "tint_b": t[6], "shaded": 0.0 if t[0] == "desert" else 1.0})


func _tree_group(rows: PackedFloat32Array, size: float, m: Material, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var card := QuadMesh.new()
	mm.mesh = card
	mm.instance_count = rows.size() / 12
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in range(0, rows.size(), 12):
		for k in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
			rows[i + k] *= size
		var at := Vector3(rows[i + 3], rows[i + 7], rows[i + 11])
		low = low.min(at)
		high = high.max(at)
	mm.buffer = rows
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = shadow
	node.custom_aabb = AABB(low - Vector3(9, 3, 9), high - low + Vector3(18, 20, 18))
	add_child(node)


## Woods on the slopes beyond the playing square (art_src/make_scenery.py).
func _far_woods() -> void:
	var n := _scenery.decode_u32(0)
	var count := _scenery.decode_u32(4)
	var data := _scenery.slice(8 + n * n * 4).to_float32_array()
	_scenery = PackedByteArray()
	var kinds: Array = theme.get("far_trees", ["pine_a", "pine_b"])
	var looks := [_tree_picture(kinds[0]), _tree_picture(kinds[1])]
	var groups := {}
	for i in count:
		var at := Vector3(data[i * 4], data[i * 4 + 1], data[i * 4 + 2])
		var pick := i % 3 % 2
		var key := Vector3i(floori(at.x / 320.0), floori(at.z / 320.0), pick)
		if not groups.has(key):
			groups[key] = PackedFloat32Array()
		var size := data[i * 4 + 3] * float(TREES[kinds[pick]][8])
		var c := cos(i * 2.4) * size
		var s := sin(i * 2.4) * size
		groups[key].append_array(PackedFloat32Array([c, 0, s, at.x, 0, size, 0, at.y - 0.4, -s, 0, c, at.z]))
	for key: Vector3i in groups:
		_tree_group(groups[key], 1.0, looks[key.z], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Hands the close-up meshes to whichever firs the camera is near.
func _choose_trees() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(_wood_at) < 3.0:
		return
	_wood_at = camera.global_position
	for w: Array in _wood:
		var mm: MultiMesh = w[0].multimesh
		var n := 0
		for t: Transform3D in w[1]:
			if n < TREE_MOST and t.origin.distance_squared_to(_wood_at) < (TREE_NEAR + 4.0) * (TREE_NEAR + 4.0):
				mm.set_instance_transform(n, t)
				n += 1
		mm.visible_instance_count = n


## The cliffs' own stone, for anything standing on its own. `banded` has a canyon's layers.
func _stone(banded := false) -> ShaderMaterial:
	var m := Look.shader("stone", {"ground_colour": Look.ground(true), "rock_a": theme.rock_a, "rock_b": theme.rock_b, "moss": theme.grass_low, "mossy": 0.0 if theme.get("bare", false) else 1.0})
	if banded:
		m.set_shader_parameter("beds", Look.scenery(course.spec.id, "beds"))
		m.set_shader_parameter("banded", 1.0)
	return m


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
		marker.material_override = Look.mat("Red")
		marker.position = course.on_ground(at.x + side.x * s * 3.2, at.z + side.z * s * 3.2, 0.25)
		add_child(marker)


# --- toys ------------------------------------------------------------------------------------------------

func _toys(hole: int) -> void:
	for toy: Dictionary in course.toys(hole):
		var parts := {}
		var root := Node3D.new()
		root.transform = toy.frame
		add_child(root)
		if toy.kind not in ["cart", "devil"]:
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
			"arch":
				var stone := _stone(true)
				for m: Node in [parts.body] + parts.body.find_children("*", "MeshInstance3D", true, false):
					if m is MeshInstance3D:
						m.material_override = stone
			"cart":
				parts.body = Look.model("cart")
				root.add_child(parts.body)
				root.add_child(Look.model("track"))
			"devil":
				_dust_devil(root, toy)
			"lighthouse":
				parts.body.rotation.y = 2.2
		toy_views.append({"toy": toy, "parts": parts, "hole": hole})
	if course.spec.theme == "alpine" and hole == 2:
		_waterfall()


## Two skins of blown sand, standing on whatever is under the toy.
func _dust_devil(root: Node3D, toy: Dictionary) -> void:
	const TALL := 62.0
	var foot := maxf(course.height(toy.pos.x, toy.pos.z), course.water)
	for k in 2:
		var skin := MeshInstance3D.new()
		var tube_ := CylinderMesh.new()
		tube_.top_radius = 11.0 - k * 4.0
		tube_.bottom_radius = tube_.top_radius
		tube_.height = TALL
		tube_.radial_segments = 28
		tube_.rings = 18
		tube_.cap_top = false
		tube_.cap_bottom = false
		skin.mesh = tube_
		skin.material_override = Look.shader("devil", {"noise_map": Look.noise(), "height": TALL, "speed": 1.0 + k * 0.6})
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.position.y = foot + TALL / 2.0 - toy.pos.y
		skin.custom_aabb = AABB(Vector3(-18, -TALL / 2.0, -18), Vector3(36, TALL, 36))
		root.add_child(skin)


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
			"cart":
				var at := Toys.cart_at(v.toy, clock)
				var frame: Transform3D = v.toy.frame
				var ground := course.height(at.origin.x, at.origin.z)
				v.parts.body.transform = frame.affine_inverse() * Transform3D(at.basis, Vector3(at.origin.x, ground, at.origin.z))
	if not _wood.is_empty():
		_choose_trees()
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
	# The land carries its own baked occlusion, so SSAO only adds contact shade under props.
	environment.ssao_enabled = level >= 2
	environment.glow_enabled = level >= 2
	sun.directional_shadow_max_distance = [80.0, 130.0, 190.0][level]
	for node in _small:
		node.visible = level >= 1 or node.multimesh.mesh != Look.mesh("tuft")
	if _grass != null:
		_grass.multimesh.visible_instance_count = [CLUMPS / 3, CLUMPS, -1][level]
