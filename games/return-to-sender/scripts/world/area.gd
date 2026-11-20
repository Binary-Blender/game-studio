extends Node3D
## Builds and runs one area from data/areas/<Game.area_id>.json
## (format in docs/architecture.md). Positions are [x, z] in metres.
##
## Area keys: id, name, music, backdrop (preset in backdrops.gd), ground (art
##   name), bounds [x_min, z_min, x_max, z_max], camera {x_min, x_max, height,
##   distance, look_y, fov}, entries {name: [x, z]}, pieces, actors, exits,
##   enemies, triggers, on_enter (event id or inline commands).
## Piece keys: art, pos, height, y, mirror, block, shaded, if_flag, unless_flag.
##   A piece with "requires" or "event" behaves as an actor (it needs an "id").
## Actor keys: id, art ("" = invisible hotspot), pos, height, mirror, block,
##   verb ("Look"), radius (1.8), event, if_flag, unless_flag, shaded, anim,
##   requires ("flatpack" | "smash" | "scan"): a party field ability opens it;
##     flatpack carries Stamp across it, smash removes it for good
##     (flag cleared.<area>.<id>), scan is how hidden actors are found.
##   hidden (true): only Mercy finds it: her Scan (ability button), or just
##     walking close with Mercy in the party (flag found.<area>.<id>).
##   on_use: event run after the ability works. sets_flag: flag set then too.
## Enemy keys: id, art, encounter, pos, patrol, speed, chase_speed, sight,
##   if_flag, unless_flag. Beaten ones stay gone (defeated.<area>.<id>).
## Exit keys: pos, radius (1.2), to, entry, requires_flag, locked_event, label,
##   requires (an ability the party must have; flatpack exits fold Stamp flat).
## Conditions (if_flag, unless_flag, the "if" command) also take "item:<id>".
## Conditions are re-checked whenever a flag or the inventory changes.
## Trigger keys: id, pos, radius (1.5), event, once, if_flag, unless_flag.
##
## User args: --demo-area <id> (boot.gd) makes the area play itself for recordings.

const Card := preload("res://scripts/world/card.gd")
const Player := preload("res://scripts/world/player.gd")
const Follower := preload("res://scripts/world/follower.gd")
const FieldEnemy := preload("res://scripts/world/field_enemy.gd")
const EventRunner := preload("res://scripts/world/event_runner.gd")
const DialogueBox := preload("res://scripts/world/dialogue_box.gd")
const Hud := preload("res://scripts/world/hud.gd")
const Backdrops := preload("res://scripts/world/backdrops.gd")
const InputSetup := preload("res://scripts/world/input_setup.gd")

const PAUSE_MENU := "res://scenes/ui/pause_menu.tscn"
const SAVE_MENU := "res://scenes/ui/save_menu.tscn"
## Field abilities when party.json doesn't say ("field": "smash").
const DEFAULT_ABILITY := {"stamp": "flatpack", "howie": "smash", "mercy": "scan"}
const ABILITY_VERB := {"flatpack": "Flat-pack", "smash": "Smash", "scan": "Scan"}
const SCAN_RANGE := 7.0
## Camera defaults: low and a little back, aimed so the party stands in the
## middle band of the screen (feet near 70%, a tall robot's head near 35%).
const CAM_HEIGHT := 2.6
const CAM_DISTANCE := 9.0
const CAM_LOOK_Y := 1.45
## While someone talks the camera tilts down this much, lifting everyone clear
## of the dialogue box, and frames the speaker together with the leader.
const TALK_LOOK_DROP := 0.5
## Fraction of the screen height where the bottom dialogue box starts.
const BOX_TOP := 0.70
const PAPER := Color("ece2cb")
const INK := Color("201a15")

signal loaded

var data := {}
var area_id := ""
var player: Player
var camera: Camera3D
var followers: Array = []
var actors := {}       # id -> {"data", "node", "blocker", "active"}
var enemies: Array = []
var blockers: Array = []
var trail: Array = []  # where the leader has been, newest first
var runner: Node
var dialogue: CanvasLayer
var hud: CanvasLayer
var busy := false
var is_loaded := false
## Tests: record battle/goto requests instead of changing scene.
var test_mode := false
var requested := {}

