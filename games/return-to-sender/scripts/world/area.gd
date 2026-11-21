extends Node3D
## Builds and runs one area from data/areas/<Game.area_id>.json
## (format in docs/architecture.md). Positions are [x, z] in metres.
##
## Area keys: id, name, music, backdrop (preset in backdrops.gd), ground (art
##   name), bounds [x_min, z_min, x_max, z_max], camera {x_min, x_max, height,
##   distance, look_y, fov}, entries {name: [x, z]}, pieces, actors, exits,
##   enemies, triggers, on_enter (event id or inline commands).
##   water: zones [{"x": [from, to], "z": [from, to], "depth": "deep" |
##   "shallow", "art": "water_surface", "draw": true}] (water.gd). Deep water
##   stops the party unless the leader can wade (Howie); the others ride on
##   his back. Shallow slows walking a little. Zones draw their own water;
##   "draw": false if the area lays flat water pieces there itself.
##   mines: [{"id": "m1", "pos": [x, z], "if_flag", "unless_flag"}]
##   (hazards.gd). Hidden until Mercy's Scan marks every mine within
##   SCAN_RANGE (flag mine_seen.<area>.<id>); a marked mine shows mine_marker
##   and blocks. The leader stepping within 0.55 of an unmarked one sets it
##   off: a blast (below) and the mine is spent (flag mine.<area>.<id>).
##   mine_hint: event id or commands, run after the first mine ever goes off
##   here (flag mine_hint.<area>).
##   shelling: zones [{"x": [a, b], "z": [c, d], "period": 7.0, "first": 3.5,
##   "until_flag": "fire_control_beaten", "if_flag", "unless_flag"}]. While
##   the leader is inside, every period seconds (the first after "first",
##   default half a period) a shell whistles and a shadow grows where the
##   leader stands; it lands 1.6 s later, a blast if the leader is still
##   within 1.4. shell_hint: like mine_hint, for the first shell hit.
##   A blast: sfx mine_blast, shake, paper scraps, hud.flash_damage() (ui-audio),
##   the area's `blasted(at, kind)` signal, 10% of every robot's max Integrity
##   (never below 1), and the leader thrown back along their trail to the
##   last safe spot. No battle; nothing can strand the party.
## Piece keys: art, pos, height, y, mirror, block, shaded, if_flag, unless_flag.
##   A piece with "requires" or "event" behaves as an actor (it needs an "id").
##   flat (true, or "flat" in the art's manifest entry): lies on the ground,
##     centred on pos; size [w, d] (default: the art's own), tile (metres; the
##     manifest's "tile" by default) repeats it. Water art gets the water look:
##     a puddle (an uneven oval) unless "shape": "rect"; "depth" picks the tone.
## Actor keys: id, art ("" = invisible hotspot), pos, height, mirror, block,
##   verb ("Look"), radius (1.8), event, if_flag, unless_flag, shaded, anim,
##   requires ("flatpack" | "smash" | "scan" | "wade" | "dig"): a party field
##     ability opens it; flatpack carries Stamp across it, smash removes it for
##     good (flag cleared.<area>.<id>), scan is how hidden actors are found,
##     wade is deep water only a wading leader crosses (asking puts Howie in
##     front), dig (Pick) digs it up for good (cleared.<area>.<id>) and hands
##     over what's inside: gives ("item_id" or ["item_id", count]), scrap (n),
##     reveals (actor ids, or one id, kept hidden until it's dug up).
##   hidden (true): only Mercy finds it: her Scan (ability button), or just
##     walking close with Mercy in the party (flag found.<area>.<id>).
##   on_use: event run after the ability works. sets_flag: flag set then too.
## Enemy keys: id, art, encounter, pos, patrol, speed, chase_speed, sight,
##   if_flag, unless_flag. Beaten ones stay gone (defeated.<area>.<id>).
##   Enemies keep out of deep water unless they start in it.
## Exit keys: pos, radius (1.2), to, entry, requires_flag, locked_event, label,
##   requires (an ability the party must have; flatpack exits fold Stamp flat;
##   wade needs the leader to wade).
## The leader (Game.party[0]) walks in front; Tab / Y (switch_leader) puts the
##   next robot in front. Field abilities belong to the whole party, except
##   wading, which the leader must do. party.json "field" is a string or a list.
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
const Water := preload("res://scripts/world/water.gd")
const Hazards := preload("res://scripts/world/hazards.gd")

