extends Node3D
## The 3D highway: lighting, ground, scenery, every vehicle, shots in flight,
## mines, the camera and mouse picking. Runs the Sim at 60 ticks a second.

const Bot := preload("res://sim/bot.gd")
const Brains := preload("res://sim/brains.gd")
const Defs := preload("res://sim/defs.gd")
const Fx := preload("res://game/fx.gd")
const Look := preload("res://game/look.gd")
const Road := preload("res://sim/road.gd")
const Scenery := preload("res://game/scenery.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")
const VehicleView := preload("res://game/vehicle_view.gd")

signal sim_events(events: Array)

const TRACERS := 160

var sim: Sim
var running := false
var paused := false
var attract := false        # title screen: the bot drives
var bot: Bot

var cam: Camera3D
var fx: Fx
var scenery: Scenery
var ground: MeshInstance3D
var road_mesh: MeshInstance3D
var _road: Road             # the road road_mesh was built for
var focus_s := 0.0          # where the camera's focus is along the road
var cam_yaw := 0.0          # the road's heading the camera has swung round to
var sun: DirectionalLight3D
var views := {}             # vehicle id -> VehicleView
var _tracers: Array[MeshInstance3D] = []
var _rockets := {}          # projectile id -> Node3D
var _flames: Array[MeshInstance3D] = []
var _mines := {}            # mine id -> Node3D
var _crates := {}           # crate id -> Node3D
var _beams: Array[MeshInstance3D] = []   # rocket-truck lock-on lines
var _locks: Array[MeshInstance3D] = []   # and the rings on what they've locked
const CRATE_COLOR := {"armor": Color(0.35, 0.65, 1.0), "ammo": Color(1.0, 0.78, 0.25), "repair": Color(0.4, 1.0, 0.5)}
const CRATE_NAME := {"armor": "ARMOR", "ammo": "AMMO", "repair": "REPAIR"}
var station_ring: MeshInstance3D
var hover_ring: MeshInstance3D
var tail_ring: MeshInstance3D
var arcs: Node3D
var _arc_meshes := {}       # side -> MeshInstance3D
var hover_id := -1
var shake := 0.0
var zoom := 46.0
var focus := Vector3.ZERO
var alpha := 0.0


func _ready() -> void:
	_build_environment()
	# Desert everywhere, a hair below the road ribbon that's laid over it per haul.
	ground = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(720, 720)
	ground.mesh = pm
	var rm := _ground_mat()
	var gm := rm.duplicate() as ShaderMaterial
	gm.set_shader_parameter("desert_only", true)
	ground.material_override = gm
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	road_mesh = MeshInstance3D.new()
	road_mesh.material_override = rm
	road_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road_mesh)
	scenery = Scenery.new()
	add_child(scenery)
	fx = Fx.new()
	add_child(fx)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 1.0
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	var tm := BoxMesh.new()
	tm.size = Vector3(2.2, 0.07, 0.07)
	tm.material = Look.glow_mat(Color(1.0, 0.85, 0.45), 6.0)
	var tm2 := BoxMesh.new()
	tm2.size = Vector3(1.6, 0.16, 0.16)
	tm2.material = Look.glow_mat(Color(1.0, 0.55, 0.2), 8.0)
	for i in TRACERS:
		var t := MeshInstance3D.new()
		t.mesh = tm
		t.set_meta("bullet", tm)
		t.set_meta("shell", tm2)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.visible = false
		add_child(t)
		_tracers.append(t)
	var fq := QuadMesh.new()
	fq.size = Vector2(1.0, 1.0)
	var fmat := Look.particle_mat("soft", true, false).duplicate() as StandardMaterial3D
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.vertex_color_use_as_albedo = false
	fmat.albedo_color = Color(1.0, 0.55, 0.15, 0.9)
	fq.material = fmat
	for i in 90:
		var f := MeshInstance3D.new()
		f.mesh = fq
		f.visible = false
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		_flames.append(f)
	station_ring = _ring(Color(0.35, 0.95, 0.85), 1.6)
	hover_ring = _ring(Color(1.0, 0.3, 0.2), 1.0)
	tail_ring = _ring(Color(1.0, 0.65, 0.2), 1.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.08, 0.08)
	bm.material = Look.glow_mat(Color(1.0, 0.12, 0.08), 5.0)
	for i in 3:
		var b := MeshInstance3D.new()
		b.mesh = bm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_beams.append(b)
		var lr := _ring(Color(1.0, 0.15, 0.1), 1.0)
		(lr.mesh as TorusMesh).inner_radius = 0.95
		_locks.append(lr)
	arcs = Node3D.new()
	add_child(arcs)