var _bounds := [-10.0, -2.5, 10.0, 2.5]
var _cam := {}
var _particles: Node3D
var _prompt: Label3D
var _exit_labels: Array = []
var _target := {}
var _exits_armed := false
var _inside_triggers := {}
var _invulnerable := 0.0
var _shake := 0.0
var _demo := false
var _demo_used := {}
var _pieces: Array = []   # [{"data", "node", "blocker"}]
var _dirty := false
var _talking := false
var _talk_focus: Node3D = null
var _event_actor: Node3D = null
var _look_y := CAM_LOOK_Y


func _ready() -> void:
	InputSetup.ensure()
	test_mode = Game.get_meta("world_test", false)
	_demo = Game.get_meta("world_demo", false)
	area_id = Game.area_id
	data = DB.area(area_id)
	if data.is_empty():
		push_error("Area %s isn't in data/areas" % area_id)
		data = {"id": area_id, "name": area_id}
	_build()
	# Nothing (pause, exits, enemies) until the parked event and the opening
	# have run: saving in between could strand a half-finished story beat.
	set_busy(true)
	Game.flag_changed.connect(_on_conditions_changed)
	Game.inventory_changed.connect(_on_conditions_changed)
	_after_load.call_deferred()


# --- building -------------------------------------------------------------------

func _build() -> void:
	var b: Array = data.get("bounds", _bounds)
	_bounds = [float(b[0]), float(b[1]), float(b[2]), float(b[3])]
	_particles = Backdrops.build(self, str(data.get("backdrop", "rust_dusk")), str(data.get("ground", "ground_dirt")), _bounds)
	Backdrops.add_lights(self, data.get("lights", []))

	for piece in data.get("pieces", []):
		if piece.has("requires") or piece.has("event"):
			_add_actor(piece)
			continue
		var card := _card(str(piece.get("art", "")), float(piece.get("height", 0.0)), 2.0, piece.get("shaded", true))
		card.position = _v(piece.pos, float(piece.get("y", 0.0)))
		card.set_mirrored(piece.get("mirror", false))
		card.visible = _shown(piece)
		add_child(card)
		var blocker := {}
		if float(piece.get("block", 0)) > 0.0:
			blocker = _make_blocker(card.position, float(piece.block), card.visible)
		_pieces.append({"data": piece, "node": card, "blocker": blocker})

	for actor in data.get("actors", []):
		_add_actor(actor)

	for entry in data.get("enemies", []):
		var id := str(entry.get("id", ""))
		if Game.check("defeated.%s.%s" % [area_id, id]):
			continue
		var enemy := FieldEnemy.new()
		enemy.setup(entry, _card(str(entry.get("art", "")), float(entry.get("height", 0.0)), 1.2))
		enemy.position = _v(entry.pos)
		enemy.visible = _shown(entry)
		enemy.blockers = blockers
		enemy.bounds = Rect2(_bounds[0], _bounds[1], _bounds[2] - _bounds[0], _bounds[3] - _bounds[1])
		add_child(enemy)
		enemies.append(enemy)

	for exit in data.get("exits", []):
		var label := Label3D.new()
		var target_name := str(DB.area(str(exit.get("to", ""))).get("name", ""))
		label.text = "▸ " + str(exit.get("label", target_name if target_name != "" else exit.get("to", "")))
		_style_label(label, 40)
		label.position = _v(exit.pos, 1.3)
		label.visible = false
		add_child(label)
		_exit_labels.append(label)

	player = Player.new()
	var lead := str(Game.party[0]) if not Game.party.is_empty() else "stamp"
	player.setup(_card(_robot_art(lead), float(DB.party.get(lead, {}).get("height", 0.0)), 1.55))
	player.bounds = Rect2(_bounds[0], _bounds[1], _bounds[2] - _bounds[0], _bounds[3] - _bounds[1])
	player.blockers = blockers
	player.position = _start_position()
	add_child(player)
	if player.position.x > (_bounds[0] + _bounds[2]) / 2.0 and Game.pending_entry != "":
		player.face(-1.0, true)
	_seed_trail()
	refresh_party()

	_cam = data.get("camera", {})
	_look_y = float(_cam.get("look_y", CAM_LOOK_Y))
	camera = Camera3D.new()
	camera.fov = float(_cam.get("fov", 40.0))
	add_child(camera)
	_follow(1.0)

	_prompt = Label3D.new()
	_style_label(_prompt, 56)
	_prompt.visible = false
	add_child(_prompt)

	hud = Hud.new()
	add_child(hud)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	runner = EventRunner.new()
	runner.area = self
	add_child(runner)
	if test_mode:
		hud.fast = true
		dialogue.auto = true
		runner.fast = true
	if _demo:
		dialogue.auto_delay = 0.9


