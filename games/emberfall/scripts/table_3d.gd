extends Node3D
## Full-3D Interactive Tabletop Miniatures Arena for standalone Emberfall Miniatures!
## Renders inside an isolated SubViewport (Forward+ lighting, shadows, glowing Ember Shards),
## with sculpted procedural multi-model miniature squads, placeable 3D terrain pieces,
## orbit/zoom camera, 3D raycast picking, tactical tile overlays, and animated shot tracers.

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")

const TILE := 1.0
const HALF_W := 7.5
const HALF_H := 4.5

var camera: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = 0.86
var _cam_dist: float = 13.8
var _target_yaw: float = 0.0
var _target_pitch: float = 0.86
var _target_dist: float = 13.8
var _cam_focus: Vector3 = Vector3(0.0, 0.0, 0.25)

var _terrain_root: Node3D
var _units_root: Node3D
var _overlay_root: Node3D
var _fx_root: Node3D
var _hover_mesh: MeshInstance3D
var _shard_lights: Array[OmniLight3D] = []
var _time: float = 0.0
var _mat_cache: Dictionary = {}


func _ready() -> void:
	_build_environment()
	_build_table_base()

	_terrain_root = Node3D.new()
	add_child(_terrain_root)
	_units_root = Node3D.new()
	add_child(_units_root)
	_overlay_root = Node3D.new()
	add_child(_overlay_root)
	_fx_root = Node3D.new()
	add_child(_fx_root)

	_build_hover_reticle()

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.current = true
	add_child(camera)
	_update_camera(1.0)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.08, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.84, 0.76)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.20
	env.glow_hdr_threshold = 0.95
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54.0, 32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35.0, -140.0, 0.0)
	fill.light_color = Color(0.76, 0.86, 1.0)
	fill.light_energy = 0.45
	add_child(fill)


func _build_table_base() -> void:
	var wood_mat := _mat("wood", Color(0.32, 0.21, 0.13), 0.55, 0.05)
	var trim_mat := _mat("wood_trim", Color(0.24, 0.15, 0.09), 0.48, 0.08)

	var base := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(EngineLogic.W * TILE + 1.1, 0.48, EngineLogic.H * TILE + 1.1)
	base.mesh = bmesh
	base.position = Vector3(0.0, -0.26, 0.0)
	base.material_override = wood_mat
	add_child(base)

	var w_span := EngineLogic.W * TILE + 1.1
	var h_span := EngineLogic.H * TILE + 1.1
	for cfg in [
		[Vector3(w_span, 0.22, 0.36), Vector3(0, 0.05, -HALF_H - 0.36)],
		[Vector3(w_span, 0.22, 0.36), Vector3(0, 0.05, HALF_H + 0.36)],
		[Vector3(0.36, 0.22, h_span), Vector3(-HALF_W - 0.36, 0.05, 0)],
		[Vector3(0.36, 0.22, h_span), Vector3(HALF_W + 0.36, 0.05, 0)],
	]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = cfg[0] as Vector3
		rail.mesh = rm
		rail.position = cfg[1] as Vector3
		rail.material_override = trim_mat
		add_child(rail)

	var mat_a := _mat("felt_a", Color(0.28, 0.43, 0.27), 0.92, 0.0)
	var mat_b := _mat("felt_b", Color(0.25, 0.39, 0.25), 0.92, 0.0)
	var mat_dep0 := _mat("felt_d0", Color(0.22, 0.42, 0.35), 0.90, 0.0)
	var mat_dep1 := _mat("felt_d1", Color(0.38, 0.28, 0.26), 0.90, 0.0)

	var sq_mesh := BoxMesh.new()
	sq_mesh.size = Vector3(TILE - 0.03, 0.04, TILE - 0.03)
	for y in range(EngineLogic.H):
		for x in range(EngineLogic.W):
			var tile_m := MeshInstance3D.new()
			tile_m.mesh = sq_mesh
			tile_m.position = grid_to_world(x, y) + Vector3(0.0, -0.02, 0.0)
			if x <= 1:
				tile_m.material_override = mat_dep0
			elif x >= EngineLogic.W - 2:
				tile_m.material_override = mat_dep1
			else:
				tile_m.material_override = mat_a if ((x + y) % 2 == 0) else mat_b
			add_child(tile_m)