func _ground_mat() -> ShaderMaterial:
	var gm := ShaderMaterial.new()
	gm.shader = load("res://game/ground.gdshader")
	gm.set_shader_parameter("noise_big", Look.noise_tex(101, 0.01, 512, false, null, 5))
	gm.set_shader_parameter("noise_fine", Look.noise_tex(102, 0.05, 512))
	gm.set_shader_parameter("noise_normal", Look.noise_tex(103, 0.03, 512, true))
	gm.set_shader_parameter("road_half", Defs.ROAD_HALF)
	gm.set_shader_parameter("shoulder", Defs.SHOULDER)
	return gm


## The road surface: a flat ribbon down the centre line, UV = (s, d). Its outer edges
## are plain desert in the shader, so it melts into the ground plane.
func _build_road(road: Road) -> void:
	_road = road
	const W := 15.0
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var s := road.s0
	var n := 0
	while s <= road.end_s():
		for d: float in [-W, W]:
			var p := road.to_world(s, d)
			verts.append(Vector3(p.x, 0.0, p.y))
			normals.append(Vector3.UP)
			tangents.append_array([1.0, 0.0, 0.0, 1.0])
			uvs.append(Vector2(s, d))
		if n > 0:
			var a := (n - 1) * 2
			idx.append_array([a, a + 2, a + 1, a + 2, a + 3, a + 1])
		n += 1
		s += Road.STEP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	road_mesh.mesh = am


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.72)
	sm.sky_horizon_color = Color(0.92, 0.72, 0.52)
	sm.ground_horizon_color = Color(0.85, 0.66, 0.48)
	sm.ground_bottom_color = Color(0.42, 0.32, 0.24)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.68, 0.5)
	env.fog_density = 0.0016
	env.fog_sun_scatter = 0.2
	env.fog_aerial_perspective = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 1.2
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.rotation_degrees = Vector3(-38.0, -125.0, 0.0)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 0.9)
	fill.light_energy = 0.25
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-50.0, 60.0, 0.0)
	add_child(fill)