func _add_actor(actor: Dictionary) -> void:
	var id := str(actor.get("id", "actor%d" % actors.size()))
	var node: Node3D = null
	var art := str(actor.get("art", ""))
	if art != "":
		node = _card(art, float(actor.get("height", 0.0)), 1.6, actor.get("shaded", true))
		node.set_mirrored(actor.get("mirror", false))
		if actor.has("anim"):
			node.play(str(actor.anim))
	else:
		node = Node3D.new()
	node.position = _v(actor.pos)
	add_child(node)
	var blocker := {}
	if float(actor.get("block", 0)) > 0.0:
		blocker = _make_blocker(node.position, float(actor.block), false)
	actors[id] = {"data": actor, "node": node, "blocker": blocker, "active": false, "hidden": false}
	_apply_actor_state(id)


## Shows or hides an actor from its conditions (an event's show/hide wins
## for the rest of this visit).
func _apply_actor_state(id: String) -> void:
	var actor: Dictionary = actors[id]
	var d: Dictionary = actor.data
	var shown := _shown(d) and not Game.check("cleared.%s.%s" % [area_id, id])
	actor.hidden = shown and d.get("hidden", false) and not Game.check("found.%s.%s" % [area_id, id])
	var visible_now: bool = actor.get("override", shown and not actor.hidden)
	actor.node.visible = visible_now
	actor.active = visible_now
	if not actor.blocker.is_empty():
		actor.blocker.active = visible_now


## Re-checks every condition in the area (flags or items changed).
func refresh_conditions() -> void:
	for id in actors:
		_apply_actor_state(id)
	for piece in _pieces:
		var shown := _shown(piece.data)
		piece.node.visible = shown
		if not piece.blocker.is_empty():
			piece.blocker.active = shown
	for enemy in enemies:
		enemy.visible = _shown(enemy.data)


func _on_conditions_changed(_what = null) -> void:
	_dirty = true


## A blocker circle; one that reaches both edges of the walkable depth is a
## wall (see Player.push_out): gates and rubble that must be dealt with.
func _make_blocker(pos: Vector3, radius: float, active: bool) -> Dictionary:
	var wall: bool = pos.z - radius <= float(_bounds[1]) + 0.05 and pos.z + radius >= float(_bounds[3]) - 0.05
	var blocker := {"pos": pos, "radius": radius, "active": active, "wall": wall}
	blockers.append(blocker)
	return blocker


func _card(art: String, height: float, default_height: float, shaded = true) -> Card:
	var card := Card.new()
	card.setup(art, height, default_height, bool(shaded))
	return card


func _robot_art(id: String) -> String:
	return str(DB.party.get(id, {}).get("art", id))


## Followers for everyone after the leader, standing behind them on the trail.
func refresh_party() -> void:
	for follower in followers:
		follower.queue_free()
	followers.clear()
	var back := 0.0
	var ahead_width: float = player.card.width
	for i in range(1, Game.party.size()):
		var id := str(Game.party[i])
		var follower := Follower.new()
		var card := _card(_robot_art(id), float(DB.party.get(id, {}).get("height", 0.0)), 1.8)
		follower.setup(id, card, i - 1, self)
		# Half of each neighbour's width: a line of paper dolls, edge to edge.
		back += maxf(Follower.SPACING, (ahead_width + card.width) * 0.5 * 0.95)
		ahead_width = card.width
		follower.distance = back
		follower.position = trail_point(back)
		follower.face(player.facing)
		add_child(follower)
		followers.append(follower)


