extends Node3D
## Draws one simulated vehicle: model, spinning wheels, body lean, turrets that track
## their targets, armor plates that scorch and fly off, smoke, fire and dust.

const Defs := preload("res://sim/defs.gd")
const Fx := preload("res://game/fx.gd")
const Look := preload("res://game/look.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")

const PLATE_NAMES: Array[String] = ["armor_front", "armor_right", "armor_back", "armor_left"]
const BURNT := Color(0.09, 0.075, 0.065)

var v: Vehicle
var fx: Fx
var tilt := Node3D.new()
var model: Node3D
var wheels: Array = []        # {node, base: Transform3D, front: bool, r: float}
var spin := 0.0
var plates: Array = [null, null, null, null]
var plate_mats: Array = [null, null, null, null]
var guns: Array = []          # Node3D or null, per mount
var gun_h := 1.2
var paint_mat: StandardMaterial3D
var prev_pos := Vector2.ZERO
var prev_h := 0.0
var acc := Vector2.ZERO       # local (forward, right) acceleration, smoothed
var _last_vel := Vector2.ZERO
var dust: GPUParticles3D
var smoke: GPUParticles3D
var fire: GPUParticles3D
var lamp: SpotLight3D
var lamp_base := 2.0          # small bikes keep it dark until they wind up
var beacons: Array[Node3D] = []
var bang: Label3D
var dead_shown := false
var gun_lost: Array = []


func setup(veh: Vehicle, effects: Fx) -> void:
	v = veh
	fx = effects
	prev_pos = v.pos
	prev_h = v.h
	_last_vel = v.vel
	add_child(tilt)
	model = Look.model(v.model, v.paint)
	tilt.add_child(model)
	for mi in Look.meshes(model):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			if m != null and m.resource_name == "Paint" and m is StandardMaterial3D:
				paint_mat = m
				paint_mat.emission_enabled = true
				paint_mat.emission = Color(1, 0.85, 0.6)
				paint_mat.emission_energy_multiplier = 0.0
	beacons = Look.find(model, "beacon")
	if v.kind == "scrapper" or v.kind == "hothead":
		lamp_base = 0.0
	elif v.kind == "rig":
		lamp_base = 3.0
	for w in Look.find(model, "wheel_"):
		var nm := String(w.name)
		var front := nm.contains("_f") or nm.ends_with("_0l") or nm.ends_with("_0r") or nm == "wheel_f"
		var aabb := AABB()
		for mi in Look.meshes(w):
			aabb = mi.get_aabb()
		wheels.append({"node": w, "base": w.transform, "front": front, "r": maxf(0.2, aabb.size.y * 0.5)})
	for s in 4:
		var p := model.find_child(PLATE_NAMES[s], true, false) as Node3D
		plates[s] = p
		if p != null:
			var pm := (Look.mat("Plate") as StandardMaterial3D).duplicate() as StandardMaterial3D
			plate_mats[s] = pm
			for mi in Look.meshes(p):
				for i in mi.mesh.get_surface_count():
					var cur := mi.get_surface_override_material(i)
					if cur != null and cur.resource_name == "Plate":
						mi.set_surface_override_material(i, pm)
	var sock := model.find_child("socket_front", true, false) as Node3D
	if sock != null:
		gun_h = sock.position.y
	for m: Vehicle.Mount in v.mounts:
		var g := Look.model("gun_" + m.weapon)
		tilt.add_child(g)
		var l := v.mount_local(m)
		g.position = Vector3(l.x, gun_h - 0.05, l.y)
		g.rotation.y = 0.0 if m.weapon == "mines" else -Defs.SIDE_ANGLE[m.side]
		if m.weapon == "mines":
			g.position.y = gun_h * 0.55
		guns.append(g)
		gun_lost.append(not m.alive)
		g.visible = m.alive
	_make_particles()
	if true:
		lamp = SpotLight3D.new()
		lamp.light_color = Color(1.0, 0.9, 0.7)
		lamp.light_energy = 2.0 if v.kind != "rig" else 3.0
		lamp.spot_range = 22.0
		lamp.spot_angle = 32.0
		lamp.shadow_enabled = false
		lamp.position = Vector3(v.length * 0.5, 1.0, 0)
		lamp.rotation = Vector3(0, -PI / 2, 0)
		lamp.rotate_object_local(Vector3.RIGHT, -0.28)
		tilt.add_child(lamp)
	if v.team == Defs.TEAM_RAIDER:
		bang = Label3D.new()
		bang.text = "!"
		bang.font = Look.font("oswald-600")
		bang.font_size = 160
		bang.pixel_size = 0.012
		bang.modulate = Color(1.0, 0.25, 0.15)
		bang.outline_size = 24
		bang.outline_modulate = Color(0, 0, 0, 0.9)
		bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bang.no_depth_test = true
		bang.position = Vector3(0, 4.0, 0)
		bang.visible = false
		add_child(bang)


