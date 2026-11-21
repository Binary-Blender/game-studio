extends Node3D
## Chapter 4 hazards: mines and shelling (area keys in area.gd's header).
##
## Mines are hidden until Mercy's scan marks them (a mine_marker flag; flag
## mine_seen.<area>.<id> keeps them marked), and a marked mine blocks like
## any other blocker. The leader stepping within MINE_TRIGGER of an unmarked
## mine sets it off for good (flag mine.<area>.<id>).
## Shelling zones whistle every `period` seconds while the leader is inside
## (and `until_flag` isn't set); a shadow grows where the leader stood and the
## shell lands SHELL_WARN seconds later. Craters are only cosmetic.
## A blast (a mine, or a shell landing within SHELL_RADIUS of the leader):
## sfx mine_blast, a shake, a burst of paper scraps, a red flash on the HUD
## (ui-audio's hud.flash_damage), every robot loses BLAST_SHARE of its max Integrity but
## never drops below 1, and the leader is thrown back along their own trail to
## the last safe spot. No battle starts, and nothing here can strand the party.

const Card := preload("res://scripts/world/card.gd")
const RULES := "res://scripts/battle/rules.gd"

const MINE_TRIGGER := 0.55
const MINE_BLOCK := 0.5
## Pushed back to a trail point at least this far from the blast and from
## every mine still hidden.
const MINE_SAFE := 1.2
const BLAST_SHARE := 0.1
const SHELL_WARN := 1.6
const SHELL_RADIUS := 1.4
const SHELL_SAFE := 2.0
const MAX_CRATERS := 14
const PUSH_TIME := 0.42

var area   # area.gd
var mines: Array = []    # {"id", "data", "pos", "node", "flag", "blocker"}
var zones: Array = []    # {"data", "rect", "period", "until_flag", "clock"}
var shells: Array = []   # in flight: {"pos", "t", "rig", "zone"}
## Blasts that hit the party this visit (tests and the demo read it).
var blasts := 0
var shells_landed := 0

var _rigs: Array = []
var _bursts: Array = []
var _fires: Array = []
var _craters: Array = []
var _next_crater := 0
var _light: OmniLight3D
var _light_t := 1.0
var _flags: Array = []   # procedural marker flags that flutter

static var _soft: Texture2D
static var _scorch: Texture2D
static var _ring: Texture2D
static var _textures := {}


func setup(owner_area, mine_list: Array, zone_list: Array) -> void:
	area = owner_area
	for entry in mine_list:
		if not (entry is Dictionary):
			continue
		var id := str(entry.get("id", "m%d" % mines.size()))
		var pos: Vector3 = area._v(entry.get("pos", [0, 0]))
		var mine := {"id": id, "data": entry, "pos": pos, "node": null, "flag": null}
		mine["blocker"] = area._make_blocker(pos, MINE_BLOCK, false)
		mines.append(mine)
		if Game.check(spent_flag(id)):
			crater(pos, 0.8)
	for z in zone_list:
		if not (z is Dictionary):
			continue
		var xs: Array = z.get("x", [0, 0])
		var zs: Array = z.get("z", [-50, 50])
		var rect := Rect2(minf(float(xs[0]), float(xs[1])), minf(float(zs[0]), float(zs[1])),
			absf(float(xs[1]) - float(xs[0])), absf(float(zs[1]) - float(zs[0])))
		var period := maxf(SHELL_WARN + 0.4, float(z.get("period", 7.0)))
		# The first shell comes a little sooner than the rest ("first" seconds in).
		var first := clampf(float(z.get("first", period * 0.5)), 0.0, period)
		zones.append({"data": z, "rect": rect, "period": period, "until_flag": str(z.get("until_flag", "")),
			"clock": period - first})
	set_process(not mines.is_empty() or not zones.is_empty())
	refresh()


func spent_flag(id: String) -> String:
	return "mine.%s.%s" % [area.area_id, id]


func seen_flag(id: String) -> String:
	return "mine_seen.%s.%s" % [area.area_id, id]


## "spent", "off" (its if_flag / unless_flag hide it), "marked" or "hidden".
func mine_state(mine: Dictionary) -> String:
	if Game.check(spent_flag(mine.id)):
		return "spent"
	if not area._shown(mine.data):
		return "off"
	if Game.check(seen_flag(mine.id)):
		return "marked"
	return "hidden"


