extends RefCounted
## Backdrop presets: sky, sun light, fog, the Halo, far paper layers, drifting
## particles and the ground plane. An area names one with "backdrop".
##
## Layers are [art name, z, height, shaded]; each is tiled (alternately
## mirrored) along the whole area so long areas never run out of skyline.
## Missing layer art is skipped, not placeholdered: a grey card in the sky reads
## as a bug, a missing skyline just reads as open country.

const Card := preload("res://scripts/world/card.gd")

const PRESETS := {
	# Indoors: no sky, a dim cold window light and warm hanging lamps along the room.
	"depot_dark": {
		"interior": true, "background": "0e0c0b", "sky_top": "0e0c0b", "horizon": "1a1512", "ground_bottom": "0e0c0b",
		"ambient": "5a4c40", "ambient_energy": 0.45, "fog": "171310", "fog_density": 0.03,
		"light": "8fa3c8", "light_energy": 0.35, "light_rot": [-50, -35],
		"particles": "dust", "halo": 0.0, "sun": [], "layers": [], "ground_tint": "4d4238",
		"lamps": {"spacing": 9.0, "y": 3.6, "z": -0.6, "color": "ffbf73", "energy": 2.4, "range": 9.0},
	},
	"rust_dusk": {
		"sky_top": "27313c", "horizon": "b98a68", "ground_bottom": "3b302a",
		"ambient": "8e8f97", "ambient_energy": 0.5, "fog": "9c8b80", "fog_density": 0.011,
		"light": "ffe0bd", "light_energy": 0.95, "light_rot": [-38, 30],
		"particles": "ash", "halo": 0.6, "sun": [14, 2, -82, 13],
		"layers": [["skyline_far", -45, 9.0, false], ["skyline_near", -26, 5.0, true], ["scrap_heaps", -14, 4.5, true]],
		"ground_tint": "6a5a4c",
	},
	"rust_noon": {
		"sky_top": "5f7a90", "horizon": "cdb08c", "ground_bottom": "4a3d33",
		"ambient": "a3a4ab", "ambient_energy": 0.55, "fog": "bea98f", "fog_density": 0.008,
		"light": "fff1dc", "light_energy": 1.1, "light_rot": [-62, 22],
		"particles": "ash", "halo": 0.3, "sun": [],
		"layers": [["skyline_far", -45, 9.0, false], ["skyline_near", -26, 5.0, true], ["scrap_heaps", -14, 4.5, true]],
		"ground_tint": "7a6a58",
	},
	"tower_night": {
		"sky_top": "070b12", "horizon": "2a3044", "ground_bottom": "12141a",
		"ambient": "48526e", "ambient_energy": 0.5, "fog": "1c2232", "fog_density": 0.018,
		"light": "a9b9e6", "light_energy": 0.55, "light_rot": [-48, -28],
		"particles": "embers", "halo": 1.0, "sun": [],
		"layers": [["skyline_far", -45, 9.0, false], ["scrap_heaps", -16, 4.5, true]],
		"ground_tint": "3a3a40",
	},
	"suburb_noon": {
		"sky_top": "7c97ac", "horizon": "dcc5a2", "ground_bottom": "4b4a3a",
		"ambient": "a8a99e", "ambient_energy": 0.55, "fog": "cbb99d", "fog_density": 0.008,
		"light": "fff0d6", "light_energy": 1.1, "light_rot": [-58, 25],
		"particles": "pollen", "halo": 0.35, "sun": [],
		"layers": [["skyline_far", -50, 8.0, false], ["suburb_far", -28, 6.0, true]],
		"ground_tint": "6d6a4a",
	},
	"suburb_dusk": {
		"sky_top": "2c2a42", "horizon": "c8846a", "ground_bottom": "37302c",
		"ambient": "8a8098", "ambient_energy": 0.5, "fog": "8f7a80", "fog_density": 0.011,
		"light": "ffcfa8", "light_energy": 0.9, "light_rot": [-30, 35],
		"particles": "pollen", "halo": 0.7, "sun": [16, 1, -82, 12],
		"layers": [["skyline_far", -50, 8.0, false], ["suburb_far", -28, 6.0, true]],
		"ground_tint": "5c5844",
	},
}