func _pp(amount: int, life: float, ramp: Gradient, vel: Vector2, grav: Vector3, size: float, additive := false, kind := "smoke") -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 1, 0)
	m.spread = 35.0
	m.initial_velocity_min = vel.x
	m.initial_velocity_max = vel.y
	m.gravity = grav
	m.damping_min = 0.5
	m.damping_max = 1.5
	m.scale_min = 0.7
	m.scale_max = 1.3
	m.angle_min = -180.0
	m.angle_max = 180.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	var cr := GradientTexture1D.new()
	cr.gradient = ramp
	m.color_ramp = cr
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(v.length * 0.25, 0.2, v.width * 0.3)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = Look.particle_mat(kind, additive)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 30, 60))
	p.emitting = false
	add_child(p)
	return p


func _make_particles() -> void:
	dust = _pp(28, 1.6, Look.grad([Color(0.78, 0.64, 0.48, 0.0), Color(0.76, 0.62, 0.46, 0.35), Color(0.8, 0.68, 0.52, 0.0)], [0.0, 0.15, 1.0]),
		Vector2(0.3, 1.2), Vector3(0, 0.4, 0), 1.6 + v.width * 0.5)
	dust.position = Vector3(-v.length * 0.45, 0.3, 0)
	smoke = _pp(24, 2.4, Look.grad([Color(0.2, 0.19, 0.18, 0.0), Color(0.18, 0.17, 0.16, 0.6), Color(0.3, 0.3, 0.3, 0.0)], [0.0, 0.1, 1.0]),
		Vector2(1.0, 2.5), Vector3(0, 2.0, 0), 1.8)
	smoke.position = Vector3(v.length * 0.2, 1.0, 0)
	fire = _pp(30, 0.7, Look.grad([Color(1, 0.9, 0.5, 1), Color(1, 0.5, 0.15, 0.9), Color(0.5, 0.1, 0.02, 0)]),
		Vector2(1.0, 3.0), Vector3(0, 3.0, 0), 1.1, true, "soft")
	fire.position = Vector3(v.length * 0.1, 0.9, 0)


## Called just before each sim tick so the view can interpolate between ticks.
func remember() -> void:
	prev_pos = v.pos
	prev_h = v.h


func after_tick() -> void:
	var a := (v.vel - _last_vel) / Sim.DT
	_last_vel = v.vel
	var local := Vector2(a.dot(v.fwd()), a.dot(v.right()))
	acc = acc.lerp(local, 0.08)