func mine(id: String) -> Dictionary:
	for m in mines:
		if m.id == id:
			return m
	return {}


## Re-checks every mine (a flag changed).
func refresh() -> void:
	for m in mines:
		var marked := mine_state(m) == "marked"
		m.blocker.active = marked
		if marked and m.node == null:
			_build_marker(m)
		if m.node != null:
			m.node.visible = marked


func zone_live(zone: Dictionary) -> bool:
	var until: String = zone.until_flag
	return (until == "" or not Game.check(until)) and area._shown(zone.data)


# --- every frame the party is free to walk (the area calls this) ----------------------------

## Sets off a mine under the leader, or ticks the shelling clocks. True if a
## blast started (the area stops checking things this frame).
func check(delta: float) -> bool:
	var at: Vector3 = area.player.position
	for m in mines:
		if _flat_dist(at, m.pos) < MINE_TRIGGER and mine_state(m) == "hidden":
			Game.set_flag(spent_flag(m.id))
			refresh()
			crater(m.pos, 0.8)
			blast(m.pos, "mine")
			return true
	for zone in zones:
		if not zone_live(zone) or not (zone.rect as Rect2).has_point(Vector2(at.x, at.z)):
			continue
		zone.clock += delta
		if zone.clock >= zone.period:
			zone.clock = 0.0
			fire_shell(at, zone)
	return false


## Mercy's scan: marks every hidden mine within `reach`. Returns how many.
func scan(from: Vector3, reach: float) -> int:
	var found := 0
	for m in mines:
		var dist := _flat_dist(from, m.pos)
		if dist > reach or mine_state(m) != "hidden":
			continue
		Game.set_flag(seen_flag(m.id))
		found += 1
		refresh()
		# Markers pop up in a ring spreading out from Mercy.
		var node: Node3D = m.node
		node.scale = Vector3(1, 0.01, 1)
		var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if not area.test_mode:
			pop.tween_interval(dist * 0.06)
		pop.tween_property(node, "scale", Vector3.ONE, 0.01 if area.test_mode else 0.4)
	return found


# --- blasts -----------------------------------------------------------------------------------

## The party is caught in a blast at `at` (kind "mine" or "shell").
func blast(at: Vector3, kind: String, boom := true) -> void:
	blasts += 1
	area.set_busy(true)
	if boom:
		explode(at)
	area.shake(0.8)
	# The red flash is ui-audio's (hud.flash_damage); a plain flash until it's there.
	if area.hud.has_method("flash_damage"):
		area.hud.flash_damage(1.0)
	else:
		area.hud.flash(0.6)
	area.blasted.emit(at, kind)
	hurt_party()
	area.hud.toast("A mine! Everyone took a knock." if kind == "mine" else "A shell landed right on top of us!")
	await _push_back(at, MINE_SAFE if kind == "mine" else SHELL_SAFE)
	if not is_instance_valid(area) or not area.is_inside_tree():
		return
	area._invulnerable = maxf(area._invulnerable, 1.5)
	area.set_busy(false)
	# The area's hint runs the first time ever ("mine_hint" / "shell_hint").
	var key := "mine_hint" if kind == "mine" else "shell_hint"
	var hint = area.data.get(key, null)
	if hint != null and not Game.check("%s.%s" % [key, area.area_id]):
		Game.set_flag("%s.%s" % [key, area.area_id])
		await area.runner.run(hint)


## Every robot in the party loses BLAST_SHARE of its max Integrity (at least
## 1), but never drops below 1. A robot already down stays down.
static func hurt_party() -> void:
	if not ResourceLoader.exists(RULES):
		return
	var rules = load(RULES)
	for id in Game.party:
		var rid := str(id)
		var hp: int = rules.current_hp(rid)
		if hp <= 1:
			continue
		var top: int = rules.max_integrity(rid)
		var hit := maxi(1, ceili(top * BLAST_SHARE))
		rules.set_hp(rid, maxi(1, hp - hit))