func _ring(c: Color, r: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r * 0.86
	t.outer_radius = r
	t.rings = 32
	t.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	t.material = mat
	m.mesh = t
	m.scale = Vector3(1, 0.15, 1)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m


# ---------------------------------------------------------------- start / stop

func start(s: Sim, demo := false) -> void:
	clear()
	sim = s
	attract = demo
	bot = Bot.new() if demo else null
	if sim.road != _road:
		_build_road(sim.road)
	scenery.reset(sim.road, s.haul.seed * 31 + s.haul.index)
	for v: Vehicle in sim.vehicles:
		_add_view(v)
	var f := sim.shift(sim.player.pos, 8.0)
	focus = Vector3(f.x, 0, f.y)
	focus_s = sim.player.rs + 8.0
	cam_yaw = sim.road.angle(focus_s)
	running = true
	paused = false
	if scenery.weeds.is_empty():
		scenery.add_weeds(5, focus_s)
	_build_arcs()


func clear() -> void:
	running = false
	for id in views:
		(views[id] as Node).queue_free()
	views.clear()
	for id in _rockets:
		(_rockets[id] as Node).queue_free()
	_rockets.clear()
	for id in _mines:
		(_mines[id] as Node).queue_free()
	_mines.clear()
	for id in _crates:
		(_crates[id] as Node).queue_free()
	_crates.clear()
	for t in _tracers:
		t.visible = false
	sim = null


func _add_view(v: Vehicle) -> void:
	var vv := VehicleView.new()
	add_child(vv)
	vv.setup(v, fx)
	views[v.id] = vv


func _build_arcs() -> void:
	for c in arcs.get_children():
		c.queue_free()
	_arc_meshes.clear()
	if attract or sim == null:
		return
	var p := sim.player
	for s in 4:
		var reach := 0.0
		var arc := 0.0
		for m: Vehicle.Mount in p.mounts:
			if m.side == s:
				var d: Dictionary = m.def()
				reach = maxf(reach, float(d["range"]))
				arc = maxf(arc, float(d["arc"]))
		if reach <= 0.0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _fan(p.length * 0.5 + 6.0, arc, Defs.SIDE_ANGLE[s], p.length * 0.5 + 0.6)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(0.4, 1.0, 0.75, 0.1)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arcs.add_child(mi)
		_arc_meshes[s] = mi


## A flat fan with a soft fill and a brighter rim, in the car's frame (x forward, z right).
func _fan(r: float, half: float, centre: float, r0 := 2.5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		var a0 := centre - half + 2.0 * half * float(i) / float(n)
		var a1 := centre - half + 2.0 * half * float(i + 1) / float(n)
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		st.set_color(Color(1, 1, 1, 0.9))
		st.add_vertex(p0 * r0)
		st.set_color(Color(1, 1, 1, 0.0))
		st.add_vertex(p0 * r)
		st.add_vertex(p1 * r)
		st.set_color(Color(1, 1, 1, 0.9))
		st.add_vertex(p0 * r0)
		st.set_color(Color(1, 1, 1, 0.0))
		st.add_vertex(p1 * r)
		st.set_color(Color(1, 1, 1, 0.9))
		st.add_vertex(p1 * r0)
		# rim
		st.set_color(Color(1, 1, 1, 1.0))
		st.add_vertex(p0 * (r0 + 0.25))
		st.add_vertex(p0 * r0)
		st.add_vertex(p1 * (r0 + 0.25))
		st.add_vertex(p1 * (r0 + 0.25))
		st.add_vertex(p0 * r0)
		st.add_vertex(p1 * r0)
	return st.commit()


# ---------------------------------------------------------------- the tick

func _physics_process(_dt: float) -> void:
	if not running or paused or sim == null or sim.finished:
		return
	for id in views:
		(views[id] as VehicleView).remember()
	if bot != null:
		bot.tick(sim)
	sim.step()
	for id in views:
		(views[id] as VehicleView).after_tick()
	var ev := sim.take_events()
	for v: Vehicle in sim.vehicles:
		if not views.has(v.id):
			_add_view(v)
	_handle(ev)
	sim_events.emit(ev)
	if attract and sim.finished:
		pass


func _handle(ev: Array) -> void:
	for e in ev:
		match e["t"]:
			"shot":
				var vv: VehicleView = views.get(e["id"])
				var h := 1.2
				if vv != null:
					h = vv.gun_h + 0.2
				var p: Vector2 = e["pos"]
				fx.muzzle(Vector3(p.x, h, p.y), e["ang"], e["kind"])
			"hit":
				var p2: Vector2 = e["pos"]
				var pierced: float = e["pierced"]
				if e["kind"] == "flame":
					continue
				fx.sparks(Vector3(p2.x, 1.0, p2.y), Color(1, 0.8, 0.4), pierced > 0.0)
				if pierced > 2.0:
					fx.puff(Vector3(p2.x, 1.0, p2.y))
				if sim.player != null and e["id"] == sim.player.id:
					shake = maxf(shake, 0.12 + minf(0.4, float(e["dmg"]) * 0.02))
			"boom":
				var p3: Vector2 = e["pos"]
				var r: float = e["radius"]
				fx.boom(Vector3(p3.x, 0.0, p3.y), r, e["kind"] != "flame")
				var d := Vector2(focus.x, focus.z).distance_to(p3)
				shake = maxf(shake, clampf(r * 0.25 - d * 0.01, 0.0, 1.0))
			"crash":
				var p4: Vector2 = e["pos"]
				fx.sparks(Vector3(p4.x, 0.7, p4.y), Color(1, 0.9, 0.6), true)
				if float(e["force"]) > 8.0:
					shake = maxf(shake, 0.3)
			"miss", "spark":
				var p5: Vector2 = e["pos"]
				fx.puff(Vector3(p5.x, 0.3, p5.y))
			"bounty":
				var p6: Vector2 = e["pos"]
				if not attract:
					fx.text(Vector3(p6.x, 3.0, p6.y), "+$%d" % int(e["amount"]), Color(1.0, 0.85, 0.3))
			"mine_drop":
				var mn := Look.model("mine")
				add_child(mn)
				var p7: Vector2 = e["pos"]
				mn.position = Vector3(p7.x, 0.0, p7.y)
				_mines[e["mine"]] = mn
			"crate":
				var cn := _make_crate(e["kind"])
				var pc: Vector2 = e["pos"]
				cn.position = Vector3(pc.x, 0.0, pc.y)
				_crates[e["id"]] = cn
			"crate_gone":
				if _crates.has(e["id"]):
					(_crates[e["id"]] as Node).queue_free()
					_crates.erase(e["id"])
				if e["taken"]:
					var pk: Vector2 = e["pos"]
					fx.text(Vector3(pk.x, 3.2, pk.y), "+" + String(CRATE_NAME[e["kind"]]), CRATE_COLOR[e["kind"]])
			"mine_gone":
				if _mines.has(e["mine"]):
					(_mines[e["mine"]] as Node).queue_free()
					_mines.erase(e["mine"])
			"removed":
				if views.has(e["id"]):
					(views[e["id"]] as Node).queue_free()
					views.erase(e["id"])
			"armor_gone":
				var vv2: VehicleView = views.get(e["id"])
				if vv2 != null:
					fx.sparks(vv2.global_position + Vector3(0, 1.2, 0), Color(1, 1, 1), true)


# ---------------------------------------------------------------- per frame

func _process(dt: float) -> void:
	if sim == null:
		return
	alpha = Engine.get_physics_interpolation_fraction() if running and not paused else 1.0
	for id in views:
		(views[id] as VehicleView).update(alpha, dt, sim.time)
	_draw_shots()
	_update_markers(dt)
	_update_crates_and_locks()
	_update_camera(dt)
	scenery.update(focus_s, dt)
	ground.global_position = Vector3(snappedf(focus.x, 8.0), -0.03, snappedf(focus.z, 8.0))


func _draw_shots() -> void:
	var ti := 0
	var fi := 0
	var seen := {}
	var back := (1.0 - alpha) * Sim.DT
	for p: Sim.Projectile in sim.projectiles:
		var pos: Vector2 = p.pos - p.vel * back
		var ang: float = p.vel.angle()
		match p.kind:
			"bullet", "shell":
				if ti < TRACERS:
					var t := _tracers[ti]
					ti += 1
					t.mesh = t.get_meta(p.kind)
					t.visible = true
					t.position = Vector3(pos.x, 1.0, pos.y)
					t.rotation = Vector3(0, -ang, 0)
			"rocket":
				seen[p.id] = true
				var r: Node3D = _rockets.get(p.id)
				if r == null:
					r = _make_rocket()
					_rockets[p.id] = r
				r.position = Vector3(pos.x, 1.2, pos.y)
				r.rotation = Vector3(0, -ang, 0)
			"flame":
				if fi < _flames.size():
					var f := _flames[fi]
					fi += 1
					f.visible = true
					var life: float = clampf(1.0 - p.life / 0.6, 0.0, 1.0)
					f.position = Vector3(pos.x, 1.0 + life * 0.6, pos.y)
					f.scale = Vector3.ONE * (0.6 + life * 2.2)
	for i in range(ti, TRACERS):
		if not _tracers[i].visible:
			break
		_tracers[i].visible = false
	for i in range(fi, _flames.size()):
		if not _flames[i].visible:
			break
		_flames[i].visible = false
	for id in _rockets.keys():
		if not seen.has(id):
			(_rockets[id] as Node).queue_free()
			_rockets.erase(id)
	var blink := int(sim.time * 4.0) % 2 == 0
	for id in _mines:
		var mn: Node3D = _mines[id]
		mn.scale = Vector3.ONE * (1.0 if blink else 0.94)


func _make_rocket() -> Node3D:
	var r := Look.model("rocket")
	add_child(r)
	var trail := GPUParticles3D.new()
	trail.amount = 40
	trail.lifetime = 0.9
	trail.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(-1, 0.2, 0)
	m.spread = 12.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.5
	m.gravity = Vector3(0, 1.0, 0)
	var c := Curve.new()
	c.add_point(Vector2(0, 0.3))
	c.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	var cr := GradientTexture1D.new()
	cr.gradient = Look.grad([Color(1, 0.8, 0.4, 0.9), Color(0.6, 0.58, 0.55, 0.5), Color(0.7, 0.7, 0.7, 0.0)], [0.0, 0.15, 1.0])
	m.color_ramp = cr
	trail.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.material = Look.particle_mat("smoke")
	trail.draw_pass_1 = q
	trail.position = Vector3(-0.4, 0, 0)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(trail)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 1.5
	l.omni_range = 4.0
	r.add_child(l)
	return r


func _make_crate(kind: String) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var spin := Node3D.new()
	spin.name = "spin"
	root.add_child(spin)
	var c: Color = CRATE_COLOR[kind]
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.8, 1.0)
	bm.material = Look.mat("Wood")
	box.mesh = bm
	spin.add_child(box)
	for y in [-0.25, 0.25]:
		var band := MeshInstance3D.new()
		var b2 := BoxMesh.new()
		b2.size = Vector3(1.04, 0.12, 1.04)
		b2.material = Look.glow_mat(c, 3.0)
		band.mesh = b2
		band.position.y = y
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin.add_child(band)
	var ring := _ring(c, 1.5)
	remove_child(ring)
	root.add_child(ring)
	ring.visible = true
	ring.position.y = 0.06
	var l := Label3D.new()
	l.text = CRATE_NAME[kind]
	l.font = Look.font("oswald-600")
	l.font_size = 64
	l.pixel_size = 0.014
	l.outline_size = 14
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position.y = 2.0
	root.add_child(l)
	return root


func _update_crates_and_locks() -> void:
	for id in _crates:
		var n: Node3D = _crates[id]
		var sp: Node3D = n.get_node("spin")
		sp.rotation.y = sim.time * 1.6 + float(id)
		sp.position.y = 0.75 + 0.18 * sin(sim.time * 3.0 + float(id))
	var used := 0
	for v: Vehicle in sim.vehicles:
		if used >= _beams.size():
			break
		if v.dead or not (v.brain is Brains.Siege) or v.brain.state != "lock":
			continue
		var tv := sim.get_v(v.brain.target)
		if tv == null or tv.dead:
			continue
		var a: Node3D = views.get(v.id)
		var b: Node3D = views.get(tv.id)
		var pa := a.position if a else Vector3(v.pos.x, 0, v.pos.y)
		var pb := b.position if b else Vector3(tv.pos.x, 0, tv.pos.y)
		pa.y = 2.2
		pb.y = 1.6
		var beam := _beams[used]
		var flick := 0.5 + 0.5 * float(int(sim.time * 12.0) % 2)
		beam.visible = true
		beam.position = (pa + pb) * 0.5
		beam.look_at_from_position(beam.position, pb, Vector3.UP)
		beam.rotate_object_local(Vector3.UP, PI / 2.0)
		beam.scale = Vector3(pa.distance_to(pb), 1.0 + flick, 1.0 + flick)
		var ring := _locks[used]
		ring.visible = true
		ring.position = Vector3(pb.x, 0.1, pb.z)
		var prog := clampf(1.0 - v.telegraph / Brains.Siege.LOCK, 0.0, 1.0)
		var rs := tv.length * (0.75 - 0.25 * prog)
		ring.scale = Vector3(rs, 0.05, rs)
		used += 1
	for i in range(used, _beams.size()):
		_beams[i].visible = false
		_locks[i].visible = false


func _update_markers(dt: float) -> void:
	var p := sim.player
	var show := not attract and p != null and not p.dead
	station_ring.visible = show and sim.order["kind"] == "station"
	if station_ring.visible:
		var sp := sim.station_point()
		station_ring.position = Vector3(sp.x, 0.08, sp.y)
		var k := 1.0 + 0.08 * sin(sim.time * 6.0)
		station_ring.scale = Vector3(k, 0.15, k)
	tail_ring.visible = false
	if show and sim.order["kind"] == "tail":
		var tv := sim.get_v(sim.order["id"])
		if tv != null and not tv.dead:
			var vv: VehicleView = views.get(tv.id)
			tail_ring.visible = true
			tail_ring.position = Vector3(vv.position.x, 0.08, vv.position.z) if vv else Vector3(tv.pos.x, 0.08, tv.pos.y)
			var s := tv.length * 0.6 + 0.6
			tail_ring.scale = Vector3(s, 0.15, s)
	var hv := sim.get_v(hover_id)
	hover_ring.visible = show and hv != null and not hv.dead
	if hover_ring.visible:
		var vv2: VehicleView = views.get(hv.id)
		var pos := vv2.position if vv2 else Vector3(hv.pos.x, 0, hv.pos.y)
		hover_ring.position = Vector3(pos.x, 0.1, pos.z)
		var s2 := hv.length * 0.6 + 0.8
		hover_ring.scale = Vector3(s2, 0.15, s2)
	# Firing arcs ride with the player's car; colour shows what each side has left.
	arcs.visible = show
	if show:
		var pv: VehicleView = views.get(p.id)
		if pv != null:
			arcs.position = Vector3(pv.position.x, 0.06, pv.position.z)
			arcs.rotation.y = pv.rotation.y
		for s in _arc_meshes:
			var mi: MeshInstance3D = _arc_meshes[s]
			var mat: StandardMaterial3D = mi.material_override
			var ammo := false
			var alive := false
			var firing := false
			for m: Vehicle.Mount in p.mounts:
				if m.side == s:
					alive = alive or m.alive
					ammo = ammo or (m.alive and m.ammo > 0)
					firing = firing or (m.alive and sim.time - m.fired_at < 0.15)
			var c := Color(0.4, 1.0, 0.75, 0.22)
			if not alive:
				c = Color(1.0, 0.3, 0.2, 0.3)
			elif not ammo:
				c = Color(0.6, 0.6, 0.6, 0.18)
			elif firing:
				c = Color(0.7, 1.0, 0.85, 0.75)
			mat.albedo_color = mat.albedo_color.lerp(c, clampf(dt * 12.0, 0.0, 1.0))


func _update_camera(dt: float) -> void:
	var p := sim.player
	var road := sim.road
	var anchor := sim.at(-float(sim.haul.trucks - 1) * Defs.TRUCK_GAP * 0.5, Defs.TRUCK_LANE_Y)
	var me := anchor
	var pv: VehicleView = views.get(p.id) if p != null else null
	if pv != null and not (p.dead and sim.time - p.died_at > 2.0):
		me = Vector2(pv.position.x, pv.position.z)
	var f2 := Vector2(focus.x, focus.z)
	focus_s = road.to_road(f2, focus_s).x
	var fwd := road.tangent(focus_s)
	var want := me.lerp(anchor, 0.3) + fwd * 7.0
	var spread := me.distance_to(anchor)
	var h := zoom + clampf(spread - 20.0, 0.0, 40.0) * 0.6
	if attract:
		h = 40.0
	f2 = f2.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
	if not attract:
		# Never let the view fall more than a few metres behind down the road.
		var lag := (want - f2).dot(fwd) - 4.0
		if lag > 0.0:
			f2 += fwd * lag
	focus = Vector3(f2.x, 0, f2.y)
	# Swing round with the road, but slowly: in a bend you see the road sweep across
	# the screen, and on the next straight the convoy runs left to right again.
	cam_yaw = lerp_angle(cam_yaw, road.angle(focus_s), clampf(dt * 0.22, 0.0, 1.0))
	var t := Vector2.from_angle(cam_yaw)
	var side := Vector2(-t.y, t.x)   # the camera sits off the right of travel, looking across
	var cur_h := cam.position.y if cam.position.y > 1.0 else h
	cur_h = lerpf(cur_h, h, clampf(dt * 1.5, 0.0, 1.0))
	shake = maxf(0.0, shake - dt * 1.8)
	var jit := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * shake * 1.2
	cam.position = focus + Vector3(side.x * cur_h * 0.5, cur_h, side.y * cur_h * 0.5) + jit
	cam.look_at(focus + jit * 0.5, Vector3.UP)


# ---------------------------------------------------------------- mouse

## Where the mouse ray meets the ground (sim coordinates).
func ground_point(screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return Vector2(o.x, o.z)
	var t := -o.y / d.y
	var hit := o + d * t
	return Vector2(hit.x, hit.z)


## The raider under the mouse, tested at body height.
func raider_at(screen: Vector2) -> int:
	if sim == null:
		return -1
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var t := (1.0 - o.y) / d.y
	var hit := o + d * t
	var pt := Vector2(hit.x, hit.z)
	var best := -1
	var bd := INF
	for v: Vehicle in sim.vehicles:
		if v.dead or v.team != Defs.TEAM_RAIDER:
			continue
		var vv: VehicleView = views.get(v.id)
		var vp: Vector2 = Vector2(vv.position.x, vv.position.z) if vv else v.pos
		var l := Vector2((pt - vp).dot(v.fwd()), (pt - vp).dot(v.right()))
		var ex := maxf(0.0, absf(l.x) - v.length * 0.5)
		var ey := maxf(0.0, absf(l.y) - v.width * 0.5)
		var dd := Vector2(ex, ey).length()
		if dd < 1.4 and dd < bd:
			bd = dd
			best = v.id
	return best


func screen_of(world: Vector2, h := 0.0) -> Vector2:
	return cam.unproject_position(Vector3(world.x, h, world.y))


func on_screen(world: Vector2) -> bool:
	var vp := get_viewport().get_visible_rect().size
	if cam.is_position_behind(Vector3(world.x, 0, world.y)):
		return false
	var s := screen_of(world)
	return s.x > 0.0 and s.y > 0.0 and s.x < vp.x and s.y < vp.y