func _start_position() -> Vector3:
	var entries: Dictionary = data.get("entries", {})
	if Game.pending_entry == "" and not (Game.player_pos == Vector2.ZERO and not entries.is_empty()):
		return Vector3(Game.player_pos.x, 0, Game.player_pos.y)
	var spot = entries.get(Game.pending_entry, null)
	if spot == null:
		spot = entries.get("start", null)
	if spot == null and not entries.is_empty():
		spot = entries.values()[0]
	return _v(spot) if spot != null else Vector3((_bounds[0] + _bounds[2]) / 2.0, 0, 0)


func _seed_trail() -> void:
	trail.clear()
	for k in range(1, 24):
		var p := player.position - Vector3(player.facing * 0.5 * k, 0, 0)
		p.x = clampf(p.x, _bounds[0] - 2.0, _bounds[2] + 2.0)
		trail.append(p)


# --- after loading: resume, opening event, on_enter ---------------------------------

func _after_load() -> void:
	Audio.music(str(data.get("music", "")))
	var battle: Dictionary = Game.last_battle
	var outcome := str(battle.get("outcome", ""))
	if not battle.is_empty():
		Game.last_battle = {}
		if outcome != "win":
			_invulnerable = 2.5
			var enemy_id := str(Game.battle_request.get("field_enemy", ""))
			for enemy in enemies:
				if enemy.data.get("id", "") == enemy_id:
					enemy.calm()
	await hud.fade_in()
	hud.show_area_name(str(data.get("name", "")))
	if Game.has_meta("world_resume"):
		var rest: Array = Game.get_meta("world_resume")
		Game.remove_meta("world_resume")
		# The rest of an event battle plays only if the story goes on from it:
		# a win, or a loss the event allowed. Fleeing drops it.
		var lose_mode := str(Game.battle_request.get("lose", "gameover"))
		if outcome == "win" or (outcome == "lose" and lose_mode == "continue"):
			await runner.run(rest)
	if Game.pending_event != "" and not runner._halt:
		var opening := Game.pending_event
		Game.pending_event = ""
		await runner.run(opening)
	if data.has("on_enter") and not runner._halt:
		await runner.run(data.on_enter)
	if runner._halt:
		return   # a battle or goto is taking us away
	set_busy(false)
	is_loaded = true
	loaded.emit()


# --- every frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_follow(delta)
	_particles.position = Vector3(camera.position.x, 4.0, -2.0)
	Game.player_pos = Vector2(player.position.x, player.position.z)
	_record_trail()
	_invulnerable = maxf(0.0, _invulnerable - delta)
	if _dirty:
		_dirty = false
		refresh_conditions()

	var can_chase := not busy and _invulnerable <= 0.0 and is_loaded
	for enemy in enemies:
		if not enemy.visible:
			continue
		if enemy.update(delta, player.position, can_chase) and can_chase:
			_start_field_battle(enemy, false)
			return

	if _demo:
		_run_demo()
	_update_target()
	if busy or not is_loaded:
		return
	_auto_reveal()
	_check_exits()
	_check_triggers()


func _record_trail() -> void:
	if trail.is_empty() or player.position.distance_to(trail[0]) > 0.1:
		trail.push_front(player.position)
		if trail.size() > 240:
			trail.pop_back()


## The point `dist` metres back along the leader's path.
func trail_point(dist: float) -> Vector3:
	var prev: Vector3 = player.position
	var travelled := 0.0
	for point in trail:
		var seg := prev.distance_to(point)
		if travelled + seg >= dist:
			return prev.lerp(point, (dist - travelled) / maxf(seg, 0.001))
		travelled += seg
		prev = point
	return prev


func _follow(delta: float) -> void:
	var lo := float(_cam.get("x_min", _bounds[0] + 4.0))
	var hi := float(_cam.get("x_max", _bounds[2] - 4.0))
	if lo > hi:
		lo = (lo + hi) / 2.0
		hi = lo
	var target := _camera_target(lo, hi)
	var blend := clampf(delta * 2.8, 0.0, 1.0)
	camera.position = camera.position.lerp(target, blend)
	var want_look := float(_cam.get("look_y", CAM_LOOK_Y)) - (TALK_LOOK_DROP if _talking else 0.0)
	_look_y = lerpf(_look_y, want_look, blend)
	camera.look_at(Vector3(camera.position.x, _look_y, player.position.z * 0.5))
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25