func _build_hover_reticle() -> void:
	_hover_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(TILE * 0.94, 0.03, TILE * 0.94)
	_hover_mesh.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.95, 0.70, 0.38)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.92, 0.55)
	m.emission_energy_multiplier = 0.7
	_hover_mesh.material_override = m
	_hover_mesh.visible = false
	add_child(_hover_mesh)


func grid_to_world(gx: int, gy: int) -> Vector3:
	return Vector3((float(gx) + 0.5) * TILE - HALF_W, 0.0, (float(gy) + 0.5) * TILE - HALF_H)


func tile_at_screen_pos(vp_pos: Vector2) -> Vector2i:
	if camera == null:
		return Vector2i(-1, -1)
	var orig := camera.project_ray_origin(vp_pos)
	var dir := camera.project_ray_normal(vp_pos)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(orig, dir)
	if hit == null:
		return Vector2i(-1, -1)
	var pt: Vector3 = hit
	var gx := int(floor((pt.x + HALF_W) / TILE))
	var gy := int(floor((pt.z + HALF_H) / TILE))
	if gx < 0 or gx >= EngineLogic.W or gy < 0 or gy >= EngineLogic.H:
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)


func orbit(delta_yaw: float, delta_pitch: float) -> void:
	_target_yaw = wrapf(_target_yaw + delta_yaw, -PI, PI)
	_target_pitch = clampf(_target_pitch + delta_pitch, 0.42, 1.38)


func zoom(delta_dist: float) -> void:
	_target_dist = clampf(_target_dist + delta_dist, 7.2, 19.5)


func reset_camera() -> void:
	_target_yaw = 0.0
	_target_pitch = 0.86
	_target_dist = 13.8


func set_hover_tile(t: Vector2i) -> void:
	if t.x < 0:
		_hover_mesh.visible = false
	else:
		_hover_mesh.visible = true
		_hover_mesh.position = grid_to_world(t.x, t.y) + Vector3(0.0, 0.025, 0.0)


func _process(delta: float) -> void:
	_time += delta
	_update_camera(clampf(delta * 10.0, 0.0, 1.0))
	for i in range(_shard_lights.size()):
		var l: OmniLight3D = _shard_lights[i]
		if is_instance_valid(l):
			l.light_energy = 1.45 + 0.35 * sin(_time * 3.2 + float(i) * 1.4)
	for c in _fx_root.get_children():
		var ttl := float(c.get_meta("ttl", 0.0)) - delta
		if ttl <= 0.0:
			c.queue_free()
		else:
			c.set_meta("ttl", ttl)


func _update_camera(alpha: float) -> void:
	_cam_yaw = lerp_angle(_cam_yaw, _target_yaw, alpha)
	_cam_pitch = lerpf(_cam_pitch, _target_pitch, alpha)
	_cam_dist = lerpf(_cam_dist, _target_dist, alpha)
	if camera:
		var horiz := cos(_cam_pitch) * _cam_dist
		var cy := sin(_cam_pitch) * _cam_dist
		var pos := _cam_focus + Vector3(sin(_cam_yaw) * horiz, cy, cos(_cam_yaw) * horiz)
		camera.look_at_from_position(pos, _cam_focus, Vector3.UP)


