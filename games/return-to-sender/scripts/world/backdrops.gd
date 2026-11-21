extends RefCounted
## Backdrop presets: sky, sun light, fog, the Halo, far paper layers, drifting
## particles and the ground plane. An area names one with "backdrop".
##
## Layers are [art name, z, height, shaded]; each is tiled (alternately
## mirrored) along the whole area so long areas never run out of skyline.
## Missing layer art is skipped, not placeholdered: a grey card in the sky reads
## as a bug, a missing skyline just reads as open country.
##
## Interior keys: wall, wall_art (tiled back wall art; drawn panels if missing),
## wall_style ("mall": shopfront fascia band; "tunnel": ribs and pipes),
## ceiling, ceiling_y, lamps (hanging lamps), skylights (daylight panels and
## shafts; the roof then lets the sun light through), neon (dead neon tubes on
## the back wall), emergency (pulsing caged red lights).
## Water keys (water.gd): water_tint, water_sky (what the surface reflects),
## water_sky_energy, drips (rings from drips or rain on the water).

const Card := preload("res://scripts/world/card.gd")

const PRESETS := {
	# Indoors: a closed room (back wall, side walls, ceiling) with no sky, a dim
	# cold window light and warm hanging lamps throwing pools of light.
	"depot_dark": {
		"interior": true, "background": "050404", "sky_top": "050404", "horizon": "0b0908", "ground_bottom": "050404",
		"ambient": "4e4238", "ambient_energy": 0.4, "fog": "0c0a09", "fog_density": 0.02,
		"light": "8fa3c8", "light_energy": 0.25, "light_rot": [-50, -35],
		"particles": "dust", "halo": 0.0, "sun": [], "layers": [], "ground_tint": "4d4238",
		"wall": "3a322b", "ceiling": "17130f", "ceiling_y": 5.8,
		"lamps": {"spacing": 8.0, "y": 4.2, "z": -0.9, "color": "ffbd70", "energy": 5.0, "range": 7.5},
	},
	"rust_dusk": {
		"sky_top": "27313c", "horizon": "b98a68", "ground_bottom": "3b302a",
		"ambient": "8e8f97", "ambient_energy": 0.5, "fog": "9c8b80", "fog_density": 0.011,
		"light": "ffe0bd", "light_energy": 0.95, "light_rot": [-38, 30],
		"particles": "ash", "halo": 0.6, "sun": [14, 2, -82, 13], "sky_art": "sky_dusk",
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
	# The Drowned Mall: a dead shopping centre lit only by grey skylights,
	# water dripping from the roof onto a still flood, dead neon on the walls.
	"mall_flooded": {
		"interior": true, "background": "101315", "sky_top": "101315", "horizon": "1c2125", "ground_bottom": "101315",
		"ambient": "8592a0", "ambient_energy": 0.42, "fog": "333c45", "fog_density": 0.018,
		"light": "d8e1e8", "light_energy": 0.6, "light_rot": [-68, 16], "shadow_blur": 2.5,
		"particles": "drips", "halo": 0.0, "sun": [], "layers": [], "ground_tint": "6b6961",
		"wall": "6a6862", "wall_art": "mall_back_wall", "wall_style": "mall", "ceiling": "1e2124", "ceiling_y": 7.2,
		"skylights": {"spacing": 11.0, "size": [3.4, 2.2], "color": "e2eaf0"},
		"neon": {"spacing": 13.0, "y": 4.3},
		"water_tint": "b4c2be", "water_sky": "b4c2ca", "water_sky_energy": 0.55, "drips": true,
	},
	# The car park outside: overcast noon, puddles and flood, soft shadows.
	"mall_lot": {
		"sky_top": "7f8990", "horizon": "c0c1ba", "ground_bottom": "3b3d3e",
		"ambient": "a9afb4", "ambient_energy": 0.62, "fog": "a9afb1", "fog_density": 0.012,
		"light": "e9edf0", "light_energy": 0.72, "light_rot": [-64, 14], "shadow_blur": 3.5,
		"particles": "drizzle", "halo": 0.22, "sun": [],
		"layers": [["skyline_far", -48, 9.0, false], ["skyline_near", -28, 5.0, true]],
		"ground_tint": "4d4d4b",
		"water_tint": "a3aeaa", "water_sky": "c6ccce", "water_sky_energy": 0.6, "drips": true,
	},
	# Under the mall: dark service tunnels, red emergency lights, pipes, drips.
	"mall_tunnels": {
		"interior": true, "background": "040506", "sky_top": "040506", "horizon": "08090a", "ground_bottom": "040506",
		"ambient": "5a6470", "ambient_energy": 0.72, "fog": "0d0f12", "fog_density": 0.022,
		"light": "7088a6", "light_energy": 0.3, "light_rot": [-50, -30],
		"particles": "drips", "halo": 0.0, "sun": [], "layers": [], "ground_tint": "3f3e3a",
		"wall": "353b37", "wall_art": "tunnel_back_wall", "wall_style": "tunnel", "ceiling": "121513", "ceiling_y": 4.4,
		"emergency": {"spacing": 7.5, "y": 3.15, "colors": ["ff4a2e", "ffb060"], "energy": 2.2, "range": 8.5},
		"water_tint": "7c8c87", "water_sky": "7a2a1e", "water_sky_energy": 0.35, "drips": true,
	},
	"suburb_dusk": {
		"sky_top": "2c2a42", "horizon": "c8846a", "ground_bottom": "37302c",
		"ambient": "8a8098", "ambient_energy": 0.5, "fog": "8f7a80", "fog_density": 0.011,
		"light": "ffcfa8", "light_energy": 0.9, "light_rot": [-30, 35],
		"particles": "pollen", "halo": 0.7, "sun": [16, 1, -82, 12], "sky_art": "sky_dusk",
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
	light.shadow_blur = float(p.get("shadow_blur", 1.5))
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = 40.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	root.add_child(light)

	# A painted paper sky behind everything, when the preset has one.
	var sky_art := str(p.get("sky_art", ""))
	if sky_art != "":
		_sky_painting(root, sky_art, mid)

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

	if p.get("interior", false):
		_room(root, p, bounds)
		if p.has("lamps"):
			var lamps: Dictionary = p.lamps
			var spacing := float(lamps.spacing)
			var x := x_min + spacing / 2.0
			while x < x_max + 0.01:
				_hanging_lamp(root, Vector3(x, float(lamps.y), float(lamps.z)), Color(str(lamps.color)),
					float(lamps.energy), float(lamps.range), float(p.ceiling_y))
				x += spacing
		if p.has("skylights"):
			_skylights(root, p, bounds)
		if p.has("neon"):
			_dead_neon(root, p, bounds)
		if p.has("emergency"):
			_emergency_lights(root, p, bounds)
		# The area's own floor art if it exists (or has a drawn stand-in);
		# otherwise bare concrete.
		var floor_art := ground_name
		if DB.art(ground_name).is_empty() and not ground_name.contains("tile") and not DB.art("ground_concrete").is_empty():
			floor_art = "ground_concrete"
		_ground(root, floor_art, p, mid,
			Vector2(x_max - x_min + 6.0, float(bounds[3]) - float(bounds[1]) + 14.0), float(bounds[1]) + 5.0)
	else:
		_ground(root, ground_name, p, mid)
	return _particles(root, str(p.particles))


## The walls and ceiling of an interior: a cut-away box open towards the
## camera. Uses the "interior_back_wall" art when it exists.
static func _room(root: Node3D, p: Dictionary, bounds: Array) -> void:
	var x_min := float(bounds[0]) - 1.5
	var x_max := float(bounds[2]) + 1.5
	var back_z := float(bounds[1]) - 1.6
	var front_z := float(bounds[3]) + 6.0
	var height := float(p.ceiling_y)
	var wall_color := Color(str(p.wall))
	var wall_art := str(p.get("wall_art", "interior_back_wall"))
	var art_wall := Card.new()
	if art_wall.setup(wall_art, height, height, true, false, true, false):
		art_wall.free()
		_tile_layer(root, wall_art, back_z, height, true, x_min - 4.0, x_max + 4.0)
	else:
		art_wall.free()
		var cx := (x_min + x_max) / 2.0
		var long := x_max - x_min + 8.0
		_slab(root, Vector3(cx, height / 2.0, back_z - 0.05), Vector2(long, height), Vector3.ZERO, wall_color)
		# A darker skirting band and a grime band so the bare wall reads as a wall.
		_slab(root, Vector3(cx, 0.35, back_z), Vector2(long, 0.7), Vector3.ZERO, wall_color.darkened(0.45))
		match str(p.get("wall_style", "")):
			"mall":
				# Shopfront fascia (where the signs were) and a pale upper wall.
				_slab(root, Vector3(cx, 3.55, back_z + 0.02), Vector2(long, 0.9), Vector3.ZERO, wall_color.darkened(0.55))
				_slab(root, Vector3(cx, 4.02, back_z + 0.03), Vector2(long, 0.06), Vector3.ZERO, Color("b8b2a2"))
				_slab(root, Vector3(cx, 3.08, back_z + 0.03), Vector2(long, 0.06), Vector3.ZERO, Color("b8b2a2"))
				var x := x_min
				while x < x_max:
					_slab(root, Vector3(x, height / 2.0, back_z + 0.04), Vector2(0.5, height), Vector3.ZERO, wall_color.lightened(0.12))
					x += 6.5
			"tunnel":
				var x := x_min
				while x < x_max:
					_slab(root, Vector3(x, height / 2.0, back_z + 0.05), Vector2(0.6, height), Vector3.ZERO, wall_color.darkened(0.35))
					x += 4.0
				for y in [3.55, 3.9]:
					_pipe(root, Vector3(cx, y, back_z + 0.3 + (y - 3.55)), long, Color("4a4f4a") if y < 3.7 else Color("5d4433"))
	for side in [x_min, x_max]:
		var face := 90.0 if side == x_min else -90.0
		_slab(root, Vector3(side, height / 2.0, (back_z + front_z) / 2.0), Vector2(front_z - back_z, height), Vector3(0, face, 0), wall_color.darkened(0.25))
	var roof := _slab(root, Vector3((x_min + x_max) / 2.0, height, (back_z + front_z) / 2.0), Vector2(x_max - x_min + 8.0, front_z - back_z), Vector3(90, 0, 0), Color(str(p.ceiling)))
	if p.has("skylights"):
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # daylight comes through


## A long horizontal pipe along the wall.
static func _pipe(root: Node3D, pos: Vector3, length: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.11
	tube.bottom_radius = 0.11
	tube.height = length
	tube.radial_segments = 10
	tube.rings = 1
	mesh.mesh = tube
	var metal := StandardMaterial3D.new()
	metal.albedo_color = color
	metal.roughness = 0.55
	metal.metallic = 0.3
	mesh.material_override = metal
	mesh.rotation_degrees = Vector3(0, 0, 90)
	mesh.position = pos
	root.add_child(mesh)


## Skylights in the roof: bright panels with frames, and soft shafts of grey
## daylight slanting down along the sun's direction.
static func _skylights(root: Node3D, p: Dictionary, bounds: Array) -> void:
	var spec: Dictionary = p.skylights
	var size := Vector2(float(spec.size[0]), float(spec.size[1]))
	var color := Color(str(spec.color))
	var ceiling := float(p.ceiling_y)
	var z := float(bounds[1]) + 0.4
	var spacing := float(spec.spacing)
	var x := float(bounds[0]) + spacing * 0.4
	# Which way the light falls (the shafts lean with it).
	var light_basis := Basis.from_euler(Vector3(deg_to_rad(p.light_rot[0]), deg_to_rad(p.light_rot[1]), 0))
	var down := -light_basis.z
	var shaft_texture := _shaft_texture()
	while x < float(bounds[2]) + 2.0:
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = size
		panel.mesh = quad
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = color
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		panel.material_override = glow
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.rotation_degrees = Vector3(90, 0, 0)
		panel.position = Vector3(x, ceiling - 0.02, z)
		root.add_child(panel)
		var frame := StandardMaterial3D.new()
		frame.albedo_color = Color("2a2d30")
		for k in 3:
			var bar := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.08, 0.06, size.y)
			bar.mesh = box
			bar.material_override = frame
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bar.position = Vector3(x - size.x / 2.0 + size.x * k / 2.0, ceiling - 0.05, z)
			root.add_child(bar)
		var cross := MeshInstance3D.new()
		var beam := BoxMesh.new()
		beam.size = Vector3(size.x, 0.06, 0.08)
		cross.mesh = beam
		cross.material_override = frame
		cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cross.position = Vector3(x, ceiling - 0.05, z)
		root.add_child(cross)
		# A soft pool of daylight on the floor where the shaft lands.
		var pool := SpotLight3D.new()
		pool.light_color = color
		pool.light_energy = float(spec.get("energy", 2.2))
		pool.spot_range = ceiling * 1.8
		pool.spot_angle = 24.0
		pool.spot_attenuation = 0.6
		pool.spot_angle_attenuation = 2.5
		pool.position = Vector3(x, ceiling - 0.1, z)
		pool.basis = Basis.looking_at(down, Vector3.FORWARD)
		root.add_child(pool)
		# Two crossed soft quads make a shaft that reads from any angle.
		var length := ceiling / maxf(0.2, -down.y)
		var mid := Vector3(x, ceiling, z) + down * length * 0.5
		for turn in [0.0, 90.0]:
			var shaft := MeshInstance3D.new()
			var sheet := QuadMesh.new()
			sheet.size = Vector2(size.x * 0.9, length)
			shaft.mesh = sheet
			var haze := StandardMaterial3D.new()
			haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			haze.cull_mode = BaseMaterial3D.CULL_DISABLED
			haze.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			haze.albedo_texture = shaft_texture
			haze.albedo_color = Color(color, 0.2)
			haze.disable_fog = true
			shaft.material_override = haze
			shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shaft.position = mid
			# Stand the sheet along `down`, then spin it about that axis.
			var up := -down.normalized()
			var side := up.cross(Vector3.FORWARD).normalized()
			var basis := Basis(side, up, side.cross(up)).rotated(up, deg_to_rad(turn))
			shaft.basis = basis
			root.add_child(shaft)
		x += spacing


## Bright at the top, fading to nothing at the bottom and the sides.
static func _shaft_texture() -> Texture2D:
	var image := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var v := 1.0 - y / 63.0
			var u := 1.0 - absf(x / 31.0 - 0.5) * 2.0
			image.set_pixel(x, y, Color(1, 1, 1, v * v * smoothstep(0.0, 0.6, u)))
	return ImageTexture.create_from_image(image)


## Dead neon on the back wall: tube shapes (no words), dark glass, with every
## third one still flickering faintly.
static func _dead_neon(root: Node3D, p: Dictionary, bounds: Array) -> void:
	var spec: Dictionary = p.neon
	var z := float(bounds[1]) - 1.6 + 0.15
	var y := float(spec.y)
	var colors := [Color("ff4f9a"), Color("3fe0d0"), Color("ffb347"), Color("8a7dff")]
	var x := float(bounds[0]) + 3.0
	var n := 0
	while x < float(bounds[2]):
		var color: Color = colors[n % colors.size()]
		var material: Material
		if n % 3 == 1:
			var flicker := ShaderMaterial.new()
			flicker.shader = _flicker_shader()
			flicker.set_shader_parameter("color", color)
			flicker.set_shader_parameter("seed", float(n) * 1.7)
			material = flicker
		else:
			var dead := StandardMaterial3D.new()
			dead.albedo_color = color.darkened(0.72)
			dead.roughness = 0.25
			dead.metallic_specular = 0.8
			material = dead
		_neon_shape(root, n % 3, Vector3(x, y, z), material)
		x += float(spec.spacing)
		n += 1


static func _neon_shape(root: Node3D, shape: int, at: Vector3, material: Material) -> void:
	var segments: Array = []   # [from, to] in metres, on the wall plane
	match shape:
		0:   # a star burst
			for k in 4:
				var a := PI * k / 4.0
				segments.append([Vector2(cos(a), sin(a)) * -0.55, Vector2(cos(a), sin(a)) * 0.55])
		1:   # a zigzag
			var pts := [Vector2(-0.9, -0.3), Vector2(-0.45, 0.3), Vector2(0.0, -0.3), Vector2(0.45, 0.3), Vector2(0.9, -0.3)]
			for k in pts.size() - 1:
				segments.append([pts[k], pts[k + 1]])
		_:   # an arrow
			segments.append([Vector2(-0.9, 0), Vector2(0.8, 0)])
			segments.append([Vector2(0.8, 0), Vector2(0.4, 0.35)])
			segments.append([Vector2(0.8, 0), Vector2(0.4, -0.35)])
	for seg in segments:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var tube := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = a.distance_to(b)
		cyl.radial_segments = 6
		cyl.rings = 1
		tube.mesh = cyl
		tube.material_override = material
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tube.position = at + Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, 0)
		tube.rotation = Vector3(0, 0, (b - a).angle() - PI / 2.0)
		root.add_child(tube)


static var _flicker: Shader

static func _flicker_shader() -> Shader:
	if _flicker == null:
		_flicker = Shader.new()
		_flicker.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 color : source_color;
uniform float seed = 0.0;
void fragment() {
	float t = floor(TIME * 14.0 + seed);
	float on = step(0.82, fract(sin(t * 12.9898 + seed) * 43758.5453));
	float hum = 0.18 + 0.06 * sin(TIME * 3.0 + seed);
	ALBEDO = color * mix(hum, 0.95, on);
}
"""
	return _flicker


## Caged red emergency lights along the back wall, pulsing out of step.
static func _emergency_lights(root: Node3D, p: Dictionary, bounds: Array) -> void:
	var spec: Dictionary = p.emergency
	var colors: Array = spec.get("colors", [spec.get("color", "ff3a22")])
	var z := float(bounds[1]) - 1.6 + 0.25
	var pulse := Pulse.new()
	root.add_child(pulse)
	var spacing := float(spec.spacing)
	var x := float(bounds[0]) + spacing * 0.3
	var n := 0
	while x < float(bounds[2]) + 2.0:
		# Red alarm lights pulse; the amber work lights in between hold steadier.
		var color := Color(str(colors[n % colors.size()]))
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = float(spec.energy)
		light.omni_range = float(spec.range)
		light.omni_attenuation = 1.3
		light.position = Vector3(x, float(spec.y), z + 0.3)
		root.add_child(light)
		var bulb := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 0.13
		dome.height = 0.2
		dome.is_hemisphere = true
		bulb.mesh = dome
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = color.lightened(0.3)
		bulb.material_override = glow
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.rotation_degrees = Vector3(90, 0, 0)
		bulb.position = Vector3(x, float(spec.y), z)
		root.add_child(bulb)
		var cage := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.34, 0.04, 0.2)
		cage.mesh = box
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color("1c1c1a")
		cage.material_override = dark
		cage.position = Vector3(x, float(spec.y) + 0.14, z + 0.05)
		root.add_child(cage)
		pulse.add(light, glow, color, float(spec.energy), 1.0 if n % colors.size() == 0 else 0.25)
		x += spacing
		n += 1


## Slowly pulses the emergency lights (each a little out of step).
class Pulse extends Node:
	var _lights: Array = []

	func add(light: OmniLight3D, glow: StandardMaterial3D, color: Color, energy: float, depth := 1.0) -> void:
		_lights.append([light, glow, color, energy, _lights.size() * 1.3, depth])

	func _process(_delta: float) -> void:
		var t := Time.get_ticks_msec() / 1000.0
		for entry in _lights:
			var k := 1.0 - float(entry[5]) * (0.45 - 0.45 * sin(t * 2.2 + float(entry[4])))
			entry[0].light_energy = float(entry[3]) * k
			entry[1].albedo_color = (entry[2] as Color).lightened(0.3) * (0.5 + 0.5 * k)


## A flat lit panel with a little grime noise. rot: degrees.
static func _slab(root: Node3D, pos: Vector3, size: Vector2, rot: Vector3, color: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var ramp := Gradient.new()
	ramp.set_color(0, color.darkened(0.3))
	ramp.set_color(1, color.lightened(0.08))
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.uv1_scale = Vector3(size.x / 4.0, size.y / 4.0, 1)
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = material
	mesh.position = pos
	mesh.rotation_degrees = rot
	root.add_child(mesh)
	return mesh


## A lamp hanging from the ceiling with a spotlight pool under it. Uses the
## "hanging_lamp" art when it exists, else a metal shade, bulb and cord.
static func _hanging_lamp(root: Node3D, pos: Vector3, color: Color, energy: float, light_range: float, ceiling: float) -> void:
	var lamp := Card.new()
	if lamp.setup("hanging_lamp", 0.0, 1.2, false, false, true, false):
		lamp.position = Vector3(pos.x, pos.y - lamp.height * 0.25, pos.z)
		root.add_child(lamp)
	else:
		lamp.free()
		var shade := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.06
		cone.bottom_radius = 0.38
		cone.height = 0.3
		shade.mesh = cone
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("3a4a3c")
		metal.roughness = 0.6
		shade.material_override = metal
		shade.position = pos + Vector3(0, 0.15, 0)
		root.add_child(shade)
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.09
		sphere.height = 0.18
		bulb.mesh = sphere
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = color.lightened(0.5)
		bulb.material_override = glow
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = pos
		root.add_child(bulb)
	var cord := MeshInstance3D.new()
	var line := BoxMesh.new()
	var cord_length := maxf(0.1, ceiling - pos.y)
	line.size = Vector3(0.02, cord_length, 0.02)
	cord.mesh = line
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("1a1714")
	cord.material_override = dark
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cord.position = Vector3(pos.x, pos.y + cord_length / 2.0, pos.z)
	root.add_child(cord)
	# The pool of light on the floor, plus a soft glow on the shade and wall.
	var spot := SpotLight3D.new()
	spot.light_color = color
	spot.light_energy = energy
	spot.spot_range = light_range
	spot.spot_angle = 42.0
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = true
	spot.position = pos
	spot.rotation_degrees = Vector3(-90, 0, 0)
	root.add_child(spot)
	var fill := OmniLight3D.new()
	fill.light_color = color
	fill.light_energy = energy * 0.12
	fill.omni_range = light_range * 0.8
	fill.position = pos + Vector3(0, -0.3, 0)
	root.add_child(fill)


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


## The sky painting: far behind the skylines, unlit and unfogged, tiled
## (alternately mirrored) so it fills the view wherever the camera is.
static func _sky_painting(root: Node3D, art: String, mid: float) -> void:
	for k in [-1, 0, 1]:
		var card := Card.new()
		if not card.setup(art, 60.0, 60.0, false, false, false, false):
			card.free()
			return
		card.position = Vector3(mid + k * card.width * 0.995, -8.0, -125.0)
		card.set_mirrored(k != 0)
		card.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(card)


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


static func _ground(root: Node3D, ground_name: String, p: Dictionary, mid: float,
		size := Vector2(220, 80), centre_z := -25.0) -> void:
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var info: Dictionary = DB.art(ground_name) if ground_name != "" else {}
	var file: String = info.get("file", "")
	if file != "" and ResourceLoader.exists(file):
		material.albedo_texture = load(file)
		# "tile": true means the art's height is the tile size in metres.
		var tile_spec = info.get("tile", 4.0)
		var tile := float(info.get("height", 4.0)) if tile_spec is bool else float(tile_spec)
		material.uv1_scale = Vector3(size.x / tile, size.y / tile, 1)
	elif ground_name.contains("tile"):
		material.albedo_texture = _tile_texture(Color(p.get("ground_tint", "77736a")))
		material.uv1_scale = Vector3(size.x / 2.4, size.y / 2.4, 1)
		material.roughness = 0.5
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
		material.uv1_scale = Vector3(size.x / 8.5, size.y / 8.9, 1)
	var plane := PlaneMesh.new()
	plane.size = size
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = material
	ground.position = Vector3(mid, 0, centre_z)
	root.add_child(ground)


## Square floor tiles (four across, 0.6 m each over a 2.4 m repeat) with
## dark grout, water stains and grime, for tiled floors whose art isn't made yet.
static func _tile_texture(tint: Color) -> Texture2D:
	var n := 256
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.frequency = 0.15
	var cell := n / 4
	for y in n:
		for x in n:
			var cx := x / cell
			var cy := y / cell
			var c := tint.lightened(0.08) if (cx + cy) % 2 == 0 else tint.darkened(0.04)
			c = c.darkened(0.08 + 0.3 * clampf(noise.get_noise_2d(x, y) * 0.8 + 0.5, 0.0, 1.0) + 0.05 * fine.get_noise_2d(x, y))
			if x % cell < 2 or y % cell < 2:
				c = tint.darkened(0.55)
			image.set_pixel(x, y, c)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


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
			emitter.amount = 45
			flake.size = Vector2(0.02, 0.02)
			material.albedo_color = Color(1.0, 0.88, 0.65, 0.3)
			emitter.direction = Vector3(0.2, 0.1, 0)
			emitter.gravity = Vector3(0.02, -0.01, 0)
			emitter.initial_velocity_min = 0.03
			emitter.initial_velocity_max = 0.12
			emitter.emission_box_extents = Vector3(14, 2.5, 4)
		"drips":
			# Water falling from the roof in thin streaks.
			emitter.amount = 28
			flake.size = Vector2(0.012, 0.16)
			material.albedo_color = Color(0.82, 0.9, 0.95, 0.55)
			material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			emitter.direction = Vector3(0, -1, 0)
			emitter.spread = 0.0
			emitter.gravity = Vector3(0, -12, 0)
			emitter.initial_velocity_min = 0.5
			emitter.initial_velocity_max = 1.0
			emitter.lifetime = 0.85
			emitter.preprocess = 1.0
			emitter.emission_box_extents = Vector3(14, 0.4, 4)
		"drizzle":
			emitter.amount = 150
			flake.size = Vector2(0.01, 0.26)
			material.albedo_color = Color(0.85, 0.9, 0.95, 0.3)
			material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			emitter.direction = Vector3(0.1, -1, 0)
			emitter.spread = 2.0
			emitter.gravity = Vector3(0, -16, 0)
			emitter.initial_velocity_min = 3.0
			emitter.initial_velocity_max = 4.0
			emitter.lifetime = 1.0
			emitter.preprocess = 1.0
			emitter.emission_box_extents = Vector3(16, 3, 7)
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
