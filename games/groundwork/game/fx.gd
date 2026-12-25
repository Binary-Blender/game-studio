extends Node3D
## Dust, chips and flying soil. Particle systems are made once and reused.

const Look := preload("res://game/look.gd")

const POOL := 7

## kind: [colour a, colour b, how many, speed, spread degrees, gravity, size, seconds, soft]
const KINDS := {
	"dust": [Color(0.62, 0.57, 0.5, 0.5), Color(0.5, 0.46, 0.4, 0.4), 12, 2.6, 80.0, -0.3, 1.5, 1.9, true],
	"cloud": [Color(0.64, 0.6, 0.53, 0.55), Color(0.52, 0.48, 0.42, 0.45), 16, 3.8, 88.0, -0.35, 2.6, 2.8, true],
	"chips": [Color(0.55, 0.5, 0.44), Color(0.38, 0.35, 0.32), 16, 6.0, 55.0, 12.0, 0.13, 0.9, false],
	"soil": [Color(0.2, 0.14, 0.09), Color(0.3, 0.22, 0.15), 18, 3.0, 60.0, 11.0, 0.14, 0.7, false],
	"splash": [Color(0.55, 0.52, 0.44, 0.8), Color(0.7, 0.68, 0.62, 0.7), 26, 6.0, 40.0, 12.0, 0.4, 1.1, true],
	"smoke": [Color(0.12, 0.12, 0.12, 0.22), Color(0.2, 0.2, 0.2, 0.16), 6, 1.4, 14.0, -1.2, 0.5, 1.3, true],
}

var _pools := {}
var _next := {}
static var _mats := {}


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
	p.initial_velocity_max = KINDS[kind][3] * clampf(strength, 0.3, 1.6)
	p.initial_velocity_min = p.initial_velocity_max * 0.3
	p.restart()
	p.emitting = true


func _make(kind: String) -> CPUParticles3D:
	var k: Array = KINDS[kind]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	p.amount = k[2]
	p.lifetime = k[7]
	p.spread = k[4]
	p.gravity = Vector3(0, -k[5], 0)
	p.scale_amount_min = k[6] * 0.6
	p.scale_amount_max = k[6] * 1.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.angle_max = 360.0
	if k[8]:
		p.damping_min = 1.5
		p.damping_max = 2.5
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = k[6] * 0.4
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.45))
		grow.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = grow
	var quad := QuadMesh.new()
	quad.material = _mat(k[8])
	p.mesh = quad
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([k[0], k[1]])
	p.color_initial_ramp = g
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	return p


static func _mat(soft: bool) -> StandardMaterial3D:
	if not _mats.has(soft):
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.albedo_texture = _puff(soft)
		m.disable_receive_shadows = true
		_mats[soft] = m
	return _mats[soft]


## A soft ragged puff, or a chip with corners.
static func _puff(soft: bool) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.frequency = 0.05
	n.seed = 4
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 31.5
			var a := 0.0
			if soft:
				a = clampf(1.0 - p.length(), 0.0, 1.0)
				a = smoothstep(0.0, 0.7, a) * (0.55 + 0.6 * n.get_noise_2d(x, y))
			else:
				a = 1.0 if absf(p.x) * 0.8 + absf(p.y) < 0.75 + 0.3 * n.get_noise_2d(x * 3, y * 3) else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