const PAUSE_MENU := "res://scenes/ui/pause_menu.tscn"
const SAVE_MENU := "res://scenes/ui/save_menu.tscn"
const SHOP_SCENE := "res://scenes/ui/shop.tscn"
## Field abilities each robot has whatever party.json says (its "field", a
## string or a list, adds to these).
const DEFAULT_ABILITY := {"stamp": ["flatpack"], "howie": ["smash", "wade"], "mercy": ["scan"], "pick": ["dig"]}
const ABILITY_VERB := {"flatpack": "Flat-pack", "smash": "Smash", "scan": "Scan", "wade": "Wade", "dig": "Dig"}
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
## A mine went off under the party, or a shell landed on it ("mine" | "shell").
## The HUD has already flashed (hud.flash_damage); listeners add to it.
signal blasted(at: Vector3, kind: String)

var data := {}
var area_id := ""
var player: Player
var camera: Camera3D
var water: Node3D       # water.gd: zones, ripples, reflections
var hazards: Node3D     # hazards.gd: mines and shelling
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
## Shops the shop command opened (tests read it). shop_packed: a stand-in shop
## scene for tests (otherwise SHOP_SCENE; in test mode without one, skipped).
var shops_opened: Array = []
var shop_packed: PackedScene = null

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
var _revealed_by := {}    # actor/piece id -> the dig actor that uncovers it
var _water_hint := 0.0


func _ready() -> void:
	InputSetup.ensure()
	add_to_group("area")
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
	var backdrop := str(data.get("backdrop", "rust_dusk"))
	_particles = Backdrops.build(self, backdrop, str(data.get("ground", "ground_dirt")), _bounds)
	Backdrops.add_lights(self, data.get("lights", []))
	water = Water.new()
	add_child(water)
	water.setup(self, data.get("water", []), Backdrops.preset(backdrop))
	hazards = Hazards.new()
	add_child(hazards)
	hazards.setup(self, data.get("mines", []), data.get("shelling", []))

	for list in [data.get("pieces", []), data.get("actors", [])]:
		for entry in list:
			if str(entry.get("requires", "")) != "dig":
				continue
			var uncovers = entry.get("reveals", [])
			for rid in (uncovers if uncovers is Array else [uncovers]):
				_revealed_by[str(rid)] = str(entry.get("id", ""))

	for piece in data.get("pieces", []):
		if piece.has("requires") or piece.has("event"):
			_add_actor(piece)
			continue
		if str(piece.get("art", "")) == "crater" and DB.art("crater").is_empty():
			var mark: Node3D = hazards.scorch_piece(piece)
			mark.visible = _shown_here(piece)
			_pieces.append({"data": piece, "node": mark, "blocker": {}})
			continue
		if piece.get("flat", DB.art(str(piece.get("art", ""))).get("flat", false)):
			_pieces.append({"data": piece, "node": water.add_flat(piece, _shown_here(piece)), "blocker": {}})
			continue
		var card := _card(str(piece.get("art", "")), float(piece.get("height", 0.0)), 2.0, piece.get("shaded", true))
		card.position = _v(piece.pos, float(piece.get("y", 0.0)))
		card.set_mirrored(piece.get("mirror", false))
		card.visible = _shown_here(piece)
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
		enemy.water = water
		enemy.bounds = Rect2(_bounds[0], _bounds[1], _bounds[2] - _bounds[0], _bounds[3] - _bounds[1])
		add_child(enemy)
		enemies.append(enemy)
		water.track(enemy, "enemy")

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
	player.water = water
	player.position = _start_position()
	add_child(player)
	water.track(player, "player")
	_update_wading()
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

	# Standing pieces near the water are mirrored in it; actors move, so they
	# are followed every frame like the party.
	for piece in _pieces:
		if piece.node is Card and piece.node.get_parent() == self:
			water.add_reflector(piece.node)
	for id in actors:
		var node: Node3D = actors[id].node
		if str(actors[id].data.get("requires", "")) == "wade":
			water.wade_actors = true
		if node is Card:
			if actors[id].data.has("requires"):
				water.add_reflector(node)
			else:
				water.track(node, "actor")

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
	if str(actor.get("requires", "")) == "dig" and DB.art(art).is_empty():
		node = _mound(float(actor.get("height", 0.0)), float(actor.get("block", 0.0)))
	elif art != "":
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
	var shown := _shown_here(d) and not Game.check("cleared.%s.%s" % [area_id, id])
	actor.hidden = shown and d.get("hidden", false) and not Game.check("found.%s.%s" % [area_id, id])
	var visible_now: bool = actor.get("override", shown and not actor.hidden)
	actor.node.visible = visible_now
	actor.active = visible_now
	if not actor.blocker.is_empty():
		# Deep water (requires wade) only stops those whose leader can't wade.
		actor.blocker.active = visible_now and not (str(d.get("requires", "")) == "wade" and leader_has("wade"))