func sync_terrain(terrain: Array, shards: Array, held: Array) -> void:
	for c in _terrain_root.get_children():
		_terrain_root.remove_child(c)
		c.queue_free()
	_shard_lights.clear()

	for y in range(terrain.size()):
		var row := str(terrain[y])
		for x in range(mini(EngineLogic.W, row.length())):
			var ch := row.substr(x, 1)
			if ch == "w":
				_spawn_woods(x, y)
			elif ch == "r":
				_spawn_rocks(x, y)
			elif ch == "u":
				_spawn_ruins(x, y)

	for i in range(shards.size()):
		var sh: Vector2i = shards[i]
		var owner := int(held[i]) if i < held.size() else -1
		_spawn_shard(sh.x, sh.y, owner)


func _spawn_woods(gx: int, gy: int) -> void:
	var n := Node3D.new()
	n.position = grid_to_world(gx, gy)
	_terrain_root.add_child(n)

	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.44
	cyl.bottom_radius = 0.46
	cyl.height = 0.04
	base.mesh = cyl
	base.position.y = 0.02
	base.material_override = _mat("wood_base", Color(0.18, 0.30, 0.16), 0.95, 0.0)
	n.add_child(base)

	var trunk_m := _mat("trunk", Color(0.36, 0.23, 0.14), 0.85, 0.0)
	var leaf1 := _mat("pine_a", Color(0.16, 0.44, 0.22), 0.78, 0.0)
	var leaf2 := _mat("pine_b", Color(0.22, 0.54, 0.26), 0.78, 0.0)

	for tcfg in [
		[Vector3(-0.18, 0.0, -0.14), 0.92, leaf1],
		[Vector3(0.20, 0.0, -0.06), 0.76, leaf2],
		[Vector3(-0.02, 0.0, 0.20), 0.84, leaf1],
	]:
		var off: Vector3 = tcfg[0]
		var sc: float = float(tcfg[1])
		var tr := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.04 * sc
		tm.bottom_radius = 0.055 * sc
		tm.height = 0.28 * sc
		tr.mesh = tm
		tr.position = off + Vector3(0, 0.14 * sc, 0)
		tr.material_override = trunk_m
		n.add_child(tr)

		for tier in range(2):
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.01
			cm.bottom_radius = (0.24 - tier * 0.05) * sc
			cm.height = 0.34 * sc
			cone.mesh = cm
			cone.position = off + Vector3(0, (0.34 + tier * 0.20) * sc, 0)
			cone.material_override = tcfg[2] as StandardMaterial3D
			n.add_child(cone)


func _spawn_rocks(gx: int, gy: int) -> void:
	var n := Node3D.new()
	n.position = grid_to_world(gx, gy)
	_terrain_root.add_child(n)

	var r_dark := _mat("rock_d", Color(0.36, 0.37, 0.40), 0.88, 0.05)
	var r_lite := _mat("rock_l", Color(0.50, 0.51, 0.54), 0.84, 0.05)
	for rcfg in [
		[Vector3(-0.06, 0.26, 0.02), Vector3(0.56, 0.54, 0.50), Vector3(12, 24, -8), r_dark],
		[Vector3(0.18, 0.18, -0.14), Vector3(0.38, 0.38, 0.36), Vector3(-10, 55, 14), r_lite],
		[Vector3(-0.18, 0.14, 0.22), Vector3(0.30, 0.28, 0.28), Vector3(18, -32, 6), r_lite],
	]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = rcfg[1] as Vector3
		m.mesh = bm
		m.position = rcfg[0] as Vector3
		m.rotation_degrees = rcfg[2] as Vector3
		m.material_override = rcfg[3] as StandardMaterial3D
		n.add_child(m)


