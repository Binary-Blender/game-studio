extends Node3D
## The site as you see it: the land, the buildings, the crew, the light and the weather. It
## reads sim/site.gd and never changes it, except to say where falling pieces landed.

const Fx := preload("res://game/fx.gd")
const Land := preload("res://game/land.gd")
const Look := preload("res://game/look.gd")
const Pieces := preload("res://game/pieces.gd")
const Rig := preload("res://game/camera_rig.gd")
const Scenery := preload("res://game/scenery.gd")
const VIEWS := {"excavator": preload("res://game/excavator_view.gd"), "truck": preload("res://game/truck_view.gd"), "dozer": preload("res://game/dozer_view.gd")}

signal happened(what: String, machine: int, at: Vector3)

var site
var land := Land.new()
var pieces := Pieces.new()
var fx := Fx.new()
var rig := Rig.new()
var crew: Array = []
var sun := DirectionalLight3D.new()

var _bucket_at := Vector3.ZERO


func setup(site_) -> void:
	site = site_
	_light()
	add_child(land)
	land.setup(site)
	var scenery := Scenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.setup(site)
	add_child(pieces)
	pieces.setup(site)
	pieces.landed.connect(_landed)
	add_child(fx)
	for m in site.machines:
		var v: Node3D = VIEWS[m.kind].new()
		add_child(v)
		v.setup(m, site)
		crew.append(v)
	rig.ground = site.ground
	add_child(rig)
	rig.jump()
	rig.make_current()


func _light() -> void:
	sun.rotation = Vector3(-0.52, 2.35, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 2.4
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.28
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	var env := Environment.new()
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.sky_material = Look.shader("sky", {"photo": Look.texture("sky"), "haze": Color(0.6, 0.62, 0.64), "ground": Color(0.32, 0.32, 0.3), "sun_tint": Color(1.0, 0.85, 0.6)})
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.04
	env.adjustment_contrast = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.62, 0.64)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## Paused: the machines fall silent.
func quiet(on: bool) -> void:
	for v in crew:
		v.quiet(on)


## After every tick of the sim.
func tick() -> void:
	for v in crew:
		v.tick()
	for e: Array in site.events:
		_event(e[0], e[1], e[2])
	site.events.clear()


func _event(what: String, who: int, at: Vector3) -> void:
	match what:
		"falls":
			var b = site.buildings[int(at.x)]
			pieces.falls(int(at.x), int(at.y), _bucket_at)
			if int(at.y) % 3 == 0:
				fx.burst("dust", b.where[int(at.y)], Vector3.UP, 0.8)
			return
		"lands":
			return
		"strike":
			_bucket_at = at
			Audio.play("strike", randf_range(0.85, 1.1), _far(at))
			fx.burst("chips", at, (Vector3(site.machines[who].pos.x, at.y + 2.0, site.machines[who].pos.y) - at).normalized())
			fx.burst("dust", at)
		"scoop":
			at.y = site.ground.height(at.x, at.z)
			Audio.play("scoop", randf_range(0.85, 1.15), _far(at))
			pieces.crush(Vector2(at.x, at.z), 1.5)
			fx.burst("soil" if site.machines[who].bucket.x > site.machines[who].bucket.y else "dust", at, Vector3.UP, 0.7)
		"load":
			at.y = site.ground.height(at.x, at.z) + 2.6
			Audio.play("load", randf_range(0.85, 1.15), _far(at))
			fx.burst("soil" if site.machines[who].kind != "" and site.trucks()[0].load_.y < 0.1 else "dust", at, Vector3.UP, 0.5)
		"tipped":
			at.y = site.ground.height(at.x, at.z)
			Audio.play("tip", randf_range(0.9, 1.1), _far(at))
			fx.burst("cloud", at, Vector3.UP, 0.8)
	happened.emit(what, who, at)


func _landed(at: Vector3, size: float, speed: float) -> void:
	var near := clampf(1.0 - rig.global_position.distance_to(at) / 90.0, 0.15, 1.0)
	fx.burst("cloud" if size > 0.18 else "dust", at, Vector3.UP, clampf(speed / 6.0, 0.4, 1.3))
	rig.shake(minf(size * speed * 0.03, 0.18) * near)
	Audio.play("crash_big" if size * speed > 1.6 else "crash", randf_range(0.8, 1.15), _far(at))


## How many decibels quieter something is for being that far from the camera.
func _far(at: Vector3) -> float:
	return clampf((rig.global_position.distance_to(at) - 22.0) * 0.22, 0.0, 22.0)


## Every frame. a: how far between the last two ticks.
func show_at(a: float, dt: float) -> void:
	for v in crew:
		v.show_at(a, dt)
		if v.m.spec.tracks and absf(v.m.speed) > 0.3:
			pieces.crush(v.m.pos, 2.1)
	land.refresh()
	land.sharpen(rig.global_position)
	land.show_river(site.river)
	pieces.refresh()
	rig.step(dt)