func update(alpha: float, dt: float, now: float) -> void:
	var p := prev_pos.lerp(v.pos, alpha)
	var h := lerp_angle(prev_h, v.h, alpha)
	position = Vector3(p.x, 0.0, p.y)
	rotation.y = -h
	var speed := v.vel.dot(v.fwd())
	# Body lean: squat under power, dive under braking, roll out of turns.
	var mass_k := clampf(1500.0 / v.mass, 0.25, 1.5)
	tilt.rotation.z = lerpf(tilt.rotation.z, clampf(acc.x * 0.006 * mass_k, -0.07, 0.07), 0.2)
	tilt.rotation.x = lerpf(tilt.rotation.x, clampf(-acc.y * 0.005 * mass_k, -0.08, 0.08), 0.2)
	if v.dead:
		tilt.rotation = tilt.rotation.lerp(Vector3.ZERO, 0.1)
	# Wheels.
	var steer := 0.0
	if not v.dead:
		steer = clampf(wrapf(v.want_heading - v.h, -PI, PI), -0.45, 0.45)
		if v.want_speed < 0.0:
			steer = -steer
	spin -= speed * dt / 0.4
	for w in wheels:
		var n: Node3D = w["node"]
		var r: float = w["r"]
		var b := Basis(Vector3.UP, -steer if w["front"] else 0.0) * Basis(Vector3(0, 0, 1), spin * 0.4 / r)
		n.transform = Transform3D(b, (w["base"] as Transform3D).origin)
	# Guns swing toward what they last shot at, then settle back to their side.
	for i in guns.size():
		var g: Node3D = guns[i]
		if g == null:
			continue
		var m: Vehicle.Mount = v.mounts[i]
		if not m.alive and not gun_lost[i]:
			gun_lost[i] = true
			fx.debris(g, Vector3(randf_range(-4, 4), 7.0, randf_range(-4, 4)) + Vector3(v.vel.x, 0, v.vel.y) * 0.5)
			g.visible = false
		if m.weapon == "mines" or not m.alive:
			continue
		var rest := Defs.SIDE_ANGLE[m.side]
		var want := m.aim if (m.target >= 0 or now - m.fired_at < 0.8) else rest
		g.rotation.y = lerp_angle(g.rotation.y, -want, clampf(dt * 10.0, 0.0, 1.0))
	# Plates darken as they're chewed up, and come off when they're gone.
	for s in 4:
		var pl: Node3D = plates[s]
		if pl == null:
			continue
		var mx: float = v.armor_max[s]
		var cur: float = v.armor[s]
		if mx <= 0.0:
			pl.visible = false
			continue
		if cur <= 0.0 and pl.visible:
			var out := Vector3(cos(-rotation.y + Defs.SIDE_ANGLE[s]), 0, sin(-rotation.y + Defs.SIDE_ANGLE[s]))
			fx.debris(pl, out * 7.0 + Vector3(0, 6.0, 0) + Vector3(v.vel.x, 0, v.vel.y) * 0.6)
			pl.visible = false
		elif cur > 0.0 and not pl.visible and not v.dead:
			pl.visible = true
		var pm: StandardMaterial3D = plate_mats[s]
		if pm != null:
			var frac := clampf(cur / mx, 0.0, 1.0)
			pm.albedo_color = Color(0.36, 0.37, 0.38).lerp(Color(0.1, 0.08, 0.07), (1.0 - frac) * 0.85)
	# Hit flash.
	if paint_mat != null and not v.dead:
		paint_mat.emission_energy_multiplier = clampf(1.0 - (now - v.hurt_at) / 0.12, 0.0, 1.0) * 0.8
	# Smoke, fire, dust.
	var frac_s := v.structure / maxf(1.0, v.structure_max)
	smoke.emitting = v.dead or frac_s < 0.55
	smoke.amount_ratio = 1.0 if v.dead else clampf(1.2 - frac_s * 1.8, 0.2, 1.0)
	fire.emitting = (v.dead and now - v.died_at < 9.0) or (not v.dead and (frac_s < 0.25 or v.burn > 0.0))
	var off := absf(v.pos.y) > Defs.SHOULDER
	dust.emitting = not v.dead and absf(speed) > 4.0
	dust.amount_ratio = clampf(absf(speed) / 30.0, 0.15, 1.0) * (1.0 if off else 0.35)
	if lamp != null:
		var e := 0.0 if v.dead else lamp_base
		if v.telegraph > 0.0:
			e = 9.0 if int(now * 10.0) % 2 == 0 else 0.5
		lamp.light_energy = e
		lamp.visible = e > 0.0
	# A bomb's fuse light: slow blink, frantic while it winds up.
	for b in beacons:
		var rate := 16.0 if v.telegraph > 0.0 else 3.0
		b.visible = not v.dead and int(now * rate) % 2 == 0
	if bang != null:
		bang.visible = v.telegraph > 0.0 and not v.dead
		if bang.visible:
			bang.scale = Vector3.ONE * (1.0 + 0.25 * sin(now * 30.0))
	if v.dead and not dead_shown:
		_die()


func _die() -> void:
	dead_shown = true
	if paint_mat != null:
		paint_mat.albedo_color = BURNT
		paint_mat.emission_energy_multiplier = 0.0
		paint_mat.clearcoat = 0.0
		paint_mat.roughness = 0.95
	var dark := Look.mat("Trim")
	for mi in Look.meshes(model):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			if m != null and (m.resource_name == "Light" or m.resource_name == "Tail" or m.resource_name == "Glass"):
				mi.set_surface_override_material(i, dark)
	for s in 4:
		var pl: Node3D = plates[s]
		if pl != null and pl.visible and randf() < 0.6:
			var out := Vector3(cos(-rotation.y + Defs.SIDE_ANGLE[s]), 0, sin(-rotation.y + Defs.SIDE_ANGLE[s]))
			fx.debris(pl, out * 9.0 + Vector3(0, 9.0, 0))
			pl.visible = false
	for i in guns.size():
		var g: Node3D = guns[i]
		if g != null and g.visible and randf() < 0.5:
			fx.debris(g, Vector3(randf_range(-5, 5), 10.0, randf_range(-5, 5)))
			g.visible = false
	if bang != null:
		bang.visible = false


## World position of a mount's muzzle (for flashes).
func muzzle_pos(mount_i: int) -> Vector3:
	if mount_i < guns.size() and guns[mount_i] != null:
		return (guns[mount_i] as Node3D).global_position + Vector3(0, 0.25, 0)
	return global_position + Vector3(0, gun_h, 0)