func _spawn_ruins(gx: int, gy: int) -> void:
	var n := Node3D.new()
	n.position = grid_to_world(gx, gy)
	_terrain_root.add_child(n)

	var stone := _mat("ruin_stone", Color(0.68, 0.64, 0.56), 0.86, 0.04)
	var floor_s := _mat("ruin_floor", Color(0.54, 0.51, 0.44), 0.90, 0.02)

	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.86, 0.05, 0.86)
	plinth.mesh = pm
	plinth.position.y = 0.025
	plinth.material_override = floor_s
	n.add_child(plinth)

	for wcfg in [
		[Vector3(0.76, 0.32, 0.12), Vector3(0.0, 0.18, -0.34)],
		[Vector3(0.12, 0.46, 0.68), Vector3(-0.34, 0.25, 0.0)],
		[Vector3(0.18, 0.60, 0.18), Vector3(-0.34, 0.32, -0.34)],
	]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = wcfg[0] as Vector3
		wall.mesh = wm
		wall.position = wcfg[1] as Vector3
		wall.material_override = stone
		n.add_child(wall)


func _spawn_shard(gx: int, gy: int, owner: int) -> void:
	var n := Node3D.new()
	n.position = grid_to_world(gx, gy)
	_terrain_root.add_child(n)

	var ring_col := Color(0.18, 0.78, 0.66) if owner == 0 else (Color(0.92, 0.30, 0.28) if owner == 1 else Color(0.96, 0.70, 0.22))
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.34
	pm.bottom_radius = 0.40
	pm.height = 0.08
	ped.mesh = pm
	ped.position.y = 0.04
	ped.material_override = _mat("shard_ped_%d" % owner, ring_col, 0.50, 0.2)
	n.add_child(ped)

	var cry := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.16
	cm.height = 0.72
	cm.radial_segments = 6
	cry.mesh = cm
	cry.position.y = 0.42
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.64, 0.18)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.52, 0.14)
	cmat.emission_energy_multiplier = 2.4
	cmat.roughness = 0.18
	cry.material_override = cmat
	n.add_child(cry)

	var pl := OmniLight3D.new()
	pl.position = Vector3(0.0, 0.68, 0.0)
	pl.light_color = Color(1.0, 0.56, 0.18)
	pl.light_energy = 1.5
	pl.omni_range = 3.2
	n.add_child(pl)
	_shard_lights.append(pl)


func sync_units(state: Dictionary, selected_id: int) -> void:
	for c in _units_root.get_children():
		_units_root.remove_child(c)
		c.queue_free()

	for u_v in (state["units"] as Array):
		var u: Dictionary = u_v
		_spawn_unit_squad(u, int(u["id"]) == selected_id)


