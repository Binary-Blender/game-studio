extends Node3D
## Muzzle flashes, sparks, explosions, scorch marks, flying debris and floating text.
## Everything is pooled so a long firefight doesn't churn nodes.

const Look := preload("res://game/look.gd")

const FLASHES := 48
const SPARKS := 32
const BOOMS := 12
const SCORCH := 40

var _flash: Array[MeshInstance3D] = []
var _flash_t: Array[float] = []
var _flash_i := 0
var _flash_light: Array[OmniLight3D] = []
var _flash_light_t: Array[float] = []
var _fl_i := 0
var _sparks: Array[GPUParticles3D] = []
var _spark_i := 0
var _smoke_puffs: Array[GPUParticles3D] = []
var _puff_i := 0
var _booms: Array = []
var _boom_i := 0
var _scorch: Array[Decal] = []
var _scorch_i := 0
var _debris: Array = []   # {node, vel, spin, t}
var _texts: Array = []    # {label, t}


func _ready() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(1.2, 1.2)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_texture = Look.sprite("flash")
	fm.albedo_color = Color(1.0, 0.8, 0.45)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fm.no_depth_test = false
	qm.material = fm
	for i in FLASHES:
		var m := MeshInstance3D.new()
		m.mesh = qm
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_flash.append(m)
		_flash_t.append(0.0)
	for i in 10:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.75, 0.4)
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_flash_light.append(l)
		_flash_light_t.append(0.0)
	for i in SPARKS:
		_sparks.append(_make_sparks())
	for i in 16:
		_smoke_puffs.append(_make_puff())
	for i in BOOMS:
		_booms.append(_make_boom())
	for i in SCORCH:
		var d := Decal.new()
		d.texture_albedo = Look.sprite("scorch")
		d.modulate = Color(0.05, 0.04, 0.03, 0.0)
		d.size = Vector3(4, 3, 4)
		d.visible = false
		d.cull_mask = 1
		add_child(d)
		_scorch.append(d)


func _particles(amount: int, life: float, mat: ParticleProcessMaterial, draw_mat: Material, size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	p.process_material = mat
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = draw_mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 30, 40))
	add_child(p)
	return p


func _ppm(vmin: float, vmax: float, grav: Vector3, spread: float, ramp: Gradient, smin := 1.0, smax := 1.0, grow := false) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 1, 0)
	m.spread = spread
	m.initial_velocity_min = vmin
	m.initial_velocity_max = vmax
	m.gravity = grav
	m.damping_min = 1.0
	m.damping_max = 3.0
	m.scale_min = smin
	m.scale_max = smax
	var cr := GradientTexture1D.new()
	cr.gradient = ramp
	m.color_ramp = cr
	if grow:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(1, 1.0))
		var ct := CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
	m.angle_min = -180.0
	m.angle_max = 180.0
	return m


func _make_sparks() -> GPUParticles3D:
	var ramp := Look.grad([Color(1, 0.95, 0.7, 1), Color(1, 0.6, 0.2, 1), Color(0.8, 0.2, 0.05, 0)])
	var m := _ppm(4.0, 11.0, Vector3(0, -14, 0), 75.0, ramp, 0.5, 1.0)
	return _particles(14, 0.45, m, Look.particle_mat("soft", true), 0.22)


func _make_puff() -> GPUParticles3D:
	var ramp := Look.grad([Color(0.5, 0.46, 0.42, 0.55), Color(0.45, 0.42, 0.4, 0.0)])
	var m := _ppm(0.5, 2.0, Vector3(0, 1.2, 0), 90.0, ramp, 0.8, 1.4, true)
	return _particles(6, 1.2, m, Look.particle_mat("smoke"), 1.4)