static func preset(name: String) -> Dictionary:
	return PRESETS.get(name, PRESETS.rust_dusk)


## Builds everything into `root`. bounds = [x_min, z_min, x_max, z_max].
## Returns the particle emitter (the area keeps it centred on the camera).
static func build(root: Node3D, preset_name: String, ground_name: String, bounds: Array) -> Node3D:
	var p := preset(preset_name)
	var x_min := float(bounds[0])
	var x_max := float(bounds[2])
	var mid := (x_min + x_max) / 2.0

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(p.sky_top)
	sky_material.sky_horizon_color = Color(p.horizon)
	sky_material.ground_horizon_color = Color(p.horizon)
	sky_material.ground_bottom_color = Color(p.ground_bottom)
	sky_material.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	if p.get("interior", false):
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(p.background)
	else:
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(p.ambient)
	env.ambient_light_energy = p.ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # the art has its light painted in; Filmic bleaches it
	env.fog_enabled = true
	env.fog_light_color = Color(p.fog)
	env.fog_density = p.fog_density * 0.7
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)

	var light := DirectionalLight3D.new()
	light.light_color = Color(p.light)
	light.light_energy = p.light_energy
	light.rotation_degrees = Vector3(p.light_rot[0], p.light_rot[1], 0)
	light.shadow_enabled = true
	light.shadow_blur = 1.5
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = 40.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	root.add_child(light)

	# The Halo is in every sky: the humans' ring of stations.
	if float(p.halo) > 0.0:
		var halo := Card.new()
		if halo.setup("halo", 26.0, 26.0, false, true, false, false):
			halo.position = Vector3(mid, -7, -95)
			(halo.mesh.material_override as StandardMaterial3D).albedo_color.a = minf(1.0, float(p.halo) + 0.2)
			root.add_child(halo)
		else:
			halo.free()
	var sun_spec: Array = p.sun
	if not sun_spec.is_empty():
		var sun := Card.new()
		if sun.setup("sun", sun_spec[3], 13.0, false, true, false, false):
			sun.position = Vector3(mid + sun_spec[0], sun_spec[1], sun_spec[2])
			root.add_child(sun)
		else:
			sun.free()

	for layer in p.layers:
		_tile_layer(root, layer[0], float(layer[1]), float(layer[2]), layer[3], x_min - 45.0, x_max + 45.0)

	if p.has("lamps"):
		var lamps: Dictionary = p.lamps
		var spacing := float(lamps.spacing)
		var x := x_min + spacing / 2.0
		var specs := []
		while x < x_max:
			specs.append({"pos": [x, lamps.z], "y": lamps.y, "color": lamps.color, "energy": lamps.energy, "range": lamps.range})
			x += spacing
		add_lights(root, specs)
	_ground(root, ground_name, p, mid)
	return _particles(root, str(p.particles))


## Point lights: [{"pos": [x, z], "y": 3.2, "color": "ffbf73", "energy": 2.0, "range": 8.0}].
## Each gets a small glowing bulb so the light has a visible source.
static func add_lights(root: Node3D, specs: Array) -> void:
	for spec in specs:
		var pos: Array = spec.get("pos", [0, 0])
		var light := OmniLight3D.new()
		light.light_color = Color(str(spec.get("color", "ffbf73")))
		light.light_energy = float(spec.get("energy", 2.0))
		light.omni_range = float(spec.get("range", 8.0))
		light.omni_attenuation = 1.4
		light.shadow_enabled = true
		light.position = Vector3(float(pos[0]), float(spec.get("y", 3.2)), float(pos[1]))
		root.add_child(light)
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.09
		sphere.height = 0.18
		bulb.mesh = sphere
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = light.light_color.lightened(0.4)
		bulb.material_override = glow
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = light.position + Vector3(0, 0.12, 0)
		root.add_child(bulb)
		var cord := MeshInstance3D.new()
		var line := BoxMesh.new()
		line.size = Vector3(0.015, 3.0, 0.015)
		cord.mesh = line
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color("1a1714")
		cord.material_override = dark
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cord.position = bulb.position + Vector3(0, 1.6, 0)
		root.add_child(cord)