func _spawn_unit_squad(u: Dictionary, is_sel: bool) -> void:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	var fac: Dictionary = Catalog.get_faction(str(tpl["faction"]))
	var side := int(u["side"])
	var acted := bool(u["acted"])
	var role := str(tpl["role"])
	var m_cnt: int = EngineLogic.models_left(u)

	var root := Node3D.new()
	root.position = grid_to_world(int(u["x"]), int(u["y"]))
	_units_root.add_child(root)

	var fac_col: Color = fac["color"]
	var acc_col: Color = fac["accent"]
	if acted:
		fac_col = fac_col.darkened(0.32)

	var rim_col := Color(0.98, 0.84, 0.24) if is_sel else (Color(0.20, 0.82, 0.72) if side == 0 else Color(0.90, 0.30, 0.28))
	var base_mat := _mat("mbase", Color(0.11, 0.10, 0.10), 0.65, 0.1)
	var rim_mat := _mat("mrim_%d_%s" % [side, "sel" if is_sel else "n"], rim_col, 0.4, 0.15)
	var body_mat := _mat("mbody_%s_%s" % [str(tpl["faction"]), "a" if acted else "r"], fac_col, 0.45, 0.25)
	var acc_mat := _mat("macc_%s" % str(tpl["faction"]), acc_col, 0.35, 0.4)
	var steel_mat := _mat("steel", Color(0.76, 0.80, 0.84), 0.3, 0.75)

	var offsets := _squad_offsets(m_cnt)
	var facing := 1.0 if side == 0 else -1.0

	for i in range(offsets.size()):
		var mn := Node3D.new()
		mn.position = offsets[i]
		root.add_child(mn)

		var sc := 1.42 if role == "monster" else (1.14 if role == "leader" else (1.06 if role == "elite" else 0.78))

		var b_ring := MeshInstance3D.new()
		var brm := CylinderMesh.new()
		brm.top_radius = 0.15 * sc
		brm.bottom_radius = 0.17 * sc
		brm.height = 0.045
		b_ring.mesh = brm
		b_ring.position.y = 0.022
		b_ring.material_override = rim_mat
		mn.add_child(b_ring)

		var b_top := MeshInstance3D.new()
		var btm := CylinderMesh.new()
		btm.top_radius = 0.13 * sc
		btm.bottom_radius = 0.13 * sc
		btm.height = 0.052
		b_top.mesh = btm
		b_top.position.y = 0.026
		b_top.material_override = base_mat
		mn.add_child(b_top)

		if role == "monster":
			var torso := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.42, 0.46, 0.36)
			torso.mesh = tm
			torso.position.y = 0.32
			torso.material_override = body_mat
			mn.add_child(torso)

			var crest := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.18
			crest.mesh = cm
			crest.position = Vector3(0.0, 0.62, 0.0)
			crest.material_override = acc_mat
			mn.add_child(crest)

			if int(tpl["shots"]) > 0:
				var barrel := MeshInstance3D.new()
				var bbm := CylinderMesh.new()
				bbm.top_radius = 0.06
				bbm.bottom_radius = 0.08
				bbm.height = 0.44
				barrel.mesh = bbm
				barrel.rotation_degrees = Vector3(0, 0, -90.0 * facing)
				barrel.position = Vector3(0.26 * facing, 0.38, 0.0)
				barrel.material_override = steel_mat
				mn.add_child(barrel)
		else:
			var body := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.075 * sc
			bm.bottom_radius = 0.105 * sc
			bm.height = 0.28 * sc
			body.mesh = bm
			body.position.y = 0.05 + 0.14 * sc
			body.material_override = body_mat
			mn.add_child(body)

			var head := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.072 * sc
			head.mesh = hm
			head.position.y = 0.05 + 0.33 * sc
			head.material_override = acc_mat
			mn.add_child(head)

			if role == "leader":
				var pole := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.014
				pm.bottom_radius = 0.014
				pm.height = 0.72
				pole.mesh = pm
				pole.position = Vector3(-0.08 * facing, 0.42, -0.06)
				pole.material_override = steel_mat
				mn.add_child(pole)

				var flag := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(0.22, 0.15, 0.03)
				flag.mesh = fm
				flag.position = Vector3(-0.08 * facing + 0.11 * facing, 0.68, -0.06)
				flag.material_override = rim_mat
				mn.add_child(flag)
			elif role == "ranged":
				var gun := MeshInstance3D.new()
				var gm := BoxMesh.new()
				gm.size = Vector3(0.24 * sc, 0.035 * sc, 0.035 * sc)
				gun.mesh = gm
				gun.position = Vector3(0.11 * facing * sc, 0.22 * sc, 0.04)
				gun.material_override = steel_mat
				mn.add_child(gun)
			else:
				var sh := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.04 * sc, 0.18 * sc, 0.14 * sc)
				sh.mesh = sm
				sh.position = Vector3(0.10 * facing * sc, 0.18 * sc, 0.04)
				sh.material_override = steel_mat
				mn.add_child(sh)

	var lbl := Label3D.new()
	var w_now := int(u["wounds"])
	var w_max := int(u["max_wounds"])
	var tag := "%s %d/%d" % [str(tpl["name"]).left(10), w_now, w_max]
	if is_sel:
		tag = "★ " + tag
	lbl.text = tag
	lbl.position = Vector3(0.0, 0.96 if role == "monster" or role == "leader" else 0.68, 0.0)
	lbl.font_size = 24
	lbl.pixel_size = 0.0052
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.96, 0.72) if is_sel else (Color(0.86, 1.0, 0.94) if side == 0 else Color(1.0, 0.86, 0.84))
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.08, 0.06, 0.05)
	root.add_child(lbl)


