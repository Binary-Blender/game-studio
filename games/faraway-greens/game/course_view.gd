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
	"palm_a": ["tropic", 0, 10.2, Vector2(13.424, 13.558), 0.1, Color(1, 1, 1), Color(1.15, 1.08, 0.85), "palm_a", 1.0],
	"palm_b": ["tropic", 2, 8.57, Vector2(10.687, 11.135), 0.1, Color(1, 1, 1), Color(0.92, 1.0, 0.85), "palm_b", 1.0],
	"bush": ["tropic", 4, 2.07, Vector2(2.788, 2.788), 0.08, Color(0.85, 0.95, 0.8), Color(1.25, 1.15, 0.8), "", 0.95],
	"larch_a": ["tree", 0, 8.74, Vector2(9.549, 9.748), 2.8, Color(3.3, 1.38, 0.27), Color(4.5, 2.2, 0.42), "fir_a", 0.98],
	"larch_b": ["tree", 2, 7.68, Vector2(8.351, 8.378), 2.3, Color(2.8, 1.08, 0.22), Color(4.1, 1.95, 0.38), "fir_b", 0.84],
	"cottonwood": ["tree", 4, 4.53, Vector2(7.643, 7.643), 2.6, Color(0.75, 1.02, 0.6), Color(1.1, 1.15, 0.6), "", 1.45],
	"jungle": ["tree", 4, 4.53, Vector2(7.643, 7.643), 2.6, Color(0.5, 0.72, 0.42), Color(0.72, 0.82, 0.5), "", 1.45],
	"shrub": ["desert", 4, 2.31, Vector2(2.946, 3.033), 0.08, Color(0.9, 1.0, 0.75), Color(1.25, 1.1, 0.8), "", 1.0],
}
const TREE_NEAR := 36.0         # nearer than this, a fir is a mesh; further, a picture of one
## Whose photographs a close-up mesh wears: [leaves, bark].
const WEAR := {"fir_a": ["fir_twigs", "fir_bark"], "fir_b": ["fir_twigs", "fir_bark"], "quiver_a": ["quiver_a_leaf", "quiver_a_bark"], "quiver_b": ["quiver_b_leaf", "quiver_b_leaf"], "palm_a": ["palm_leaf", "palm_bark"], "palm_b": ["palm_leaf", "palm_bark"]}
const TREE_MOST := 60           # of each kind, close up
const LODS := [[64, 0.0, 120.0], [32, 120.0, 260.0], [16, 260.0, 0.0]]   # quads, from, to
## kind: [seen from (m), casts a shadow, sway, leafiness, tint spread, glow]
const KINDS := {
	"pine_a": [0.0, true, 0.6, 1.0, 0.2, 0.0], "pine_b": [0.0, true, 0.6, 1.0, 0.25, 0.0], "birch": [0.0, true, 1.2, 1.0, 0.25, 0.0],
	"palm_a": [0.0, true, 0.0, 0.0, 0.1, 0.0], "palm_b": [0.0, true, 0.0, 0.0, 0.1, 0.0], "bush": [0.0, true, 0.0, 0.0, 0.1, 0.0],
	"larch_a": [0.0, true, 0.6, 1.0, 0.2, 0.0], "larch_b": [0.0, true, 0.6, 1.0, 0.25, 0.0], "cottonwood": [0.0, true, 1.2, 1.0, 0.25, 0.0], "jungle": [0.0, true, 1.2, 1.0, 0.25, 0.0],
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

var _balloons: Array[Node3D] = []
var _small: Array[GeometryInstance3D] = []   # grass and flowers, for the picture setting
var _grass: MultiMeshInstance3D
var _wood: Array = []             # [close-up node, every tree of its kind] for the scanned firs
var _wood_at := Vector3.INF       # where the camera was when the close-up trees were last chosen
var _scenery := PackedByteArray()


func build(course_: Course) -> void:
	course = course_
	theme = Look.theme_of(course.spec)
	_sky()
	_land()
	if course.sea == "cloud":
		_clouds()
	elif course.has_water:
		_water()
	_flows()
	for f: Dictionary in course.spec.get("falls", []):
		_falls(f)
	if course.spec.has("plume"):
		_plume(course.spec.plume)
	_planting()
	_props()
	for i in course.holes.size():
		_rails(i)
		_cup(i)
		_tee(i)
		_toys(i)
	_ring()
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
	sky.sky_material = Look.shader("sky", {"photo": Look.scenery(course.id, "sky"), "haze": theme.fog, "ground": theme.sky_ground, "sun_tint": theme.sun})
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = theme.ambient
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = theme.get("exposure", 1.12)
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.15
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.ssao_enabled = true
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.6
	environment.adjustment_enabled = true
	environment.adjustment_saturation = theme.get("saturation", 1.06) * 1.12
	environment.adjustment_contrast = 1.08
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
			shared["beds"] = Look.scenery(id, "beds")
			shared["banded"] = 1.0
		if theme.get("bare", false) or theme.get("sandy", false):
			shared["earth_layer"] = Look.SAND_LAYER
		if theme.has("earth_layer"):
			shared["earth_layer"] = theme.earth_layer
		shared["ripple"] = theme.get("ripple", 0.0)
		shared["ground_colour"] = Look.ground(true)
		shared["ground_shape"] = Look.ground(false)
		near = Look.shader("land_real", shared)
		near.set_shader_parameter("tone_map", Look.scenery(id, "near"))
		near.set_shader_parameter("light_map", Look.scenery(id, "near_lie"))
		far = Look.shader("far_land", {"ground_colour": Look.ground(true), "colour_map": Look.scenery(id, "far"), "lie_map": Look.scenery(id, "far_lie"), "hot": theme.get("hot", 0.0)})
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
	set_meta("far_image", far_height.get_image())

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
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 9000) if course.spec.theme == "tropic" else Vector2(3800, 3800)
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = plane
	node.material_override = _water_look()
	node.position.y = course.water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _water_look() -> ShaderMaterial:
	return Look.shader("water", {
		"noise_map": Look.noise(), "height_map": get_meta("height"), "far_height_map": get_meta("far_height"),
		"half_size": float(course.half), "samples": float(course.n), "far_half": float(course.header.far_half), "far_samples": float(get_meta("far_n")),
		"shallow": theme.shallow, "middle": theme.middle, "deep": theme.deep, "clear_depth": theme.clear_depth, "wave": theme.wave, "mirror": theme.get("mirror", 0.5),
	})