func _camera_target(lo: float, hi: float) -> Vector3:
	var focus_x: float = player.position.x + (player.facing * 0.8 if player.moving else player.facing * 0.4)
	if _talking and _talk_focus != null and _talk_focus != player and is_instance_valid(_talk_focus):
		focus_x = (player.position.x + _talk_focus.position.x) / 2.0
	return Vector3(clampf(focus_x, lo, hi), float(_cam.get("height", CAM_HEIGHT)),
		float(_cam.get("distance", CAM_DISTANCE)) + player.position.z * 0.35)


## Before each line: frame the speaker, and move the box to the top of the
## screen if it would still cover them once the camera settles.
func focus_speaker(speaker: String) -> void:
	_talking = true
	_talk_focus = _speaker_node(speaker)
	dialogue.set_at_top(_box_would_cover(_talk_focus))


func end_talk() -> void:
	_talking = false
	_talk_focus = null
	_event_actor = null
	dialogue.set_at_top(false)


func _speaker_node(speaker: String) -> Node3D:
	var id := speaker.to_lower()
	if actors.has(id) and actors[id].node.visible:
		return actors[id].node
	for follower in followers:
		if follower.robot_id == id:
			return follower
	if not Game.party.is_empty() and str(Game.party[0]) == id:
		return player
	if _event_actor != null and is_instance_valid(_event_actor) and _event_actor.visible:
		return _event_actor
	return player


## Where the speaker will sit on screen once the camera has settled.
func _box_would_cover(node: Node3D) -> bool:
	if node == null or camera == null:
		return false
	var lo := float(_cam.get("x_min", _bounds[0] + 4.0))
	var hi := float(_cam.get("x_max", _bounds[2] - 4.0))
	var saved := camera.global_transform
	camera.position = _camera_target(minf(lo, hi), maxf(lo, hi))
	camera.look_at(Vector3(camera.position.x, float(_cam.get("look_y", CAM_LOOK_Y)) - TALK_LOOK_DROP, player.position.z * 0.5))
	var size := get_viewport().get_visible_rect().size
	var feet := camera.unproject_position(node.global_position)
	var height: float = node.card.height if "card" in node and node.card != null else (node.height if "height" in node else 1.5)
	var head := camera.unproject_position(node.global_position + Vector3(0, height * 0.6, 0))
	camera.global_transform = saved
	var x := feet.x / size.x
	return x > 0.12 and x < 0.88 and minf(feet.y, head.y + (feet.y - head.y) * 0.5) / size.y > BOX_TOP


# --- what the player can reach -------------------------------------------------------

func _update_target() -> void:
	_target = {}
	if not busy:
		var best := INF
		for id in actors:
			var actor: Dictionary = actors[id]
			if not actor.active:
				continue
			var d: Dictionary = actor.data
			if not d.has("event") and not d.has("requires"):
				continue
			var dist := _flat(player.position - actor.node.position).length()
			var reach := float(d.get("radius", maxf(1.8, float(d.get("block", 0.0)) + 0.9)))
			if dist < reach and dist < best:
				best = dist
				_target = actor
	_prompt.visible = not _target.is_empty()
	if _prompt.visible:
		var d: Dictionary = _target.data
		var req := str(d.get("requires", ""))
		var verb := str(d.get("verb", "Look"))
		if req != "" and party_has(req):
			verb = ABILITY_VERB.get(req, verb)
		_prompt.text = "E  " + verb
		var h: float = d.get("prompt_height", _target.node.height if "height" in _target.node else 1.4)
		_prompt.position = _target.node.position + Vector3(0, h + 0.35, 0.3)
	for i in _exit_labels.size():
		var exit: Dictionary = data.exits[i]
		_exit_labels[i].visible = not busy and _shown(exit) and _flat(player.position - _v(exit.pos)).length() < float(exit.get("radius", 1.2)) + 3.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if not busy and is_loaded:
			get_viewport().set_input_as_handled()
			open_pause()
		return
	if busy or not is_loaded:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interact()
	elif event.is_action_pressed("ability"):
		get_viewport().set_input_as_handled()
		use_ability()


## Interact: hit a nearby enemy first (a first strike), else use the target.
func interact() -> void:
	for enemy in enemies:
		if not enemy.visible:
			continue
		var to: Vector3 = _flat(enemy.position - player.position)
		if to.length() < 1.7 and (signf(to.x) == player.facing or to.length() < 0.9):
			_start_field_battle(enemy, true)
			return
	if _target.is_empty():
		return
	Audio.sfx("confirm")
	await use_actor(_target)