## Throws the leader back along their trail to the newest point at least `gap`
## from the blast that is safe to stand on. Followers re-form behind; riders
## stay on Howie's back. If nowhere is safe the leader stays put (the mine is
## spent and a shell needs a whole period to come again, so that's safe too).
func _push_back(at: Vector3, gap: float) -> void:
	var player: Node3D = area.player
	var trail: Array = area.trail
	var dest := player.position
	var cut := -1
	for i in trail.size():
		var p: Vector3 = trail[i]
		if _flat_dist(p, at) >= gap and safe_spot(p):
			dest = Vector3(p.x, 0, p.z)
			cut = i
			break
	if cut > 0:
		area.trail = trail.slice(cut)
	if cut < 0:
		return
	player.scripted = true
	var card: Node3D = player.card
	var time := 0.0 if area.test_mode else PUSH_TIME
	var tween := create_tween().set_parallel(true)
	tween.tween_property(player, "position", dest, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if time > 0.0:
		var spin := -signf(dest.x - at.x) if dest.x != at.x else 1.0
		tween.tween_property(card, "position:y", 0.55, time * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(card, "position:y", 0.0, time * 0.55).set_delay(time * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_property(card, "rotation:z", 0.35 * spin, time * 0.5)
		tween.tween_property(card, "rotation:z", 0.0, time * 0.5).set_delay(time * 0.5)
	await tween.finished
	if not is_instance_valid(player):
		return
	card.position.y = 0.0
	card.rotation.z = 0.0
	player.scripted = false
	if not area.test_mode:
		await get_tree().create_timer(0.3).timeout


## Somewhere the leader may be put down: inside the strip, out of anything
## solid, out of deep water (unless the leader wades), clear of hidden mines.
func safe_spot(p: Vector3) -> bool:
	var b: Array = area._bounds
	if p.x < float(b[0]) or p.x > float(b[2]) or p.z < float(b[1]) or p.z > float(b[3]):
		return false
	if area.water_depth(p) == "deep" and not area.leader_has("wade"):
		return false
	for blocker in area.blockers:
		if blocker.get("active", true) and _flat_dist(p, blocker.pos) < float(blocker.radius):
			return false
	for m in mines:
		if _flat_dist(p, m.pos) < MINE_SAFE and mine_state(m) == "hidden":
			return false
	return true


# --- shells -------------------------------------------------------------------------------------

## A shell on its way to `target`: the whistle now, the landing SHELL_WARN later.
func fire_shell(target: Vector3, zone := {}) -> void:
	Audio.sfx("shell_whistle")
	var rig := _rig()
	rig.position = Vector3(target.x, 0, target.z)
	rig.visible = true
	shells.append({"pos": Vector3(target.x, 0, target.z), "t": 0.0, "rig": rig, "zone": zone})


func _land(shell: Dictionary) -> void:
	shells_landed += 1
	var at: Vector3 = shell.pos
	(shell.rig as Node3D).visible = false
	explode(at)
	crater(at, 1.0)
	var zone: Dictionary = shell.zone
	var live: bool = zone.is_empty() or zone_live(zone)
	var near := _flat_dist(area.player.position, at) < SHELL_RADIUS
	if near and live and area.is_loaded and not area.busy:
		blast(at, "shell", false)
	else:
		# A near miss still rattles the camera.
		area.shake(clampf(0.5 - _flat_dist(area.player.position, at) * 0.04, 0.12, 0.5))


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for k in _flags.size():
		var flag: Node3D = _flags[k]
		if flag.is_visible_in_tree():
			flag.rotation.y = sin(t * 3.1 + k * 1.7) * 0.35
	if _light != null and _light_t < 1.0:
		_light_t = minf(1.0, _light_t + delta / 0.35)
		_light.light_energy = 7.0 * (1.0 - _light_t) * (1.0 - _light_t)
		_light.visible = _light_t < 1.0
	var i := 0
	while i < shells.size():
		var shell: Dictionary = shells[i]
		shell.t += delta
		var k: float = clampf(shell.t / SHELL_WARN, 0.0, 1.0)
		var rig: Node3D = shell.rig
		var disc: MeshInstance3D = rig.get_child(0)
		var ring: MeshInstance3D = rig.get_child(1)
		var streak: MeshInstance3D = rig.get_child(2)
		var size := 0.35 + (SHELL_RADIUS * 2.0 - 0.35) * k * k
		disc.scale = Vector3(size, 1, size)
		(disc.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.55 * k
		var ring_size := SHELL_RADIUS * 2.0 * (1.0 + 0.04 * sin(t * 18.0))
		ring.scale = Vector3(ring_size, 1, ring_size)
		(ring.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.35 * absf(sin(t * 9.0))
		var fall := clampf((shell.t - (SHELL_WARN - 0.32)) / 0.32, 0.0, 1.0)
		streak.visible = fall > 0.0
		streak.position = Vector3(0.6 * (1.0 - fall), 14.0 * (1.0 - fall) + 0.3, 0)
		if shell.t >= SHELL_WARN:
			shells.remove_at(i)
			_land(shell)
			continue
		i += 1


func _rig() -> Node3D:
	for rig in _rigs:
		if not rig.visible:
			return rig
	var rig := Node3D.new()
	rig.visible = false
	add_child(rig)
	_rigs.append(rig)
	var disc := _flat_quad(_shadow_texture(), Color(0.04, 0.03, 0.02, 0.3), 0.025)
	rig.add_child(disc)
	var ring := _flat_quad(_ring_texture(), Color(0.85, 0.18, 0.08, 0.5), 0.03)
	rig.add_child(ring)
	var streak := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.9)
	streak.mesh = quad
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	dark.albedo_color = Color("2a2420")
	streak.material_override = dark
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.visible = false
	rig.add_child(streak)
	return rig


# --- effects --------------------------------------------------------------------------------------

## The bang: sfx, a fireball, a flash of light, paper scraps, dirt and smoke.
func explode(at: Vector3) -> void:
	Audio.sfx("mine_blast")
	_burst("scraps", at + Vector3(0, 0.2, 0.1))
	_burst("smoke", at + Vector3(0, 0.4, 0))
	if area.water != null:
		area.water.burst(at + Vector3(0, 0.15, 0.1), "dirt")
	if _light == null:
		_light = OmniLight3D.new()
		_light.light_color = Color("ffa24a")
		_light.omni_range = 7.0
		_light.omni_attenuation = 1.2
		add_child(_light)
	_light.position = at + Vector3(0, 0.8, 0.4)
	_light_t = 0.0
	_light.light_energy = 7.0
	_light.visible = true
	var fire: MeshInstance3D = null
	for f in _fires:
		if not f.visible:
			fire = f
	if fire == null:
		fire = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.6, 1.6)
		fire.mesh = quad
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_texture = _fire_texture()
		glow.disable_fog = true
		fire.material_override = glow
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shock := _flat_quad(_ring_texture(), Color(1, 0.9, 0.7, 0.0), 0.04)
		shock.top_level = true
		fire.add_child(shock)
		add_child(fire)
		_fires.append(fire)
	fire.position = at + Vector3(0, 0.75, 0.25)
	fire.visible = true
	fire.scale = Vector3.ONE * 0.25
	var material := fire.material_override as StandardMaterial3D
	material.albedo_color = Color(1, 1, 1, 1)
	var ring: MeshInstance3D = fire.get_child(0)
	ring.global_position = Vector3(at.x, 0.04, at.z)
	ring.scale = Vector3.ONE * 0.3
	var ring_material := ring.material_override as StandardMaterial3D
	ring_material.albedo_color.a = 0.9
	var tween := create_tween().set_parallel(true)
	tween.tween_property(fire, "scale", Vector3.ONE * 1.5, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color", Color(0.55, 0.3, 0.2, 0.0), 0.45).set_delay(0.12)
	tween.tween_property(ring, "scale", Vector3.ONE * 4.2, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_material, "albedo_color:a", 0.0, 0.4)
	tween.chain().tween_callback(func(): fire.visible = false)


## A scorch on the ground (the "crater" art when it exists). Cosmetic.
func crater(at: Vector3, size: float) -> void:
	var mark: MeshInstance3D
	if _craters.size() < MAX_CRATERS:
		var info: Dictionary = DB.art("crater")
		var file := str(info.get("file", ""))
		var texture: Texture2D = load(file) if file != "" and ResourceLoader.exists(file) else _scorch_texture()
		mark = _flat_quad(texture, Color(1, 1, 1, 0.92), 0.012 + 0.001 * _craters.size())
		var material := mark.material_override as StandardMaterial3D
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		material.roughness = 1.0
		mark.set_meta("art_size", float(info.get("height", 1.6)) if not info.is_empty() else 1.6)
		add_child(mark)
		_craters.append(mark)
	else:
		mark = _craters[_next_crater]
		_next_crater = (_next_crater + 1) % MAX_CRATERS
	var s: float = float(mark.get_meta("art_size", 1.6)) * size
	mark.position = Vector3(at.x, mark.position.y, at.z)
	mark.scale = Vector3(s, 1, s * 0.8)
	mark.rotation.y = randf() * TAU


## A flat "crater" piece whose art isn't drawn yet: the drawn scorch instead.
func scorch_piece(piece: Dictionary) -> Node3D:
	var size: Array = piece.get("size", [1.8, 1.4])
	var mark := _flat_quad(_scorch_texture(), Color(1, 1, 1, 0.92), 0.01)
	var material := mark.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 1.0
	var at: Vector3 = area._v(piece.get("pos", [0, 0]))
	mark.position = Vector3(at.x, 0.01, at.z)
	mark.scale = Vector3(float(size[0]), 1, float(size[1]))
	add_child(mark)
	return mark


func _burst(kind: String, at: Vector3) -> void:
	var emitter: CPUParticles3D = null
	for e in _bursts:
		if not e.emitting and e.get_meta("kind") == kind:
			emitter = e
			break
	if emitter == null:
		emitter = _make_burst(kind)
	emitter.position = at
	emitter.restart()


func _make_burst(kind: String) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.set_meta("kind", kind)
	emitter.one_shot = true
	emitter.emitting = false
	emitter.local_coords = false
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "scraps":
		# Torn paper: cream, rust, ink and olive bits fluttering down.
		emitter.amount = 30
		emitter.lifetime = 1.7
		emitter.explosiveness = 0.95
		emitter.direction = Vector3(0, 1, 0.15)
		emitter.spread = 55.0
		emitter.initial_velocity_min = 3.0
		emitter.initial_velocity_max = 6.5
		emitter.gravity = Vector3(0, -5.5, 0)
		emitter.damping_min = 1.5
		emitter.damping_max = 3.0
		emitter.angle_min = 0.0
		emitter.angle_max = 360.0
		emitter.angular_velocity_min = -540.0
		emitter.angular_velocity_max = 540.0
		emitter.scale_amount_min = 0.6
		emitter.scale_amount_max = 1.5
		emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		emitter.emission_sphere_radius = 0.25
		quad.size = Vector2(0.13, 0.09)
		var colors := Gradient.new()
		colors.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 0.8, 1.0])
		colors.colors = PackedColorArray([Color("ece2cb"), Color("d8c9a6"), Color("9a3f24"), Color("5b5a3a"), Color("201a15")])
		colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		emitter.color_initial_ramp = colors
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.75, 1.0])
		fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		emitter.color_ramp = fade
	else:
		# A dusty brown puff that rises, swells and thins out.
		emitter.amount = 12
		emitter.lifetime = 2.2
		emitter.explosiveness = 0.85
		emitter.direction = Vector3(0, 1, 0)
		emitter.spread = 40.0
		emitter.initial_velocity_min = 0.6
		emitter.initial_velocity_max = 1.5
		emitter.gravity = Vector3(0.15, 0.35, 0)
		emitter.damping_min = 0.8
		emitter.damping_max = 1.2
		emitter.angle_min = 0.0
		emitter.angle_max = 360.0
		emitter.angular_velocity_min = -30.0
		emitter.angular_velocity_max = 30.0
		emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		emitter.emission_sphere_radius = 0.35
		quad.size = Vector2(1.3, 1.3)
		material.albedo_texture = _soft_texture()
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.5))
		grow.add_point(Vector2(1, 1.8))
		emitter.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		fade.colors = PackedColorArray([Color(0.2, 0.16, 0.13, 0.0), Color(0.24, 0.2, 0.17, 0.9), Color(0.5, 0.46, 0.42, 0.0)])
		emitter.color_ramp = fade
	quad.material = material
	emitter.mesh = quad
	add_child(emitter)
	_bursts.append(emitter)
	return emitter


