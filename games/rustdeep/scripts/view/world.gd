extends Node3D
## The room in 3D under an isometric camera (docs/design.md, "Art direction"): the
## floor, walls and pillars, and one placeholder model per robot that follows its
## simulated position. Simulation x, y become x, z here. Robots animate by moving
## their parts: a walk bob, a lunge when they swing, a tilt when wrecked.

const Unit := preload("res://scripts/sim/unit.gd")
const Models := preload("res://scripts/view/models.gd")

const CREW_COLOUR := Color(0.25, 0.78, 0.74)
const ENEMY_COLOUR := Color(0.93, 0.42, 0.18)
const ZOOM_MIN := 8.0
const ZOOM_MAX := 20.0
## The camera looks along +x +z, so the room's x = 0 and z = 0 walls are nearest.
const YAW := -135.0
const PITCH := -38.0

var sim
var camera := Camera3D.new()
var zoom := 13.0
## where the camera looks (on the floor), eased toward `focus`
var look := Vector3.ZERO
var focus := Vector3.ZERO
## true: the camera stays where it's put (the Arcade cover)
var hold_camera := false
var _models := {}     # unit id -> Node3D
var _lunge := {}      # unit id -> seconds left
var _flash := {}      # unit id -> seconds left
var _gone := {}       # enemy id -> seconds since it fell
var _t := 0.0


func build(s) -> void:
	sim = s
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.055, 0.065)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.42, 0.46, 0.55)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -110, 0)
	sun.light_energy = 0.75
	sun.light_color = Color(1.0, 0.92, 0.82)
	add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Vector3(PITCH, YAW, 0)
	camera.near = 0.1
	camera.far = 200.0
	add_child(camera)
	_build_room()
	look = _centre3()
	focus = look
	_place_camera()


func _build_room() -> void:
	var w: float = sim.size.x
	var d: float = sim.size.y
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(w, d)
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.position = Vector3(w / 2.0, 0, d / 2.0)
	floor.material_override = Models.floor_material(w, d)
	add_child(floor)
	# Far walls tall, near walls a low lip so they never hide the crew.
	_box(Vector3(w / 2.0, 1.5, d + 0.25), Vector3(w + 1.0, 3.0, 0.5), Models.WALL)
	_box(Vector3(w + 0.25, 1.5, d / 2.0), Vector3(0.5, 3.0, d), Models.WALL)
	_box(Vector3(w / 2.0, 0.15, -0.25), Vector3(w + 1.0, 0.3, 0.5), Models.WALL)
	_box(Vector3(-0.25, 0.15, d / 2.0), Vector3(0.5, 0.3, d), Models.WALL)
	for r: Rect2 in sim.pillars:
		var c := r.get_center()
		_box(Vector3(c.x, 1.2, c.y), Vector3(r.size.x, 2.4, r.size.y), Models.PILLAR)
		_box(Vector3(c.x, 0.1, c.y), Vector3(r.size.x + 0.3, 0.2, r.size.y + 0.3), Models.TRIM)
	# Warm work lamps on a few pillars: the light the crew fights by.
	for i in mini(3, sim.pillars.size()):
		var r: Rect2 = sim.pillars[i * 2 % sim.pillars.size()]
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(r.get_center().x, 2.6, r.get_center().y)
		lamp.light_color = Color(1.0, 0.66, 0.32)
		lamp.light_energy = 1.6
		lamp.omni_range = 7.0
		add_child(lamp)


func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = mat
	add_child(m)


## Brings the models in line with the simulation; called every frame.
func sync(delta: float, events: Array) -> void:
	_t += delta
	for e: Dictionary in events:
		match e["type"]:
			"swing":
				_lunge[e["from"]] = 0.18
			"hit":
				_flash[e["to"]] = 0.12
	for u: Unit in sim.units:
		var m: Node3D = _models.get(u.id)
		if m == null:
			m = Models.make(u.kind, CREW_COLOUR if u.side == Unit.CREW else ENEMY_COLOUR)
			add_child(m)
			_models[u.id] = m
		_pose(u, m, delta)
	_place_camera_toward(delta)


func _pose(u: Unit, m: Node3D, delta: float) -> void:
	var at := Vector3(u.pos.x, 0, u.pos.y)
	var body: Node3D = m.get_node("Body")
	var ring: MeshInstance3D = m.get_node("Ring")
	if not u.alive():
		if u.side == Unit.ENEMY:
			var gone: float = _gone.get(u.id, 0.0) + delta
			_gone[u.id] = gone
			m.scale = Vector3.ONE * maxf(0.01, 1.0 - gone * 1.6)
			m.visible = gone < 0.6
		else:
			body.rotation_degrees.z = 70.0
			body.position.y = -0.25
			ring.visible = true
			Models.set_ring(ring, Color(0.5, 0.5, 0.5), false)
		m.position = at
		return
	m.visible = true
	m.scale = Vector3.ONE
	body.rotation_degrees.z = 0.0
	var lunge: float = _lunge.get(u.id, 0.0)
	if lunge > 0.0:
		_lunge[u.id] = lunge - delta
		at += Vector3(u.facing.x, 0, u.facing.y) * sin(lunge / 0.18 * PI) * 0.35
	m.position = at
	var want := atan2(u.facing.x, u.facing.y)
	m.rotation.y = lerp_angle(m.rotation.y, want, minf(1.0, delta * 14.0))
	var hover: float = m.get_meta("hover", 0.0)
	var bob := sin(_t * 11.0 + u.id) * 0.05 if u.moving else 0.0
	if hover > 0.0:
		bob = sin(_t * 3.0 + u.id) * 0.08
	body.position.y = hover + bob
	Models.walk(m, _t * 11.0 + u.id, u.moving)
	var flash: float = _flash.get(u.id, 0.0)
	_flash[u.id] = maxf(0.0, flash - delta)
	Models.flash(m, flash > 0.0)
	var colour := CREW_COLOUR if u.side == Unit.CREW else ENEMY_COLOUR
	Models.set_ring(ring, Color(1, 1, 1) if u.controlled else colour, u.controlled)


func _centre3() -> Vector3:
	return Vector3(sim.size.x / 2.0, 0, sim.size.y / 2.0)


## The camera follows the controlled robot, or the middle of the crew.
func _place_camera_toward(delta: float) -> void:
	if hold_camera:
		_place_camera()
		return
	var c: Unit = sim.controlled()
	if c != null:
		focus = Vector3(c.pos.x, 0, c.pos.y)
	else:
		var sum := Vector2.ZERO
		var n := 0
		for u: Unit in sim.crew():
			if u.alive():
				sum += u.pos
				n += 1
		if n:
			focus = Vector3(sum.x / n, 0, sum.y / n)
	look = look.lerp(focus, minf(1.0, delta * 3.0))
	_place_camera()


func _place_camera() -> void:
	camera.size = zoom
	# The crew cards cover the bottom of the screen, so the crew sits a little high.
	camera.v_offset = 0.0 if hold_camera else -zoom * 0.07
	var ahead := -camera.basis.z
	camera.position = look - ahead * 30.0


func set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	_place_camera()


## The floor point (simulation metres) under a screen point, or Vector2.INF.
func floor_at(screen: Vector2) -> Vector2:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector2.INF
	var t := -from.y / dir.y
	var p := from + dir * t
	return Vector2(p.x, p.z)


## Where a floor point (simulation metres, at height `h`) is on screen.
func screen_at(p: Vector2, h := 0.0) -> Vector2:
	return camera.unproject_position(Vector3(p.x, h, p.y))