static func _tile_layer(root: Node3D, art: String, z: float, height: float, shaded: bool, from_x: float, to_x: float) -> void:
	var first := Card.new()
	if not first.setup(art, height, height, shaded, false, true, false):
		first.free()
		return
	var step := maxf(first.width * 0.97, 4.0)
	var x := from_x + step / 2.0
	var n := 0
	var card := first
	while x - step / 2.0 < to_x:
		if card == null:
			card = Card.new()
			card.setup(art, height, height, shaded, false, true, false)
		card.position = Vector3(x, 0, z + (0.3 if n % 2 else 0.0))
		card.set_mirrored(n % 2 == 1)
		root.add_child(card)
		card = null
		x += step
		n += 1


static func _ground(root: Node3D, ground_name: String, p: Dictionary, mid: float) -> void:
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var size := Vector2(220, 80)
	var info: Dictionary = DB.art(ground_name) if ground_name != "" else {}
	var file: String = info.get("file", "")
	if file != "" and ResourceLoader.exists(file):
		material.albedo_texture = load(file)
		var tile := float(info.get("tile", 4.0))
		material.uv1_scale = Vector3(size.x / tile, size.y / tile, 1)
	else:
		var tint := Color(p.get("ground_tint", "6a5a4c"))
		if ground_name.contains("lawn"):
			tint = Color("5d6b3c")
		elif ground_name.contains("asphalt"):
			tint = Color("4a4846")
		var noise := FastNoiseLite.new()
		noise.frequency = 0.015
		noise.fractal_octaves = 5
		var ramp := Gradient.new()
		ramp.set_color(0, tint.darkened(0.65))
		ramp.set_color(1, tint)
		ramp.add_point(0.55, tint.darkened(0.38))
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.noise = noise
		texture.color_ramp = ramp
		texture.generate_mipmaps = true
		material.albedo_texture = texture
		material.uv1_scale = Vector3(26, 9, 1)
	var plane := PlaneMesh.new()
	plane.size = size
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = material
	ground.position = Vector3(mid, 0, -25)
	root.add_child(ground)


static func _particles(root: Node3D, kind: String) -> Node3D:
	var emitter := CPUParticles3D.new()
	if kind == "":
		emitter.emitting = false
	var flake := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents = Vector3(16, 5, 8)
	emitter.lifetime = 10.0
	emitter.preprocess = 10.0
	emitter.spread = 25.0
	match kind:
		"pollen":
			emitter.amount = 120
			flake.size = Vector2(0.045, 0.045)
			material.albedo_color = Color(1.0, 0.93, 0.6, 0.75)
			emitter.direction = Vector3(1, 0.2, 0)
			emitter.gravity = Vector3(0.1, 0.03, 0)
			emitter.initial_velocity_min = 0.1
			emitter.initial_velocity_max = 0.35
		"dust":
			emitter.amount = 70
			flake.size = Vector2(0.025, 0.025)
			material.albedo_color = Color(1.0, 0.9, 0.7, 0.55)
			emitter.direction = Vector3(0.2, 0.1, 0)
			emitter.gravity = Vector3(0.02, -0.01, 0)
			emitter.initial_velocity_min = 0.03
			emitter.initial_velocity_max = 0.12
			emitter.emission_box_extents = Vector3(14, 2.5, 4)
		"embers":
			emitter.amount = 90
			flake.size = Vector2(0.04, 0.04)
			material.albedo_color = Color(1.0, 0.55, 0.25, 0.85)
			emitter.direction = Vector3(0.3, 1, 0)
			emitter.gravity = Vector3(0.1, 0.12, 0)
			emitter.initial_velocity_min = 0.15
			emitter.initial_velocity_max = 0.5
		_:
			emitter.amount = 260
			flake.size = Vector2(0.035, 0.035)
			material.albedo_color = Color(0.86, 0.82, 0.76, 0.8)
			emitter.direction = Vector3(1, -0.3, 0)
			emitter.gravity = Vector3(0.15, -0.25, 0)
			emitter.initial_velocity_min = 0.2
			emitter.initial_velocity_max = 0.6
	flake.material = material
	emitter.mesh = flake
	root.add_child(emitter)
	return emitter