## A blanket of cloud out to the horizon: rings of quads, finer near the middle.
func _clouds() -> void:
	const RINGS := 96
	const SIDES := 180
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for i in RINGS + 1:
		var r := 4600.0 * pow(float(i) / RINGS, 2.3)
		for k in SIDES:
			var a := k * TAU / SIDES
			verts.append(Vector3(cos(a) * r, 0, sin(a) * r))
			if i < RINGS:
				var p := i * SIDES + k
				var q := i * SIDES + (k + 1) % SIDES
				index.append_array([p, q, p + SIDES, q, q + SIDES, p + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var s: Array = course.spec.sun
	var node := _extra(mesh, Look.shader("cloudsea", {
		"noise_map": Look.noise(), "height_map": get_meta("height"), "far_height_map": get_meta("far_height"),
		"half_size": float(course.half), "samples": float(course.n), "far_half": float(course.header.far_half), "far_samples": float(get_meta("far_n")),
		"to_sun": Vector3(s[0], s[1], s[2]).normalized(), "lit": theme.cloud_lit, "dim": theme.cloud_dim, "haze": theme.fog,
	}))
	node.name = "Clouds"
	node.position.y = course.water
	node.custom_aabb = AABB(Vector3(-4600, -40, -4600), Vector3(9200, 80, 9200))


## Something drawn once that casts no shadow.
func _extra(mesh: Mesh, m: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Pools, streams and lava at heights of their own: a ribbon along each (a disc for a pool),
## wide enough that the banks trim it.
func _flows() -> void:
	var hot := course.flow_kind == "lava"
	for run: Array in course.header.get("ribbons", []):
		var line: Array = run.duplicate(true)
		if line.size() > 1:                 # it ends in a round pool or lip, not a straight edge
			var last: Array = line[-1]
			var before: Array = line[-2]
			var on := Vector3(last[0] - before[0], 0, last[2] - before[2]).normalized()
			var bulge := 0.62 if hot else 0.4
			for k in range(1, 9):
				var turn := k * PI / 16.0
				line.append([last[0] + on.x * sin(turn) * last[3] * bulge, last[1], last[2] + on.z * sin(turn) * last[3] * bulge, maxf(last[3] * cos(turn) * 1.12, 0.1)])
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var wides := PackedVector2Array()
		var index := PackedInt32Array()
		if line.size() == 1:
			var c := Vector3(line[0][0], line[0][1], line[0][2])
			verts.append(c)
			uvs.append(Vector2(0.5, 0))
			wides.append(Vector2(line[0][3], 0))
			for k in 40:
				var a := k * TAU / 40
				verts.append(c + Vector3(cos(a), 0, sin(a)) * float(line[0][3]) * 0.62)
				uvs.append(Vector2(0.5 + cos(a) * 0.5, sin(a)))
				wides.append(Vector2(line[0][3], 0))
				index.append_array([0, 1 + k, 1 + (k + 1) % 40])
		var along := 0.0
		for i in line.size() if line.size() > 1 else 0:
			var at := Vector3(line[i][0], line[i][1], line[i][2])
			var to: Array = line[mini(i + 1, line.size() - 1)]
			var was: Array = line[maxi(i - 1, 0)]
			var dir := Vector3(to[0] - was[0], 0, to[2] - was[2]).normalized()
			var side := dir.cross(Vector3.UP)
			along += at.distance_to(Vector3(was[0], was[1], was[2]))
			for s: float in [-1.0, 1.0]:
				var half := float(line[i][3]) * 0.5
				var bank := half                # tucked into the bank, never out through the back of it
				while bank > half * 0.55 and _ground(at.x + side.x * s * bank, at.z + side.z * s * bank) < at.y:
					bank -= 0.5
				if bank > half * 0.55 and not hot:
					half = bank
				while not hot and half > 0.5 and _ground(at.x + side.x * s * half, at.z + side.z * s * half) < at.y - 3.5:
					half -= 0.5             # no water hanging out past the cliff
				verts.append(at + side * s * half)
				uvs.append(Vector2(0.5 + s * 0.5, along))
				wides.append(Vector2(line[i][3], 0))
			if i > 0:
				var p := i * 2
				index.append_array([p - 2, p - 1, p, p - 1, p + 1, p])
			if hot and i % 28 == 14:
				_glow(at + Vector3.UP * 3.0, float(line[i][3]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = wides
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_extra(mesh, Look.shader("lava", {"noise_map": Look.noise()}) if hot else _water_look())


func _glow(at: Vector3, wide: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.36, 0.08)
	lamp.light_energy = 6.0
	lamp.omni_range = 14.0 + wide
	lamp.omni_attenuation = 1.3
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 260.0
	lamp.distance_fade_length = 60.0
	lamp.position = at
	add_child(lamp)


## The ground here or in the backdrop.
func _ground(x: float, z: float) -> float:
	if course.inside(x, z, 1.0):
		return course.height(x, z)
	var img: Image = get_meta("far_image")
	var step := float(course.header.far_step)
	var fx := (x + float(course.header.far_half)) / step
	var fz := (z + float(course.header.far_half)) / step
	var ix := clampi(int(fx), 0, img.get_width() - 2)
	var iz := clampi(int(fz), 0, img.get_width() - 2)
	fx -= ix
	fz -= iz
	return lerpf(lerpf(img.get_pixel(ix, iz).r, img.get_pixel(ix + 1, iz).r, fx), lerpf(img.get_pixel(ix, iz + 1).r, img.get_pixel(ix + 1, iz + 1).r, fx), fz)


## Water going over an edge: it leaps, then clings to whatever cliff is under it, and ends
## where it meets water or level ground.
func _falls(f: Dictionary) -> void:
	var dir := Defs.heading(float(f.yaw))
	var side := dir.cross(Vector3.UP)
	var lip := Vector3(f.at[0], 0, f.at[1])
	lip.y = float(f.get("top", maxf(_ground(lip.x, lip.z), course.surface(lip.x, lip.z)))) + 0.15
	var wide := float(f.width)
	var points := PackedVector3Array([lip])
	var speed := float(f.get("leap", 3.2))
	var y := lip.y
	var fall := 0.0
	var out := 0.0
	var step := 0.35 if course.inside(lip.x, lip.z) else 2.0
	for i in 400:
		out += step
		fall += 9.8 * step / speed
		y -= fall * step / speed
		var p := lip + dir * out
		var floor_ := maxf(_ground(p.x, p.z), course.surface(p.x, p.z) if course.inside(p.x, p.z) else course.water)
		if y < floor_ + 0.3:
			y = floor_ + 0.3
			fall = minf(fall, 6.0)
		points.append(Vector3(p.x, y, p.z))
		if points.size() > 6 and points[points.size() - 5].y - y < step * 0.9 and y < lip.y - 2.0:
			break
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var long := 0.0
	for i in points.size():
		if i > 0:
			long += points[i].distance_to(points[i - 1])
		for k in 5:
			var s := k / 2.0 - 1.0
			verts.append(points[i] + side * s * wide * 0.5 * (1.0 + 0.12 * float(i) / points.size()) + dir * (1.0 - s * s) * 0.5)
			uvs.append(Vector2(k / 4.0, long / 14.0))
			if i > 0 and k > 0:
				var p := i * 5 + k
				index.append_array([p - 6, p - 5, p - 1, p - 5, p, p - 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var drop := lip.y - y
	_extra(mesh, Look.shader("fall", {"noise_map": Look.noise(), "wide": wide / 7.0}))
	_mist(points[points.size() - 1], wide, clampf(drop / 14.0, 0.5, 4.0))


func _mist(at: Vector3, wide: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 3.2
	p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(wide * 0.3, 0.3, wide * 0.3)
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, -0.4, 0)
	p.initial_velocity_min = 0.8 * size
	p.initial_velocity_max = 2.0 * size
	p.scale_amount_min = 2.6 * size
	p.scale_amount_max = 5.0 * size
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.material = Look.particle_mat(false)
	p.mesh = quad
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.position = at
	add_child(p)


## The smoke over a volcano: [x, z, height of the crater].
func _plume(at: Array) -> void:
	var s: Array = course.spec.sun
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 34
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(at[0], at[2], at[1])))
	var node := MultiMeshInstance3D.new()
	node.name = "Plume"
	node.multimesh = mm
	node.material_override = Look.shader("plume", {"noise_map": Look.noise(), "to_sun": Vector3(s[0], s[1], s[2]).normalized()})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-900, 0, -2200), Vector3(2400, 1700, 2400))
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
		"bark_light": 0.8 if TREES[kind][0] == "tree" else 1.5, "shaded": 1.0 if TREES[kind][0] == "tree" else 0.0, "sway": {"tree": 0.6, "desert": 0.1, "tropic": 1.6}[TREES[kind][0]]})
	add_child(node)
	_wood.append([node, all])


func _tree_picture(kind: String) -> ShaderMaterial:
	var t: Array = TREES[kind]
	return Look.shader("far_tree", {"colour_sheet": Look.texture(t[0] + "_colour"), "facing_sheet": Look.texture(t[0] + "_facing"),
		"row": float(t[1]), "height": t[2], "frame": t[3], "reach": t[4], "tint_a": t[5], "tint_b": t[6], "shaded": 1.0 if t[0] == "tree" else 0.0})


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
		if p.has("y"):
			at.y = float(p.y)
		node.position = at
		node.rotation.y = deg_to_rad(float(p.yaw))
		if p.model.begins_with("balloon"):
			node.set_meta("home", at)
			_balloons.append(node)
		node.scale = Vector3.ONE * float(p.get("size", 1.0))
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
	cloth.material_override = Look.shader("flag", {"colour": Color(0.95, 0.16, 0.1), "number": course.first + hole + 1, "numbers": load("res://assets/textures/flag_numbers.webp")})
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
		ball.radius = 0.26
		ball.height = 0.52
		marker.mesh = ball
		marker.material_override = Look.mat("Red")
		marker.position = course.on_ground(at.x + side.x * s * 3.4 + dir.x * 3.6, at.z + side.z * s * 3.4 + dir.z * 3.6, 0.16)
		add_child(marker)


# --- toys ------------------------------------------------------------------------------------------------

func _toys(hole: int) -> void:
	for toy: Dictionary in course.toys(hole):
		var parts := {}
		var root := Node3D.new()
		root.transform = toy.frame
		add_child(root)
		if toy.kind not in ["cart", "devil", "gondola"]:
			var body := Look.model(toy.kind)
			if toy.kind == "bridge":            # the model is 62 m long: stretched to what the ball rolls on
				body.scale.x = float(toy.length) / 62.0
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
				var stone := _stone_of(toy.get("stone", "banded"))
				_wear(parts.body, stone)
			"gate":
				_wear(parts.body, _stone_of("plain"))
			"ribs":
				var head := Look.model("skull")
				head.position = Vector3(-27.0, -0.6, 13.0)
				head.rotation.y = 2.5
				root.add_child(head)
			"geyser":
				parts.column = _column()
				parts.column.position.y = 14.4
				root.add_child(parts.column)
				_mist(toy.pos + Vector3.UP * 0.5, 4.0, 0.9)
			"gondola":
				parts.body = Look.model("gondola")
				root.add_child(parts.body)
				_cable(root, toy)
			"cart":
				parts.body = Look.model("cart")
				root.add_child(parts.body)
				root.add_child(Look.model("track"))
			"devil":
				_dust_devil(root, toy)
			"lighthouse":
				parts.body.rotation.y = 2.2
		toy_views.append({"toy": toy, "parts": parts, "hole": hole})
	if course.id == "cloudpine" and hole == 2:
		_waterfall()


## Every part of a model in one material.
func _wear(body: Node3D, m: Material) -> void:
	for part: Node in [body] + body.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D:
			part.material_override = m


## The stone a toy is cut from: the canyon's own layers, the land's plain rock, or blue ice.
func _stone_of(kind: String) -> ShaderMaterial:
	if kind != "ice":
		return _stone(kind == "banded" and theme.get("bare", false))
	return Look.shader("ice", {"ground_colour": Look.ground(true), "noise_map": Look.noise()})


## A geyser's column, asleep until animate() wakes it.
func _column() -> MeshInstance3D:
	var skin := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 3.4
	shape.bottom_radius = 3.4
	shape.height = 30.0
	shape.radial_segments = 24
	shape.rings = 14
	shape.cap_top = false
	shape.cap_bottom = false
	skin.mesh = shape
	skin.material_override = Look.shader("geyser", {"noise_map": Look.noise(), "tall": 30.0})
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.custom_aabb = AABB(Vector3(-8, -15, -8), Vector3(16, 30, 16))
	return skin


## The cable car's pylons and its cable, which carries on down into the cloud.
func _cable(root: Node3D, toy: Dictionary) -> void:
	var high := Toys.CABIN_UP + 9.0
	var line := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		var pylon := Look.model("pylon")
		pylon.position = Vector3(0, high - 11.0, s * (float(toy.span) * 0.7))
		root.add_child(pylon)
	for i in 41:
		var z := (i / 40.0 - 0.5) * 2.0 * 190.0
		var past := maxf(0.0, absf(z) - float(toy.span) * 0.7)
		line.append(Vector3(0.9, high - past * past * 0.0016 - past * 0.12, z))
	var cable := MeshInstance3D.new()
	cable.mesh = tube(line, 0.07, 6)
	cable.material_override = Look.mat("Trim")
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cable)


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
			"gondola": v.parts.body.transform = (v.toy.frame as Transform3D).affine_inverse() * Toys.gondola_at(v.toy, clock)
			"geyser":
				var at := fmod(clock, float(v.toy.period))
				var power := smoothstep(0.0, 0.35, at) * (1.0 - smoothstep(Toys.ERUPT * 0.55, Toys.ERUPT * 1.3, at))
				v.parts.column.material_override.set_shader_parameter("power", power)
				v.parts.column.visible = power > 0.01
			"cart":
				var at := Toys.cart_at(v.toy, clock)
				var frame: Transform3D = v.toy.frame
				var ground := course.height(at.origin.x, at.origin.z)
				v.parts.body.transform = frame.affine_inverse() * Transform3D(at.basis, Vector3(at.origin.x, ground, at.origin.z))
	if not _wood.is_empty():
		_choose_trees()
	if ring.visible:
		ring.rotation.y += delta * 0.9
	var t := Time.get_ticks_msec() / 1000.0
	for b in _balloons:
		var home: Vector3 = b.get_meta("home")
		b.position = home + Vector3(sin(t * 0.021 + home.x) * 16.0, sin(t * 0.05 + home.z) * 5.0, cos(t * 0.017 + home.z) * 16.0)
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