func _squad_offsets(n: int) -> Array[Vector3]:
	match n:
		1:
			return [Vector3.ZERO]
		2:
			return [Vector3(-0.18, 0, -0.06), Vector3(0.18, 0, 0.08)]
		3:
			return [Vector3(0.0, 0, -0.20), Vector3(-0.20, 0, 0.16), Vector3(0.20, 0, 0.16)]
		4:
			return [Vector3(-0.20, 0, -0.20), Vector3(0.20, 0, -0.20), Vector3(-0.20, 0, 0.20), Vector3(0.20, 0, 0.20)]
		5:
			return [Vector3.ZERO, Vector3(-0.24, 0, -0.22), Vector3(0.24, 0, -0.22), Vector3(-0.24, 0, 0.22), Vector3(0.24, 0, 0.22)]
		6:
			return [Vector3(-0.24, 0, -0.22), Vector3(0.0, 0, -0.22), Vector3(0.24, 0, -0.22), Vector3(-0.24, 0, 0.20), Vector3(0.0, 0, 0.20), Vector3(0.24, 0, 0.20)]
		_:
			return [Vector3.ZERO, Vector3(-0.26, 0, -0.24), Vector3(0.0, 0, -0.26), Vector3(0.26, 0, -0.24), Vector3(-0.26, 0, 0.22), Vector3(0.0, 0, 0.25), Vector3(0.26, 0, 0.22)]


func set_highlights(move_tiles: Array[Vector2i], target_tiles: Array[Vector2i], planned_pos: Vector2i) -> void:
	for c in _overlay_root.get_children():
		_overlay_root.remove_child(c)
		c.queue_free()

	var m_move := _alpha_mat("hl_move", Color(0.18, 0.80, 0.68, 0.34), Color(0.20, 0.85, 0.72))
	var m_targ := _alpha_mat("hl_targ", Color(0.95, 0.24, 0.22, 0.52), Color(1.0, 0.32, 0.26))
	var m_plan := _alpha_mat("hl_plan", Color(0.98, 0.82, 0.22, 0.55), Color(1.0, 0.86, 0.28))

	var pad := BoxMesh.new()
	pad.size = Vector3(TILE * 0.88, 0.02, TILE * 0.88)

	for p in move_tiles:
		var mi := MeshInstance3D.new()
		mi.mesh = pad
		mi.position = grid_to_world(p.x, p.y) + Vector3(0.0, 0.015, 0.0)
		mi.material_override = m_plan if p == planned_pos else m_move
		_overlay_root.add_child(mi)

	for p in target_tiles:
		var mi := MeshInstance3D.new()
		mi.mesh = pad
		mi.position = grid_to_world(p.x, p.y) + Vector3(0.0, 0.022, 0.0)
		mi.material_override = m_targ
		_overlay_root.add_child(mi)


func spawn_clash_fx(from_t: Vector2i, to_t: Vector2i, kind: String) -> void:
	var a := grid_to_world(from_t.x, from_t.y) + Vector3(0, 0.36, 0)
	var b := grid_to_world(to_t.x, to_t.y) + Vector3(0, 0.36, 0)
	var dist_v := a.distance_to(b)
	if dist_v < 0.05:
		return

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08 if kind == "shoot" else 0.14, 0.08, dist_v)
	beam.mesh = bm
	beam.position = (a + b) * 0.5
	beam.look_at(b, Vector3.UP)
	var col := Color(1.0, 0.82, 0.28) if kind == "shoot" else Color(1.0, 0.34, 0.24)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.6
	beam.material_override = m
	beam.set_meta("ttl", 0.55)
	_fx_root.add_child(beam)


func _mat(key: String, col: Color, rough: float, metal: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_mat_cache[key] = m
	return m


func _alpha_mat(key: String, col: Color, em: Color) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = 0.8
	_mat_cache[key] = m
	return m