## A marked mine: the half-buried disc ("mine" art, else drawn) with a little
## red flag on a wire stake beside it ("mine_marker" art, else drawn).
func _build_marker(m: Dictionary) -> void:
	var root := Node3D.new()
	root.position = m.pos
	add_child(root)
	m.node = root
	var disc := Card.new()
	if disc.setup("mine", 0.0, 0.28, true, false, true, false):
		root.add_child(disc)
	else:
		disc.free()
		root.add_child(_drawn_mine())
	var marker := Card.new()
	if marker.setup("mine_marker", 0.0, 0.8, true, false, true, false):
		marker.position = Vector3(0.22, 0, -0.06)
		root.add_child(marker)
	else:
		marker.free()
		var flag := _drawn_flag()
		flag.position = Vector3(0.22, 0, -0.06)
		root.add_child(flag)


func _drawn_mine() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.17
	cyl.bottom_radius = 0.2
	cyl.height = 0.09
	cyl.radial_segments = 14
	cyl.rings = 1
	body.mesh = cyl
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color("4d4a2e")
	olive.roughness = 0.8
	body.material_override = olive
	body.position = Vector3(0, 0.03, 0)
	root.add_child(body)
	var cap := MeshInstance3D.new()
	var nub := CylinderMesh.new()
	nub.top_radius = 0.05
	nub.bottom_radius = 0.06
	nub.height = 0.05
	nub.radial_segments = 8
	nub.rings = 1
	cap.mesh = nub
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("8a8471")
	metal.metallic = 0.4
	metal.roughness = 0.5
	cap.material_override = metal
	cap.position = Vector3(0, 0.09, 0)
	root.add_child(cap)
	return root