func _make_boom() -> Dictionary:
	var fire_ramp := Look.grad([Color(1, 1, 0.85, 1), Color(1, 0.7, 0.25, 1), Color(0.9, 0.3, 0.08, 0.8), Color(0.3, 0.08, 0.02, 0)], [0.0, 0.2, 0.5, 1.0])
	var fire := _particles(20, 0.75, _ppm(2.0, 7.0, Vector3(0, 3, 0), 180.0, fire_ramp, 0.8, 1.6, true), Look.particle_mat("soft", true), 2.4)
	var smoke_ramp := Look.grad([Color(0.25, 0.22, 0.2, 0.0), Color(0.22, 0.2, 0.19, 0.75), Color(0.35, 0.33, 0.31, 0.0)], [0.0, 0.15, 1.0])
	var smoke := _particles(12, 2.4, _ppm(1.0, 4.0, Vector3(0, 2.2, 0), 180.0, smoke_ramp, 1.0, 2.0, true), Look.particle_mat("smoke"), 3.2)
	var chunk_ramp := Look.grad([Color(1, 0.8, 0.4, 1), Color(1, 0.4, 0.1, 1), Color(0.3, 0.1, 0.0, 0)])
	var chunks := _particles(26, 1.0, _ppm(7.0, 18.0, Vector3(0, -18, 0), 70.0, chunk_ramp, 0.6, 1.2), Look.particle_mat("soft", true), 0.3)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return {"fire": fire, "smoke": smoke, "chunks": chunks, "light": light, "t": 9.0, "r": 3.0}


# ---------------------------------------------------------------- triggers

func muzzle(pos: Vector3, ang: float, kind: String) -> void:
	var m := _flash[_flash_i]
	_flash_t[_flash_i] = 0.05 if kind == "bullet" else 0.09
	_flash_i = (_flash_i + 1) % FLASHES
	m.global_position = pos + Vector3(cos(ang), 0, sin(ang)) * 0.4
	var s := 0.7
	match kind:
		"shell":
			s = 1.5
		"rocket":
			s = 1.3
		"flame":
			s = 0.0
	m.scale = Vector3.ONE * s * randf_range(0.8, 1.2)
	m.visible = s > 0.0
	if kind != "bullet" and kind != "flame":
		_light(pos, 3.0, 0.08)
	elif randf() < 0.25:
		_light(pos, 1.2, 0.04)


func _light(pos: Vector3, energy: float, t: float) -> void:
	var l := _flash_light[_fl_i]
	_flash_light_t[_fl_i] = t
	_fl_i = (_fl_i + 1) % _flash_light.size()
	l.global_position = pos + Vector3(0, 0.6, 0)
	l.light_energy = energy
	l.visible = true


func sparks(pos: Vector3, col := Color(1, 0.8, 0.4), big := false) -> void:
	var p := _sparks[_spark_i]
	_spark_i = (_spark_i + 1) % SPARKS
	p.global_position = pos
	p.amount_ratio = 1.0 if big else 0.6
	p.restart()


func puff(pos: Vector3) -> void:
	var p := _smoke_puffs[_puff_i]
	_puff_i = (_puff_i + 1) % _smoke_puffs.size()
	p.global_position = pos
	p.restart()


var _boom_frame := -1
var _boom_count := 0


func boom(pos: Vector3, radius: float, scorch := true) -> void:
	# A pack going up at once: the first few get the full show, the rest just fire.
	var f := Engine.get_process_frames()
	if f != _boom_frame:
		_boom_frame = f
		_boom_count = 0
	_boom_count += 1
	var full := _boom_count <= 3
	var b: Dictionary = _booms[_boom_i]
	_boom_i = (_boom_i + 1) % BOOMS
	var k := clampf(radius / 3.0, 0.5, 2.5)
	for key in ["fire", "smoke", "chunks"]:
		var p: GPUParticles3D = b[key]
		if not full and key != "fire":
			p.emitting = false
			continue
		p.global_position = pos + Vector3(0, 0.6, 0)
		p.scale = Vector3.ONE
		(p.draw_pass_1 as QuadMesh).size = Vector2.ONE * ({"fire": 2.4, "smoke": 2.8, "chunks": 0.3}[key]) * (0.6 + 0.4 * k)
		var pm: ParticleProcessMaterial = p.process_material
		var e: Vector3 = {"fire": Vector3(1, 1, 1), "smoke": Vector3(1, 1, 1), "chunks": Vector3(0.5, 0.5, 0.5)}[key]
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = radius * 0.3 * e.x
		p.restart()
	var l: OmniLight3D = b["light"]
	l.global_position = pos + Vector3(0, 2.0, 0)
	l.omni_range = radius * 5.0
	l.visible = full
	b["t"] = 0.0
	b["r"] = radius
	if scorch:
		var d := _scorch[_scorch_i]
		_scorch_i = (_scorch_i + 1) % SCORCH
		d.global_position = Vector3(pos.x, 0.0, pos.z)
		d.rotation.y = randf() * TAU
		d.size = Vector3(radius * 2.2, 3.0, radius * 2.2)
		d.modulate = Color(0.05, 0.04, 0.03, 0.85)
		d.visible = true
		d.set_meta("t", 0.0)


