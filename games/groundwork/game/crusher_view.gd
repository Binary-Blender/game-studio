extends "res://game/machine_view.gd"
## The crusher: flywheels turning, rubble sinking in the hopper, stones riding up the belt and
## pouring off the end, and the magnet's steel piling up beside it.

const FOOT := Vector2(-1.3, 1.02)      # the belt's two ends, along and up
const HEAD := Vector2(8.1, 3.4)
const STONES := 70
const FAST := 2.6                # metres a second

var _spin := 0.0
var _turning := 0.0              # how fast the jaw is going, 0..1
var _belt := 0.0
var _stones: MultiMesh
var _laid: Array = []            # each stone: how far along, and is it there
var _pour: CPUParticles3D
var _grind: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _build(meshes: Dictionary) -> void:
	add_part(meshes, "body", self)
	add_tracks(meshes, 2.3, 0.5, 0.45, 1.2)
	for side: int in [0, 1]:
		add_part(meshes, "flywheel", self, Vector3(-0.95, 2.75, 1.06 if side == 0 else -1.06), "flywheel%d" % side)
	var full := MeshInstance3D.new()
	full.mesh = Look.parts("truck").heap
	full.material_override = Look.load_mat()
	full.set_instance_shader_parameter("rubble", 1.0)
	add_child(full)
	part["full"] = full
	_stones = MultiMesh.new()
	_stones.transform_format = MultiMesh.TRANSFORM_3D
	_stones.use_custom_data = true
	_stones.mesh = meshes.stone
	_stones.instance_count = STONES
	var n := MultiMeshInstance3D.new()
	n.multimesh = _stones
	n.material_override = Look.built()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	for i in STONES:
		_laid.append([float(i) / STONES, false, _rng.randf_range(-0.3, 0.3), Basis(Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), _rng.randf() * TAU) * _rng.randf_range(0.6, 1.25)])
	_pour = CPUParticles3D.new()
	_pour.amount = 60
	_pour.lifetime = 0.75
	_pour.local_coords = false
	_pour.emitting = false
	_pour.position = Vector3(HEAD.x + 0.25, HEAD.y - 0.25, 0)
	_pour.direction = Vector3(1, -0.2, 0)
	_pour.spread = 9.0
	_pour.initial_velocity_min = 0.7
	_pour.initial_velocity_max = 1.5
	_pour.gravity = Vector3(0, -9.8, 0)
	_pour.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_pour.emission_box_extents = Vector3(0.08, 0.05, 0.3)
	_pour.scale_amount_min = 0.5
	_pour.scale_amount_max = 1.25
	_pour.angle_max = 360.0
	_pour.mesh = _chip()
	_pour.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pour)
	_grind = _noise("crush", 1.0)


static func _chip() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.09, 0.07, 0.08)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.5, 0.48, 0.45)
	look.roughness = 1.0
	m.material = look
	return m


func _read() -> Dictionary:
	var out := super()
	out.merge({"hopper": m.hopper})
	return out


func _roll(by: float, turned: float) -> void:
	roll_tracks(by, turned)


func _pose(a: float, dt: float) -> void:
	_turning = move_toward(_turning, 1.0 if m.running else (0.35 if m.hopper > 0.0 else 0.0), dt * 0.7)
	_spin = wrapf(_spin - dt * 13.0 * _turning, -PI, PI)
	for side in 2:
		part["flywheel%d" % side].rotation.z = _spin
	var full := mix("hopper", a) / float(m.HOLDS)
	var heap: MeshInstance3D = part.full
	heap.visible = full > 0.02
	heap.position = Vector3(-5.55, 2.0 + 0.75 * minf(full, 1.0), 0)
	heap.scale = Vector3(0.58, 0.35 + 0.65 * full, 0.66 + 0.06 * minf(full, 1.0))
	if m.running and dt > 0.0:                                 # the whole thing shakes a little
		position += _up * 0.008 * sin(Time.get_ticks_msec() * 0.07)
	_run_belt(dt)
	_pour.emitting = m.pouring and dt > 0.0
	_pour.speed_scale = 1.0 if dt > 0.0 else 0.0


## Stones get on at the bottom while it's crushing and ride to the top.
func _run_belt(dt: float) -> void:
	if not m.running and _turning < 0.01 and dt > 0.0:
		return
	var way := HEAD - FOOT
	var up := way.orthogonal().normalized() * -1.0
	var step := dt * FAST / way.length() if m.running else 0.0
	for i in STONES:
		var s: Array = _laid[i]
		s[0] += step
		if s[0] > 1.0:
			s[0] -= 1.0
			s[1] = m.running
		if not s[1]:
			_stones.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, 1, 0)))
			continue
		var p: Vector2 = FOOT + way * float(s[0]) + up * 0.06
		_stones.set_instance_transform(i, Transform3D(s[3], Vector3(p.x, p.y, s[2])))


func _sound(dt: float) -> void:
	super(dt)
	if DisplayServer.get_name() == "headless" or _grind.stream == null:
		return
	if m.running and not _grind.playing:
		_grind.play()
	_grind.volume_db = lerpf(_grind.volume_db, 0.0 if m.running else -40.0, 1.0 - exp(-dt * 3.0))
	if not m.running and _grind.playing and _grind.volume_db < -34.0:
		_grind.stop()


func quiet(on: bool) -> void:
	super(on)
	_grind.stream_paused = on


func box() -> AABB:
	return AABB(Vector3(-6.4, 0, -1.7), Vector3(14.6, 3.7, 3.4))