func _drawn_flag() -> Node3D:
	var root := Node3D.new()
	var stake := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.8, 0.025)
	stake.mesh = box
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color("6d6a62")
	wire.roughness = 0.6
	stake.material_override = wire
	stake.position = Vector3(0, 0.4, 0)
	root.add_child(stake)
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 0.74, 0)
	root.add_child(pivot)
	var cloth := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.16)
	cloth.mesh = quad
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("c62f1c")
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	red.roughness = 0.9
	cloth.material_override = red
	cloth.position = Vector3(0.13, -0.06, 0)
	pivot.add_child(cloth)
	_flags.append(pivot)
	return root


# --- small helpers --------------------------------------------------------------------------------

func _flat_quad(texture: Texture2D, color: Color, y: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = texture
	material.albedo_color = color
	material.render_priority = 1
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = Vector3(0, y, 0)
	return mesh


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A soft round blob, white, fading to nothing at the edge.
static func _soft_texture() -> Texture2D:
	if _soft == null:
		var n := 64
		var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				var a := clampf(1.0 - d, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, a * a))
		image.generate_mipmaps()
		_soft = ImageTexture.create_from_image(image)
	return _soft


## A fireball: white-hot middle, orange, then a sooty fringe.
static func _fire_texture() -> Texture2D:
	if not _textures.has("fire"):
		var n := 64
		var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.frequency = 0.12
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.8, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 0.9, 1), Color(1, 0.85, 0.4, 1), Color(1, 0.45, 0.12, 0.95), Color(0.35, 0.12, 0.05, 0.6), Color(0.2, 0.1, 0.05, 0)])
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				d += noise.get_noise_2d(x, y) * 0.18
				image.set_pixel(x, y, ramp.sample(clampf(d, 0.0, 1.0)))
		image.generate_mipmaps()
		_textures["fire"] = ImageTexture.create_from_image(image)
	return _textures.fire


