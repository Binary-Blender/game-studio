extends Node3D
## The small celebrations and accidents: turf and sand kicked up, splashes, confetti, the
## ball's trail, and rings of light. Particle systems are made once and reused.

const Look := preload("res://game/look.gd")

const POOL := 5

## kind: [colours, how many, speed, spread degrees, gravity, size, seconds, glowing]
const KINDS := {
	"turf": [[Color(0.3, 0.5, 0.15), Color(0.45, 0.6, 0.2)], 14, 5.0, 50.0, 12.0, 0.22, 0.7, false],
	"sand": [[Color(0.95, 0.85, 0.62), Color(0.85, 0.72, 0.5)], 34, 7.0, 40.0, 14.0, 0.3, 0.9, false],
	"dust": [[Color(0.72, 0.45, 0.3, 0.8), Color(0.6, 0.36, 0.23, 0.7)], 26, 4.0, 60.0, 5.0, 0.4, 1.3, false],
	"leaves": [[Color(0.25, 0.45, 0.15), Color(0.4, 0.55, 0.2)], 18, 3.0, 180.0, 5.0, 0.24, 1.3, false],
	"splash": [[Color(0.9, 0.98, 1.0), Color(0.65, 0.9, 0.95)], 60, 11.0, 28.0, 16.0, 0.42, 1.2, false],
	"spark": [[Color(1.0, 0.85, 0.4), Color(1.0, 0.6, 0.2)], 16, 6.0, 180.0, 4.0, 0.16, 0.6, true],
	"smoke": [[Color(0.95, 0.95, 0.95, 0.75), Color(0.7, 0.7, 0.7, 0.6)], 34, 9.0, 30.0, -1.0, 1.5, 1.8, false],
	"puff": [[Color(1.0, 0.93, 0.88, 0.6), Color(1.0, 0.85, 0.78, 0.4)], 26, 5.0, 70.0, 0.5, 3.0, 2.0, false],
	"ring": [[Color(1.0, 0.8, 0.25), Color(1.0, 0.95, 0.6)], 60, 9.0, 180.0, 3.0, 0.3, 1.1, true],
	"confetti": [[Color(0.95, 0.25, 0.2), Color(0.2, 0.65, 0.95), Color(1.0, 0.8, 0.2), Color(0.35, 0.8, 0.35), Color(0.9, 0.45, 0.85)], 130, 13.0, 32.0, 9.0, 0.2, 2.8, false],
}

var _pools := {}
var _next := {}
var _trail: MeshInstance3D
var _points: Array[Vector3] = []


func _ready() -> void:
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.material_override = Look.shader("spots")
	add_child(_trail)


func burst(kind: String, at: Vector3, dir := Vector3.UP, strength := 1.0) -> void:
	if not _pools.has(kind):
		_pools[kind] = []
		_next[kind] = 0
	var pool: Array = _pools[kind]
	var p: CPUParticles3D
	if pool.size() < POOL:
		p = _make(kind)
		pool.append(p)
		add_child(p)
	else:
		p = pool[_next[kind]]
		_next[kind] = (_next[kind] + 1) % POOL
	p.position = at
	p.direction = dir
	p.initial_velocity_max = KINDS[kind][2] * clampf(strength, 0.3, 1.6)
	p.initial_velocity_min = p.initial_velocity_max * 0.35
	p.restart()
	p.emitting = true


func _make(kind: String) -> CPUParticles3D:
	var k: Array = KINDS[kind]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	p.amount = k[1]
	p.lifetime = k[6]
	p.spread = k[3]
	p.gravity = Vector3(0, -k[4], 0)
	p.scale_amount_min = k[5] * 0.6
	p.scale_amount_max = k[5] * 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.material = Look.particle_mat(k[7])
	p.mesh = quad
	var colours: Array = k[0]
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT if colours.size() > 2 else Gradient.GRADIENT_INTERPOLATE_LINEAR
	var offsets := PackedFloat32Array()
	for i in colours.size():
		offsets.append(float(i) / colours.size() if colours.size() > 2 else float(i))
	g.offsets = offsets
	g.colors = PackedColorArray(colours)
	p.color_initial_ramp = g
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	return p


# --- the ball's trail -----------------------------------------------------------------------

func clear_trail() -> void:
	_points.clear()
	(_trail.mesh as ImmediateMesh).clear_surfaces()


func trail(at: Vector3, camera: Camera3D, colour: Color, flying: bool) -> void:
	if flying and (_points.is_empty() or _points[-1].distance_to(at) > 0.5):
		_points.append(at)
	elif not flying and not _points.is_empty():
		_points.pop_front()
	if _points.size() > 44:
		_points.pop_front()
	var mesh := _trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if _points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size():
		var t := float(i) / (_points.size() - 1)
		var along := (_points[mini(i + 1, _points.size() - 1)] - _points[maxi(i - 1, 0)])
		# Never wide on the screen, and gone where it would pass close by the camera.
		var away := camera.global_position.distance_to(_points[i])
		var side := along.cross(camera.global_position - _points[i]).normalized() * minf(0.06 + 0.26 * t, away * 0.011)
		var seen := t * t * 0.7 * clampf((away - 4.0) / 8.0, 0.0, 1.0)
		mesh.surface_set_color(Color(colour, seen))
		mesh.surface_add_vertex(_points[i] - side)
		mesh.surface_set_color(Color(colour, seen))
		mesh.surface_add_vertex(_points[i] + side)
	mesh.surface_end()