func use_actor(actor: Dictionary) -> void:
	var d: Dictionary = actor.data
	var req := str(d.get("requires", ""))
	if req != "" and party_has(req) and req != "scan":
		await _ability_on(req, actor)
		return
	if d.has("event"):
		_event_actor = actor.node
		await runner.run(d.event)
	elif req != "":
		hud.toast("Someone who can %s could get past this." % ABILITY_VERB.get(req, req).to_lower())


## The ability button: the target's ability if it has one we can use, else Scan.
func use_ability() -> void:
	if not _target.is_empty():
		var req := str(_target.data.get("requires", ""))
		if req != "" and req != "scan" and party_has(req):
			await _ability_on(req, _target)
			return
	if party_has("scan"):
		await scan()
	else:
		hud.toast("Nothing here to use an ability on.")


func party_has(ability: String) -> bool:
	for id in Game.party:
		var field := str(DB.party.get(id, {}).get("field", DEFAULT_ABILITY.get(id, "")))
		if field == ability:
			return true
	return false


func _ability_on(kind: String, actor: Dictionary) -> void:
	var d: Dictionary = actor.data
	set_busy(true)
	var node: Node3D = actor.node
	match kind:
		"flatpack":
			Audio.sfx("flatpack")
			var side := signf(player.position.x - node.position.x)
			if side == 0.0:
				side = -player.facing
			var radius := float(d.get("block", 0.6))
			var to := Vector3(node.position.x - side * (radius + 0.7), 0, clampf(node.position.z + 0.2, _bounds[1], _bounds[3]))
			to.x = clampf(to.x, _bounds[0], _bounds[2])
			player.scripted = true
			player.face(-side)
			var tween := create_tween().set_trans(Tween.TRANS_SINE)
			tween.tween_property(player.card, "scale", Vector3(0.15, 1.0, 1.0), 0.18)
			tween.tween_property(player, "position", to, 0.0 if test_mode else 0.55)
			tween.tween_property(player.card, "scale", Vector3.ONE, 0.18)
			await tween.finished
			player.scripted = false
		"smash":
			Audio.sfx("smash")
			shake(0.5)
			hud.flash(0.4)
			var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tween.tween_property(node, "scale", Vector3(1.3, 0.05, 1.0), 0.0 if test_mode else 0.35)
			tween.parallel().tween_property(node, "rotation:z", 0.4, 0.0 if test_mode else 0.35)
			await tween.finished
			Game.set_flag("cleared.%s.%s" % [area_id, d.get("id", "")])
			refresh_conditions()
	if d.has("sets_flag"):
		Game.set_flag(str(d.sets_flag))
	set_busy(false)
	if d.has("on_use"):
		await runner.run(d.on_use)


## Mercy's scan: a pulse that reveals hidden actors nearby.
func scan() -> void:
	Audio.sfx("scan")
	hud.flash(0.25)
	var found := 0
	for id in actors:
		if actors[id].hidden and _flat(player.position - actors[id].node.position).length() <= SCAN_RANGE:
			_reveal(id)
			found += 1
	hud.toast("Scan: found something!" if found else "Scan: nothing hidden here.")


## With Mercy along, hidden things pop out as you pass close by.
func _auto_reveal() -> void:
	if not party_has("scan"):
		return
	for id in actors:
		if actors[id].hidden and _flat(player.position - actors[id].node.position).length() < 3.0:
			Audio.sfx("scan")
			hud.toast("Mercy found something!")
			_reveal(id)


func _reveal(id: String) -> void:
	Game.set_flag("found.%s.%s" % [area_id, id])
	_apply_actor_state(id)
	var node: Node3D = actors[id].node
	node.scale = Vector3(0.01, 0.01, 0.01)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(node, "scale", Vector3.ONE, 0.01 if test_mode else 0.45)


# --- exits, triggers, battles --------------------------------------------------------