## The shell's shadow: solid in the middle with a soft rim.
static func _shadow_texture() -> Texture2D:
	if not _textures.has("shadow"):
		var n := 64
		var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				image.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.55, 1.0, d)))
		image.generate_mipmaps()
		_textures["shadow"] = ImageTexture.create_from_image(image)
	return _textures.shadow


## A thin target ring.
static func _ring_texture() -> Texture2D:
	if _ring == null:
		var n := 128
		var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				var a := clampf(1.0 - absf(d - 0.93) / 0.05, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, a))
		image.generate_mipmaps()
		_ring = ImageTexture.create_from_image(image)
	return _ring


## A ragged scorch with a dark middle and thrown earth round the rim.
static func _scorch_texture() -> Texture2D:
	if _scorch == null:
		var n := 128
		var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.frequency = 0.06
		noise.seed = 7
		for y in n:
			for x in n:
				var v := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0) / (n / 2.0)
				var d := v.length() + noise.get_noise_2d(x, y) * 0.22
				var c: Color
				if d < 0.45:
					c = Color(0.08, 0.06, 0.05, 0.95)
				elif d < 0.62:
					c = Color(0.18, 0.13, 0.09, 0.9)
				elif d < 0.92:
					c = Color(0.33, 0.25, 0.17, clampf((0.92 - d) / 0.3, 0.0, 1.0) * 0.85)
				else:
					c = Color(0, 0, 0, 0)
				image.set_pixel(x, y, c)
		image.generate_mipmaps()
		_scorch = ImageTexture.create_from_image(image)
	return _scorch