## Re-checks every condition in the area (flags or items changed).
func refresh_conditions() -> void:
	for id in actors:
		_apply_actor_state(id)
	for piece in _pieces:
		var shown := _shown_here(piece.data)
		piece.node.visible = shown
		if not piece.blocker.is_empty():
			piece.blocker.active = shown
	for enemy in enemies:
		enemy.visible = _shown(enemy.data)
	hazards.refresh()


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
## flip: they turn over into place (the leader just changed).
func refresh_party(flip := false) -> void:
	for follower in followers:
		water.untrack(follower)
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
		water.track(follower, "follower")
		if flip and not test_mode:
			card.scale.x = 0.0
			create_tween().tween_property(card, "scale:x", 1.0, 0.3).set_delay(0.06 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	_water_hint = maxf(0.0, _water_hint - delta)
	if player.bumped_water:
		player.bumped_water = false
		_at_deep_edge()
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
	if hazards.check(delta):
		return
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
	elif event.is_action_pressed("switch_leader"):
		get_viewport().set_input_as_handled()
		switch_leader()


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
		await _use_ability_on(req, actor)
		return
	if d.has("event"):
		_event_actor = actor.node
		await runner.run(d.event)
	elif req == "dig":
		hud.toast("Something's buried here. Someone who can dig could get it out.")
	elif req == "wade":
		hud.toast("Too deep to cross. Someone who can wade could get through.")
	elif req != "":
		hud.toast("Someone who can %s could get past this." % ABILITY_VERB.get(req, req).to_lower())


## The ability button: the target's ability if it has one we can use, else Scan.
func use_ability() -> void:
	if not _target.is_empty():
		var req := str(_target.data.get("requires", ""))
		if req != "" and req != "scan" and party_has(req):
			await _use_ability_on(req, _target)
			return
	if party_has("scan"):
		await scan()
	else:
		hud.toast("Nothing here to use an ability on.")


## Wading is the leader's job: asking for it puts the wader in front first.
func _use_ability_on(req: String, actor: Dictionary) -> void:
	if req == "wade" and not leader_has("wade"):
		if not switch_leader(member_with("wade")):
			return
	await _ability_on(req, actor)


## A robot's field abilities: DEFAULT_ABILITY plus party.json "field" (a
## string or a list of strings).
static func abilities_of(id: String) -> Array:
	var list: Array = DEFAULT_ABILITY.get(id, []).duplicate()
	var field = DB.party.get(id, {}).get("field", null)
	for ability in (field if field is Array else [field]):
		if ability is String and ability != "" and not ability in list:
			list.append(ability)
	return list


func party_has(ability: String) -> bool:
	return member_with(ability) != ""


## The first party member (leader first) with this ability, or "".
func member_with(ability: String) -> String:
	for id in Game.party:
		if ability in abilities_of(str(id)):
			return str(id)
	return ""


func leader_id() -> String:
	return str(Game.party[0]) if not Game.party.is_empty() else "stamp"


func leader_has(ability: String) -> bool:
	return ability in abilities_of(leader_id())


# --- the leader, and wading --------------------------------------------------------------

## Puts another robot in front: `to`, or the next in line. The party order
## turns round (the leader is Game.party[0]). Not while anyone's in deep water.
func switch_leader(to := "") -> bool:
	if Game.party.size() < 2 or (to != "" and (to == leader_id() or not to in Game.party)):
		return to == leader_id()
	if water_depth(player.position) == "deep" or followers.any(func(f): return f.riding):
		hud.toast("Not in the middle of deep water!")
		return false
	var order: Array = Game.party.duplicate()
	order.push_back(order.pop_front())
	while to != "" and str(order[0]) != to:
		order.push_back(order.pop_front())
	Game.party = order
	var lead := leader_id()
	player.set_card(_card(_robot_art(lead), float(DB.party.get(lead, {}).get("height", 0.0)), 1.55), test_mode)
	refresh_party(true)
	_update_wading()
	Game.party_changed.emit()
	Audio.sfx("flatpack")
	var verbs := PackedStringArray()
	for ability in abilities_of(lead):
		verbs.append(ABILITY_VERB.get(ability, ability.capitalize()))
	hud.toast("%s leads%s" % [EventRunner.robot_name(lead).capitalize(), (": " + ", ".join(verbs)) if not verbs.is_empty() else ""])
	return true


## The leader decides whether deep water stops the party.
func _update_wading() -> void:
	if player != null:
		player.can_wade = leader_has("wade")
	for id in actors:
		if str(actors[id].data.get("requires", "")) == "wade":
			_apply_actor_state(id)


## "deep", "shallow" or "" at a point: the water zones, plus deep-water
## actors ("requires": "wade") that are showing.
func water_depth(pos: Vector3) -> String:
	var depth: String = water.depth_at(pos) if water != null else ""
	if depth == "deep":
		return depth
	for id in actors:
		var actor: Dictionary = actors[id]
		if str(actor.data.get("requires", "")) == "wade" and actor.node.visible:
			if _flat(pos - actor.node.position).length() < float(actor.data.get("block", 1.0)):
				return "deep"
	return depth


## A follower rides on the leader's back while the leader wades, or while
## its own bit of the trail is still under deep water. Waders wade instead.
func should_ride(follower: Node3D) -> bool:
	if not leader_has("wade") or "wade" in abilities_of(follower.robot_id):
		return false
	return water_depth(player.position) == "deep" or water_depth(trail_point(follower.distance)) == "deep"


## Where a rider sits: on the leader's back, its lower third hidden behind him.
func perch(follower: Node3D) -> Vector3:
	var k := 0
	for f in followers:
		if f == follower:
			break
		if f.riding:
			k += 1
	var card = player.card
	var quad := card.mesh.mesh as QuadMesh if card.mesh != null else null
	var bottom: float = (quad.center_offset.y - quad.size.y / 2.0) if quad != null else 0.0
	var top: float = bottom + card.height * 0.8 + card.mesh.position.y
	var y: float = maxf(0.3, top - follower.card.height * 0.35)
	return Vector3(player.position.x - player.facing * (0.25 + 0.6 * k), y + 0.12 * (k % 2), player.position.z - 0.08 - 0.04 * k)


## Deep water stopped the leader: say who could take them across.
func _at_deep_edge() -> void:
	if _demo and party_has("wade") and not leader_has("wade"):
		switch_leader(member_with("wade"))
		return
	if _water_hint > 0.0:
		return
	_water_hint = 3.5
	water.ripple(player.position + Vector3(player.facing * 0.5, 0, 0), 1.0, 0.6)
	Audio.sfx("splash")
	var wader := member_with("wade")
	if wader != "":
		hud.toast("Too deep! Let %s lead to wade across (Tab / Y)." % EventRunner.robot_name(wader).capitalize())
	else:
		hud.toast("Too deep to cross.")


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
		"wade":
			await _wade_across(node, float(d.get("block", 0.8)))
		"dig":
			await _dig(node, d)
	if d.has("sets_flag"):
		Game.set_flag(str(d.sets_flag))
	set_busy(false)
	var after: Array = _dig_contents(d) if kind == "dig" else []
	after.append_array(EventRunner.resolve(d.get("on_use", [])))
	if not after.is_empty():
		await runner.run(after)


## Howie walks the party through a deep-water actor to its far side.
func _wade_across(node: Node3D, radius: float) -> void:
	var side := signf(player.position.x - node.position.x)
	if side == 0.0:
		side = -player.facing
	var to := Vector3(clampf(node.position.x - side * (radius + 0.6), _bounds[0], _bounds[2]), 0, player.position.z)
	player.scripted = true
	player.face(-side)
	player.card.play("walk")
	Audio.sfx("wade")
	var tween := create_tween()
	tween.tween_property(player, "position", to, 0.0 if test_mode else absf(to.x - player.position.x) / (Player.SPEED * Water.DEEP_SLOW))
	await tween.finished
	player.card.play("idle")
	player.scripted = false


## Whoever can dig goes to the mound and digs it out in three scoops.
func _dig(mound: Node3D, d: Dictionary) -> void:
	var digger: Node3D = player
	if not leader_has("dig"):
		for follower in followers:
			if "dig" in abilities_of(follower.robot_id):
				digger = follower
	var quick := test_mode
	var side := signf(digger.position.x - mound.position.x)
	if side == 0.0:
		side = -1.0
	var spot := Vector3(mound.position.x + side * (float(d.get("block", 0.5)) + 0.55), 0, clampf(mound.position.z + 0.3, _bounds[1], _bounds[3]))
	digger.scripted = true
	digger.card.play("walk")
	var walk := create_tween()
	walk.tween_property(digger, "position", spot, 0.0 if quick else clampf(digger.position.distance_to(spot) / 4.0, 0.15, 0.8))
	await walk.finished
	digger.face(-side)
	# Pick's strip has its own dig (clods flying); others fall back to skill or idle.
	var dig_anim := "dig" if digger.card.has_anim("dig") else ("skill" if digger.card.has_anim("skill") else "idle")
	digger.card.play(dig_anim)
	var base: Vector3 = mound.scale
	for k in 3:
		Audio.sfx("dig")
		water.burst(mound.position + Vector3(0, 0.3, 0.15), "dirt")
		shake(0.12)
		var scoop := create_tween().set_trans(Tween.TRANS_SINE)
		scoop.tween_property(digger.card, "rotation:z", 0.22 * side, 0.0 if quick else 0.1)
		scoop.parallel().tween_property(mound, "scale", base * Vector3(1.0 + 0.1 * (k + 1), 1.0 - 0.26 * (k + 1), 1.0), 0.0 if quick else 0.16)
		scoop.tween_property(digger.card, "rotation:z", 0.0, 0.0 if quick else 0.16)
		await scoop.finished
		if not quick:
			await get_tree().create_timer(0.14).timeout
	var gone := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	gone.tween_property(mound, "scale", base * Vector3(1.4, 0.02, 1.0), 0.0 if quick else 0.22)
	await gone.finished
	Game.set_flag("cleared.%s.%s" % [area_id, d.get("id", "")])
	refresh_conditions()
	mound.scale = base
	for id in _revealed_by:
		if _revealed_by[id] == str(d.get("id", "")):
			_pop_in(id)
	digger.card.play("idle")
	digger.scripted = false
	hud.flash(0.25)


## What a dig hands over, as event commands (so the usual banners show).
func _dig_contents(d: Dictionary) -> Array:
	var cmds: Array = []
	var gives = d.get("gives", null)
	if gives is Array and not gives.is_empty():
		cmds.append({"give": str(gives[0]), "count": int(gives[1]) if gives.size() > 1 else 1})
	elif gives is String and gives != "":
		cmds.append({"give": gives})
	if int(d.get("scrap", 0)) != 0:
		cmds.append({"scrap": int(d.scrap)})
	if cmds.is_empty() and not d.has("on_use") and not d.has("reveals"):
		hud.toast("Nothing down there but mud.")
	return cmds


## Something a dig uncovered pops up out of the ground.
func _pop_in(id: String) -> void:
	var node: Node3D = null
	if actors.has(id):
		node = actors[id].node
	for piece in _pieces:
		if str(piece.data.get("id", "")) == id:
			node = piece.node
	if node == null or not node.visible:
		return
	var full := node.scale
	node.scale = Vector3(full.x, 0.01, full.z)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(node, "scale", full, 0.01 if test_mode else 0.45)


## A heap of dug earth and stones, for dig spots whose art isn't made yet;
## as wide as its blocker (a collapse across a tunnel is a big one).
func _mound(height: float, block: float) -> Node3D:
	var root := Node3D.new()
	var h := height if height > 0.0 else 0.55
	var w := maxf(1.0, block / 0.85)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var ramp := Gradient.new()
	ramp.set_color(0, Color("2e241b"))
	ramp.set_color(1, Color("6b5440"))
	var texture := NoiseTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var earth := StandardMaterial3D.new()
	earth.albedo_texture = texture
	earth.roughness = 1.0
	var heap := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.85
	dome.height = 1.7
	dome.is_hemisphere = true
	dome.radial_segments = 18
	dome.rings = 6
	heap.mesh = dome
	heap.material_override = earth
	heap.scale = Vector3(w, h / 0.85, 0.75 * maxf(1.0, w * 0.6))
	root.add_child(heap)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("77716a")
	stone.roughness = 0.9
	for spot in [[-0.55, 0.35, 0.12], [0.62, 0.2, 0.1], [0.15, 0.5, 0.08], [-0.2, -0.3, 0.09]]:
		var pebble := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = spot[2]
		ball.height = spot[2] * 1.4
		ball.radial_segments = 8
		ball.rings = 4
		pebble.mesh = ball
		pebble.material_override = stone
		pebble.position = Vector3(spot[0] * w, spot[2] * 0.5, spot[1])
		root.add_child(pebble)
	return root


## Mercy's scan: a pulse that reveals hidden actors nearby.
func scan() -> void:
	Audio.sfx("scan")
	hud.flash(0.25)
	var found := 0
	for id in actors:
		if actors[id].hidden and _flat(player.position - actors[id].node.position).length() <= SCAN_RANGE:
			_reveal(id)
			found += 1
	var marked: int = hazards.scan(player.position, SCAN_RANGE)
	if marked > 0:
		hud.toast("Scan: %d mine%s marked. Walk around the flags." % [marked, "" if marked == 1 else "s"])
	else:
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
		var able := need == "" or (leader_has(need) if need == "wade" else party_has(need))
		if not EventRunner.cond(str(exit.get("requires_flag", ""))) or not able:
			var away := signf((_bounds[0] + _bounds[2]) / 2.0 - player.position.x)
			player.position.x += away * 0.8
			if exit.has("locked_event"):
				runner.run(exit.locked_event)
			elif need == "wade":
				_water_hint = 0.0
				_at_deep_edge()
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


## The shop screen (ui-audio's scenes/ui/shop.tscn, which emits `closed`) for
## data/shops.json's `id`. The game pauses under it; the event goes on after.
func open_shop(id: String) -> void:
	shops_opened.append(id)
	var scene: PackedScene = shop_packed
	if scene == null:
		if test_mode:
			return
		if not ResourceLoader.exists(SHOP_SCENE):
			push_warning("Shop %s: %s isn't made yet, skipped" % [id, SHOP_SCENE])
			return
		scene = load(SHOP_SCENE)
	dialogue.close()
	hud.clear_toast()
	var shop: Node = scene.instantiate()
	if "shop_id" in shop:
		shop.shop_id = id
	shop.set_meta("shop_id", id)
	if shop.has_method("setup"):
		shop.setup(id)
	shop.process_mode = Node.PROCESS_MODE_ALWAYS
	# Whatever was playing (an event may have stopped the music) comes back after.
	var music_before := Audio.current_music()
	add_child(shop)
	Audio.music("shop")
	get_tree().paused = true
	if shop.has_signal("closed"):
		await shop.closed
	get_tree().paused = false
	if is_instance_valid(shop):
		shop.queue_free()
	Audio.music(music_before)
	hud.refresh()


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
	# After the first blast, Mercy scans the rest of the minefield.
	if hazards.blasts > 0 and not _demo_used.has("_scan") and party_has("scan"):
		_demo_used["_scan"] = true
		scan()
		return
	if not _target.is_empty() and not _demo_used.has(_target.data.get("id", "")):
		_demo_used[_target.data.get("id", "")] = true
		use_actor(_target)
		return
	if player.position.x < _bounds[2] - 1.5:
		player.auto_input = Vector2(1, sin(Time.get_ticks_msec() / 900.0) * 0.35)


# --- small helpers ------------------------------------------------------------------

## _shown, and not still buried under a dig spot that hasn't been dug.
func _shown_here(entry: Dictionary) -> bool:
	var id := str(entry.get("id", ""))
	if _revealed_by.has(id) and not Game.check("cleared.%s.%s" % [area_id, _revealed_by[id]]):
		return false
	return _shown(entry)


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