func _check_exits() -> void:
	var inside_any := false
	for exit in data.get("exits", []):
		if not _shown(exit):
			continue
		if _flat(player.position - _v(exit.pos)).length() >= float(exit.get("radius", 1.2)):
			continue
		inside_any = true
		if not _exits_armed:
			continue
		_exits_armed = false
		var need := str(exit.get("requires", ""))
		if not EventRunner.cond(str(exit.get("requires_flag", ""))) or (need != "" and not party_has(need)):
			var away := signf((_bounds[0] + _bounds[2]) / 2.0 - player.position.x)
			player.position.x += away * 0.8
			if exit.has("locked_event"):
				runner.run(exit.locked_event)
			elif need != "":
				hud.toast("Someone who can %s could get through here." % ABILITY_VERB.get(need, need).to_lower())
			return
		if need == "flatpack":
			Audio.sfx("flatpack")
			player.scripted = true
			create_tween().tween_property(player.card, "scale", Vector3(0.15, 1.0, 1.0), 0.18)
		go(str(exit.get("to", "")), str(exit.get("entry", "")))
		return
	if not inside_any:
		_exits_armed = true


func _check_triggers() -> void:
	for trigger in data.get("triggers", []):
		var id := str(trigger.get("id", ""))
		var inside := _shown(trigger) and _flat(player.position - _v(trigger.pos)).length() < float(trigger.get("radius", 1.5))
		var was_inside: bool = _inside_triggers.get(id, false)
		_inside_triggers[id] = inside
		if not inside or was_inside:
			continue
		var once_flag := "trig.%s.%s" % [area_id, id]
		if trigger.get("once", false):
			if Game.check(once_flag):
				continue
			Game.set_flag(once_flag)
		runner.run(trigger.get("event", []))
		return


## Leaves for another area (exits and the goto command).
func go(to: String, entry: String) -> void:
	set_busy(true)
	Audio.sfx("door")
	await hud.fade_out()
	if test_mode:
		requested = {"goto": to, "entry": entry}
		return
	Game.goto_area(to, entry)


func _start_field_battle(enemy: Node3D, first_strike: bool) -> void:
	if busy:
		return
	set_busy(true)
	Audio.sfx("smash" if first_strike else "cancel")
	shake(0.35)
	hud.flash(0.9 if first_strike else 0.6)
	var opts := {"field_enemy": str(enemy.data.get("id", "")), "first_strike": first_strike, "can_flee": true}
	await _battle_transition()
	_begin_battle(str(enemy.data.get("encounter", "")), opts)


## A battle from an event; `rest` is what the event still has to say afterwards.
func event_battle(encounter: String, lose: String, rest: Array) -> void:
	set_busy(true)
	if not rest.is_empty():
		Game.set_meta("world_resume", rest)
	await _battle_transition()
	_begin_battle(encounter, {"lose": lose, "can_flee": false})


func _battle_transition() -> void:
	if test_mode:
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "fov", camera.fov * 0.7, 0.4)
	await hud.fade_out(0.4)


func _begin_battle(encounter: String, opts: Dictionary) -> void:
	Game.player_pos = Vector2(player.position.x, player.position.z)
	if test_mode:
		requested = {"battle": encounter, "opts": opts, "resume": Game.get_meta("world_resume", [])}
		return
	if not ResourceLoader.exists(Game.BATTLE_SCENE):
		# No battle scene yet: count it as won so the world stays playable.
		Game.battle_request = opts.duplicate()
		Game.battle_request["encounter"] = encounter
		Game.end_battle({"outcome": "win", "rewards": {}})
		return
	Game.start_battle(encounter, opts)


# --- helpers used by events --------------------------------------------------------

func set_busy(value: bool) -> void:
	busy = value
	player.frozen = value
	hud.set_help_visible(not value)


func _actor_node(id: String) -> Node3D:
	if id == "player" or id == "stamp" and not actors.has("stamp"):
		return player
	if actors.has(id):
		return actors[id].node
	for follower in followers:
		if follower.robot_id == id:
			return follower
	push_warning("Event: no actor %s in %s" % [id, area_id])
	return null