## A part thrown off a car: armor plates, guns.
func debris(src: Node3D, vel: Vector3) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_transform = src.global_transform
	var copy := src.duplicate()
	copy.transform = Transform3D.IDENTITY
	copy.visible = true
	holder.add_child(copy)
	# Pivot about the part's own centre so it tumbles naturally.
	var aabb := AABB()
	for mi in Look.meshes(copy):
		aabb = mi.get_aabb() if aabb.size == Vector3.ZERO else aabb.merge(mi.get_aabb())
	var c := aabb.get_center()
	copy.position = -c
	holder.global_position += holder.global_basis * c
	_debris.append({"node": holder, "vel": vel, "spin": Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9)), "t": 0.0})


func text(pos: Vector3, s: String, col: Color, size := 64) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = Look.font("oswald-600")
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	add_child(l)
	l.global_position = pos
	_texts.append({"label": l, "t": 0.0})


func _process(dt: float) -> void:
	for i in FLASHES:
		if _flash_t[i] > 0.0:
			_flash_t[i] -= dt
			if _flash_t[i] <= 0.0:
				_flash[i].visible = false
	for i in _flash_light.size():
		if _flash_light_t[i] > 0.0:
			_flash_light_t[i] -= dt
			if _flash_light_t[i] <= 0.0:
				_flash_light[i].visible = false
	for b in _booms:
		if b["t"] < 2.0:
			b["t"] += dt
			var l: OmniLight3D = b["light"]
			var k := clampf(1.0 - b["t"] / 0.45, 0.0, 1.0)
			l.light_energy = 14.0 * k * k * clampf(b["r"] / 3.0, 0.6, 2.0)
			if k <= 0.0:
				l.visible = false
	for d in _scorch:
		if d.visible:
			var t: float = d.get_meta("t") + dt
			d.set_meta("t", t)
			if t > 25.0:
				d.modulate.a = maxf(0.0, d.modulate.a - dt * 0.2)
				if d.modulate.a <= 0.0:
					d.visible = false
	var keep: Array = []
	for db in _debris:
		var n: Node3D = db["node"]
		db["t"] += dt
		var v: Vector3 = db["vel"]
		v.y -= 22.0 * dt
		n.global_position += v * dt
		if n.global_position.y < 0.15 and v.y < 0.0:
			n.global_position.y = 0.15
			v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
			db["spin"] *= 0.5
		db["vel"] = v
		var sp: Vector3 = db["spin"]
		n.rotate_x(sp.x * dt)
		n.rotate_y(sp.y * dt)
		n.rotate_z(sp.z * dt)
		if db["t"] > 6.0:
			n.queue_free()
		else:
			keep.append(db)
	_debris = keep
	var kt: Array = []
	for tx in _texts:
		var l: Label3D = tx["label"]
		tx["t"] += dt
		l.global_position.y += dt * 2.5
		l.modulate.a = clampf(1.6 - tx["t"], 0.0, 1.0)
		if tx["t"] > 1.6:
			l.queue_free()
		else:
			kt.append(tx)
	_texts = kt