func move_actor(id: String, to: Vector2, time: float) -> void:
	var node := _actor_node(id)
	if node == null:
		return
	var target := Vector3(to.x, node.position.y, to.y)
	var card = node.card if "card" in node else node
	if "scripted" in node:
		node.scripted = true
	var dx := target.x - node.position.x
	if absf(dx) > 0.05:
		if node.has_method("face"):
			node.face(signf(dx))
		elif card.has_method("set_mirrored"):
			card.set_mirrored(dx < 0.0)
	if card.has_method("play"):
		card.play("walk")
	var tween := create_tween()
	tween.tween_property(node, "position", target, 0.0 if runner.fast else time)
	await tween.finished
	if card.has_method("play"):
		card.play("idle")
	if "scripted" in node:
		node.scripted = false
	var actor: Dictionary = actors.get(id, {})
	if actor.has("blocker") and not actor.blocker.is_empty():
		actor.blocker.pos = node.position


func face_actor(id: String, dir: String) -> void:
	var node := _actor_node(id)
	if node == null:
		return
	var sign_x := -1.0 if dir == "left" else 1.0
	if node.has_method("face"):
		node.face(sign_x)
	elif node.has_method("set_mirrored"):
		node.set_mirrored(sign_x < 0.0)


func set_actor_visible(id: String, value: bool) -> void:
	if not actors.has(id):
		push_warning("Event: no actor %s in %s" % [id, area_id])
		return
	actors[id]["override"] = value
	_apply_actor_state(id)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func heal_party() -> void:
	load("res://scripts/battle/rules.gd").heal_all()   # Integrity, Heat and the battery
	Audio.sfx("save")
	hud.toast("The party is fully repaired.")


func open_save() -> void:
	Game.player_pos = Vector2(player.position.x, player.position.z)
	if test_mode:
		requested = {"save": true}
		return
	if ResourceLoader.exists(SAVE_MENU):
		hud.clear_toast()
		var menu: Node = load(SAVE_MENU).instantiate()
		add_child(menu)
		if menu.has_signal("closed"):
			await menu.closed
		if is_instance_valid(menu):
			menu.queue_free()
	else:
		Game.save_game(1)
		Audio.sfx("save")
		hud.toast("Saved.")


func open_pause() -> void:
	if not ResourceLoader.exists(PAUSE_MENU):
		return
	set_busy(true)
	hud.clear_toast()
	var menu: Node = load(PAUSE_MENU).instantiate()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu)
	get_tree().paused = true
	var closer := PauseCloser.new()
	closer.menu = menu
	add_child(closer)
	if menu.has_signal("closed"):
		await menu.closed
	closer.queue_free()
	get_tree().paused = false
	if is_instance_valid(menu):
		menu.queue_free()
	set_busy(false)


## While the pause menu is open: the pause button (P, Start) closes it again.
## Esc stays with the menu, where it backs out a level at a time.
class PauseCloser extends Node:
	var menu: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(menu) or not menu.get("_armed"):
			return
		if event.is_action_pressed("pause") and not event.is_action_pressed("ui_cancel") and menu.has_method("close"):
			get_viewport().set_input_as_handled()
			menu.close()


## Hides an area actor with this id, if there is one (a robot joining the party
## stops standing around as an NPC the moment it becomes a follower).
func hide_actor_if_present(id: String) -> void:
	if actors.has(id):
		set_actor_visible(id, false)


# --- demo: walk the area for recordings ------------------------------------------

func _run_demo() -> void:
	player.auto_input = Vector2.ZERO
	if busy or not is_loaded:
		return
	if not _target.is_empty() and not _demo_used.has(_target.data.get("id", "")):
		_demo_used[_target.data.get("id", "")] = true
		use_actor(_target)
		return
	if player.position.x < _bounds[2] - 1.5:
		player.auto_input = Vector2(1, sin(Time.get_ticks_msec() / 900.0) * 0.35)


# --- small helpers ------------------------------------------------------------------

func _shown(entry: Dictionary) -> bool:
	var unless := str(entry.get("unless_flag", ""))
	return EventRunner.cond(str(entry.get("if_flag", ""))) and (unless == "" or not EventRunner.cond(unless))


static func _v(pos, y := 0.0) -> Vector3:
	if pos is Array and pos.size() >= 2:
		return Vector3(float(pos[0]), y, float(pos[1]))
	return Vector3(0, y, 0)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _style_label(label: Label3D, size: int) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	font.font_weight = 600
	label.font = font
	label.font_size = size
	label.outline_size = 14
	label.outline_modulate = INK
	label.modulate = PAPER
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
