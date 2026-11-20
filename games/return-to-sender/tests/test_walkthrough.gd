extends RefCounted
## QA walkthrough: plays Chapters 1 and 2 in story order, New Game to "To be
## continued", through the real engine.
##
## How it drives the game:
##  - Game.new_game(), Game.goto_area(), Game.end_battle() and Game.load_game()
##    run for real. Their scene changes land on a holder node that stands in as
##    the current scene, so the test runner survives them.
##  - Every area is the real area scene in its test mode (dialogue advances by
##    itself, exits/battles/saves are recorded in `area.requested`). The walker
##    moves Stamp a step per frame with the player's own clamp and push-out, so
##    triggers, exits, locked exits, blockers and field enemies all fire as they
##    would for a player. Actors are used with area.interact() (Interact button).
##  - Battles run the real battle scene in auto mode (Sync forced "good", retried
##    at "perfect" if lost), which pays its own rewards; then Game.end_battle()
##    returns to the area and the parked rest of the event plays.
##  - Between fights the "player" equips parts and installs chips with the
##    battle rules (what the pause menu does).
## Plus static checks on the story data, a save/load round trip in each
## chapter, a game-over-then-load check, and a replay sweep that re-uses every
## actor to catch events that pay out twice.

const BattleScene := preload("res://scenes/battle/battle.tscn")
const Rules := preload("res://scripts/battle/rules.gd")
const Player := preload("res://scripts/world/player.gd")
const SLOT := 97          # a save slot no player uses; deleted afterwards
const TICK := 0.06        # seconds of player movement per frame (about 0.25 m)
const CHIP_PRIORITY := ["chip_gnaw", "chip_first_strike", "chip_counter", "chip_thick_plating",
	"chip_edge_trim", "chip_coolant_loop", "chip_magnet"]

var t
var area: Node = null
var flag_log: Array = []      # flags in the order they were first set
var battles: Array = []       # one line per fight
var visited: Array = []       # area ids in the order entered
var saves := 0
var notes: Array = []         # warnings that aren't failures
var _holder: Node
var _lose_next := ""          # encounter to lose on purpose (game-over test)
var _sweep := false
var _end_level := 0
var _abilities_at_entry := {} # area id -> abilities the party had on first entry


func run(runner) -> void:
	t = runner
	var saved := _snap_game(true)
	_static_checks()

	Game.set_meta("world_test", true)
	if Game.has_meta("world_resume"):
		Game.remove_meta("world_resume")
	Game.flag_changed.connect(_on_flag)
	_holder = Node.new()
	_holder.name = "WalkthroughHolder"
	t.get_tree().root.add_child(_holder)
	t.get_tree().current_scene = _holder

	var done: bool = await _chapter_one()
	if done:
		done = await _chapter_two()
	t.check(done, "walkthrough: Chapters 1-2 completed from New Game to 'To be continued'")
	if done:
		_story_order_checks()
		await _replay_sweep()
		await _new_game_after_game_over()
	_print_summary()

	# Tear down: give the scene back to the test runner, restore Game.
	Game.flag_changed.disconnect(_on_flag)
	var tree: SceneTree = t.get_tree()
	var cur := tree.current_scene
	tree.current_scene = t
	if cur != null and cur != t and is_instance_valid(cur):
		cur.queue_free()
	if is_instance_valid(_holder):
		_holder.queue_free()
	for meta in ["world_test", "world_resume"]:
		if Game.has_meta(meta):
			Game.remove_meta(meta)
	_restore(saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/slot_%d.json" % SLOT))
	await tree.process_frame
	await tree.process_frame


# =====================================================================================
# Chapter 1
# =====================================================================================

func _chapter_one() -> bool:
	# --- New Game: Depot Seven, inside ---------------------------------------------
	var old := _cur_id()
	Game.new_game()
	area = await _wait_new_area(old)
	if area == null:
		return _fail("New Game never loaded the start area")
	await _settle()
	_enter_log()
	t.check(Game.area_id == "depot_interior" and Game.party == ["stamp"], "new game: Stamp alone in depot_interior")
	t.check(Game.check("opening_done"), "ch1.opening ran on New Game")

	t.check(await _try_locked("depot_yard"), "depot_interior: the mail slot won't let Stamp out without the parcel")
	await _use("sorter")
	await _use("calendar")
	await _use("locker")
	t.check(Game.count("oil_can") == 2, "locker gives 2 oil cans")
	await _use("parcel")
	t.check(Game.check("has_parcel"), "parcel taken")
	await _use("shutter")
	if not await _take_exit("depot_yard"):
		return _fail("can't flat-pack out of the depot with the parcel")

	# --- Depot yard ------------------------------------------------------------------
	t.check(Game.check("seen_halo"), "yard: first sight of the Halo")
	await _use("sign")
	await _use("yard_crate")
	t.check(Game.count("spare_cell") >= 1, "yard crate: spare cell")
	t.check(await _try_locked("ashfall_road"), "yard: road east locked before meeting Howie / the tutorial")
	await _use("howie")
	if not ("howie" in Game.party and Game.check("howie_joined")):
		return _fail("Howie didn't join")
	await _go(12, 0)   # the rat ambush trigger
	t.check(Game.check("tutorial_done") and Game.check("trig.depot_yard.rat_ambush"), "tutorial fight ran and finished")
	await _use("yard_box")
	if not await _take_exit("ashfall_road"):
		return _fail("yard -> ashfall_road")

	# --- Ashfall Road: meet Grader, try the creek first --------------------------------
	await _use("road_box")
	await _go(5, 0)   # walk on down the road through the first-look trigger
	t.check(Game.check("trig.ashfall_road.road_first"), "road: first-look trigger fired")
	await _use("old_car")
	await _clear_enemies(["road_rats"])
	await _use("grader")
	t.check(Game.check("met_grader"), "met Grader")
	await _clear_enemies(["road_drone"])
	await _use("road_crate")
	if not await _take_exit("rust_creek"):
		return _fail("road -> rust_creek")
	t.check(not Game.check("bridge_paved"), "creek: bridge still out before Grader moves")
	t.check(await _try_locked("relay_base"), "creek: bridge exit locked before Grader")
	if not await _take_exit("ashfall_road"):
		return _fail("creek -> road (back)")
	if not await _take_exit("titan_field"):
		return _fail("road -> titan_field")

	# --- Titan Field: smash through to the marker ---------------------------------------
	await _clear_enemies(["field_rustler"])
	await _use("titan")
	t.check(Game.check("titan_core_noted"), "titan: core noted")
	t.check(not area.actors.cache.active, "titan_field: hidden cache stays hidden without Mercy")
	var r := await _go(36, 0)
	t.check(r == "blocked", "BUG CHECK: titan_field rubble (block 3.0 at z=0) must stop Stamp before Howie smashes it; walking at the marker slides round its back edge (got %s)" % r)
	t.check(Game.check("trig.titan_field.rubble_hint"), "rubble hint trigger fired")
	await _clear_enemies(["field_ticks"])
	t.check(area.party_has("smash"), "party can Smash when the rubble needs it")
	await _use("field_rubble")
	t.check(Game.check("cleared.titan_field.field_rubble"), "rubble smashed")
	await _use("marker")
	t.check(Game.check("has_marker") and Game.check("marker_found"), "marker carried")
	await _use("field_crate")
	t.check(Game.count("reinforced_chassis") + _equipped("reinforced_chassis") == 1, "field crate: reinforced chassis")
	if not await _take_exit("ashfall_road"):
		return _fail("titan_field -> road")

	# --- Grader moves on, the bridge gets paved ------------------------------------------
	await _use("grader")
	t.check(Game.check("grader_moving") and not Game.check("has_marker"), "Grader took the marker and rolled on")
	t.check(Game.count("magnet_hand") + _equipped("magnet_hand") >= 1, "Grader left the magnet hand")
	if not await _take_exit("rust_creek"):
		return _fail("road -> rust_creek (2)")
	t.check(Game.check("bridge_paved"), "creek: Grader paved the bridge on entry")
	await _clear_enemies(["creek_rustlers", "creek_drones"])
	await _use("creek_crate")
	await _use("grader_bridge")
	# Mid-chapter save and load at the creek post box.
	await _save_load_roundtrip("creek_box", "mid-Chapter 1 (rust_creek)")
	if not await _take_exit("relay_base"):
		return _fail("creek -> relay_base")

	# --- Relay Nine, base -------------------------------------------------------------------
	t.check(Game.check("met_signal"), "relay base: Signal's broadcast on entry")
	await _use("relay_box")
	await _clear_enemies(["base_drones"])
	await _use("signal_base")
	t.check(await _try_locked("relay_top"), "relay base: lift locked before the generator")
	await _use("generator")
	t.check(Game.check("tower_power"), "generator started (and the turret fight resolved)")
	t.check(_fought("turret_post"), "turret_post fought after the generator")
	await _clear_enemies(["base_rustlers"])
	var gate := await _go(36.7, 0.2)
	t.check(gate == "blocked", "BUG CHECK: relay_base compound gate (flat-pack) must stop Stamp walking round it (got %s)" % gate)
	if gate != "blocked":
		area.player.position = Vector3(28.5, 0, 0)   # undo the probe: back to the near side
	await _use("compound_gate")   # flat-pack through the gate
	t.check(area.player.position.x > 33.0, "flat-packed through the compound gate (x=%.1f)" % area.player.position.x)
	await _use("compound_crate")
	t.check(Game.count("patch_kit") >= 1, "compound crate: patch kit")
	await _use("compound_gate")   # and back
	t.check(area.player.position.x < 33.0, "flat-packed back out of the compound")
	if not await _take_exit("relay_top"):
		return _fail("relay_base -> relay_top")

	# --- Relay top: the Reclaimer ------------------------------------------------------------
	await _use("top_box")         # saves here, before the fight
	# Lose the boss once: game over, then load the save made at top_box.
	_lose_next = "reclaimer_boss"
	var lost := await _walk(Vector2(9, 0))
	t.check(lost == "battle" and _fought("reclaimer_boss"), "relay top: the Reclaimer ambush fires (got %s)" % lost)
	t.check(not Game.check("reclaimer_beaten"),
		"BUG CHECK: after a game over to the Reclaimer, loading a save must not play the boss's aftermath (reclaimer_beaten set without a fight)")
	if Game.check("reclaimer_beaten"):
		notes.append("stale world_resume after game over: loading the top_box save set reclaimer_beaten with no fight")
		# Load again: the stale resume was consumed, so this load is clean.
		var before := _cur_id()
		Game.load_game(SLOT)
		area = await _wait_new_area(before)
		await _settle()
	t.check(not Game.check("reclaimer_beaten") and not Game.check("trig.relay_top.reclaimer"), "a clean load puts the Reclaimer back")
	await _go(9, 0)
	await _settle()
	if not Game.check("reclaimer_beaten"):
		return _fail("Reclaimer fight didn't finish")
	t.check(_fought("reclaimer_boss"), "Reclaimer fought")
	await _use("signal_top")
	t.check(Game.check("halo_ping"), "Signal pinged Halo-3 (Chapter One complete)")
	t.check(area.runner.history.has("title"), "Chapter One complete card shown")
	if not await _take_exit("suburb_gate"):
		return _fail("relay_top -> suburb_gate")
	return true


# =====================================================================================
# Chapter 2
# =====================================================================================

func _chapter_two() -> bool:
	# --- Suburb gate: Lollipop ---------------------------------------------------------
	t.check(Game.check("ch2_started"), "Chapter Two card on entering the suburb")
	await _use("welcome")
	await _use("gate_box")
	await _use("gate_crate")
	t.check(await _try_locked("maple_lane"), "suburb gate: Lollipop stops the crossing")
	area.dialogue.auto_choice = 1   # argue first; her follow-up has only the promise
	await _use("lollipop")
	area.dialogue.auto_choice = 0
	t.check(Game.check("lollipop_ok"), "promise to check the school (via the argue branch)")
	if not await _take_exit("maple_lane"):
		return _fail("gate -> maple_lane")

	# --- Maple Lane, then the school ----------------------------------------------------
	await _use("lane_box")
	await _use("mailbox_a")
	await _use("turf")
	t.check(Game.check("met_turf"), "met Turf")
	await _clear_enemies(["lane_mowers"])
	await _use("notice")
	await _clear_enemies(["lane_sprinkler"])
	await _use("mailbox_b")
	t.check(not area.actors.garden_gnome.active, "maple_lane: hidden gnome stays hidden without Mercy")
	if not await _take_exit("hollow_school"):
		return _fail("lane -> hollow_school")
	t.check(Game.check("school_seen"), "school: on_enter ran")
	await _clear_enemies(["school_mowers", "school_watch"])
	await _use("swings")
	await _use("clock")
	var r := await _go(36, -0.4)
	t.check(r == "blocked", "BUG CHECK: hollow_school office rubble must stop Stamp before the smash; walking at the office slides round it (got %s)" % r)
	await _use("office_rubble")
	t.check(Game.check("cleared.hollow_school.office_rubble"), "school rubble smashed")
	await _use("attendance")
	t.check(Game.check("has_attendance"), "attendance sheet found")
	if not await _take_exit("maple_lane"):
		return _fail("school -> lane")
	if not await _take_exit("suburb_gate"):
		return _fail("lane -> gate (to Lollipop)")
	await _use("lollipop")
	t.check(Game.check("lollipop_rest") and Game.count("chip_counter") == 1,
		"Lollipop lowers her sign and gives the Counter chip")
	if not await _take_exit("maple_lane"):
		return _fail("gate -> lane (2)")
	await _clear_enemies(["lane_watch"])
	await _save_load_roundtrip("lane_box", "mid-Chapter 2 (maple_lane)")
	if not await _take_exit("community_center"):
		return _fail("lane -> community_center")

	# --- Community centre: Mercy ------------------------------------------------------------
	await _use("clinic_box")
	await _use("patient")
	t.check(await _try_locked("cul_de_sac"), "community centre: road east locked before Mercy joins")
	await _use("mercy")
	if not ("mercy" in Game.party and Game.check("mercy_joined")):
		return _fail("Mercy didn't join")
	t.check(_fought("watch_squad"), "watch_squad fought for the clinic")
	await _use("clinic_crate")
	if not await _take_exit("cul_de_sac"):
		return _fail("center -> cul_de_sac")

	# --- The close: find the hedge gap ------------------------------------------------------
	t.check(Game.check("close_seen"), "cul-de-sac on_enter ran")
	await _use("close_crate")
	await _clear_enemies(["close_squad", "close_sprinkler"])
	await _use("fountain")
	await _use("close_box")
	t.check(await _try_locked("hoa_clubhouse"), "cul-de-sac: hedge exit locked until the gap is found")
	t.check(Game.check("found.cul_de_sac.hedge_gap"), "Mercy revealed the hedge gap by walking close")
	t.check(area.party_has("scan"), "party has Scan when the hedge needs it")
	await _use("hedge_gap")
	t.check(Game.check("hedge_found"), "hedge gap opened")
	if not await _take_exit("hoa_clubhouse"):
		return _fail("cul_de_sac -> hoa_clubhouse")

	# --- The clubhouse: Chairman Prim ----------------------------------------------------------
	await _use("club_box")
	t.check(not area.actors.mall_road.active and not area.actors.ledger.active, "clubhouse: ledger and road appear only after Prim")
	await _use("prim")
	if not Game.check("prim_beaten"):
		return _fail("Prim wasn't beaten")
	t.check(_fought("prim_boss"), "Prim fought")
	await _use("mall_road")
	t.check(not Game.check("ledger_read"), "the road waits for the ledger")
	var saves_before := saves
	await _use("ledger")
	t.check(Game.check("ledger_read") and saves > saves_before, "ledger read, save prompt offered")
	area.runner.history.clear()
	await _use("mall_road")
	t.check(area.runner.history.has("title"), "'To be continued' card: end of Chapter 2")
	_end_level = Rules.level()
	return area.runner.history.has("title")


# =====================================================================================
# Driving the area
# =====================================================================================

func _cur_id() -> int:
	var cur: Node = t.get_tree().current_scene
	return cur.get_instance_id() if cur != null else 0


## Waits for a new area scene (not `old`) to be current and loaded.
func _wait_new_area(old: int) -> Node:
	for i in 900:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != old and "is_loaded" in cur and cur.is_loaded:
			return cur
	t.check(false, "softlock: no area loaded after a scene change (area_id=%s)" % Game.area_id)
	return null


func _idle() -> bool:
	return area.is_loaded and not area.busy and not area.runner.is_running() and area.requested.is_empty()


## Runs the world until the player has control again, playing out every battle,
## save prompt and area change the events ask for. Returns what happened.
func _settle() -> Dictionary:
	var happened := {"battles": 0, "goto": false}
	for i in 6000:
		if area == null or not is_instance_valid(area):
			return happened
		var req: Dictionary = area.requested
		if req.has("save"):
			area.requested = {}
			saves += 1
			t.check(Game.save_game(SLOT), "save prompt in %s writes a save" % Game.area_id)
		elif req.has("battle"):
			area.requested = {}
			happened.battles += 1
			await _fight(str(req.battle), req.get("opts", {}))
			continue
		elif req.has("goto"):
			area.requested = {}
			happened.goto = true
			var to := str(req.goto)
			var entry := str(req.get("entry", ""))
			t.check(not DB.area(to).is_empty(), "goto target %s exists" % to)
			t.check(entry == "" or DB.area(to).get("entries", {}).has(entry), "entry %s exists in %s" % [entry, to])
			var old := area.get_instance_id()
			Game.goto_area(to, entry)
			area = await _wait_new_area(old)
			_enter_log()
			continue
		elif _idle():
			return happened
		await t.get_tree().process_frame
	t.check(false, "softlock: %s stayed busy with nothing to do (busy=%s running=%s)" % [Game.area_id, area.busy, area.runner.is_running()])
	return happened


func _enter_log() -> void:
	if area == null:
		return
	visited.append(Game.area_id)
	if not _abilities_at_entry.has(Game.area_id):
		var have := []
		for ab in ["flatpack", "smash", "scan"]:
			if area.party_has(ab):
				have.append(ab)
		_abilities_at_entry[Game.area_id] = have


## Steps Stamp toward [x, z]. "arrived", "blocked", "left" (another area),
## "event" (something ran and finished), "battle".
func _walk(to: Vector2, tol := 0.3) -> String:
	var start_area := Game.area_id
	var best := INF
	var stall := 0
	for i in 2500:
		if area == null:
			return "left"
		if not _idle():
			var what := await _settle()
			if Game.area_id != start_area:
				return "left"
			return "battle" if what.battles > 0 else "event"
		var p: Vector3 = area.player.position
		var d := Vector2(to.x - p.x, to.y - p.z)
		if d.length() <= tol:
			return "arrived"
		# One tick of the player's own movement (clamp to bounds, push out of blockers).
		var stick := d / (Player.SPEED * TICK)
		if stick.length() > 1.0:
			stick = stick.normalized()
		if stick.length() < 0.12:
			stick = stick.normalized() * 0.12
		area.player.auto_input = stick
		area.player._physics_process(TICK)
		area.player.auto_input = Vector2.ZERO
		await t.get_tree().process_frame
		if area == null or not is_instance_valid(area):
			return "left"
		var nd := Vector2(to.x - area.player.position.x, to.y - area.player.position.z).length()
		if nd < best - 0.01:
			best = nd
			stall = 0
		else:
			stall += 1
			if stall > 40:
				return "blocked"
	return "timeout"


## Walks to a spot, carrying on through triggers and fights on the way.
func _go(x: float, z: float, tol := 0.3) -> String:
	var r := ""
	for k in 8:
		r = await _walk(Vector2(x, z), tol)
		if r != "event" and r != "battle":
			return r
	return r


func _exit_to(to: String) -> Dictionary:
	for exit in area.data.get("exits", []):
		if str(exit.get("to", "")) == to and area._shown(exit):
			return exit
	return {}


## Walks into the exit to `to`; true if the party ended up there.
func _take_exit(to: String) -> bool:
	var from := Game.area_id
	var exit := _exit_to(to)
	if exit.is_empty():
		t.check(false, "%s has a visible exit to %s" % [from, to])
		return false
	var need := str(exit.get("requires", ""))
	if need != "":
		t.check(area.party_has(need), "%s -> %s needs %s and the party has it" % [from, to, need])
	for k in 5:
		var r := await _walk(Vector2(float(exit.pos[0]), float(exit.pos[1])), 0.05)
		if Game.area_id == to:
			t.check(DB.area(to).get("entries", {}).has(str(exit.get("entry", ""))), "exit %s -> %s lands on a real entry" % [from, to])
			return true
		if r == "arrived" or r == "blocked" or r == "timeout":
			break
	t.check(false, "couldn't walk from %s through the exit to %s" % [from, to])
	return false


## Walks into an exit that should still be shut; true if it pushed back with its locked event.
func _try_locked(to: String) -> bool:
	var from := Game.area_id
	var exit := _exit_to(to)
	if exit.is_empty():
		return false
	var said: int = area.runner.history.size()
	var r := ""
	for k in 4:
		r = await _walk(Vector2(float(exit.pos[0]), float(exit.pos[1])), 0.05)
		if r != "battle":
			break
	var ok: bool = Game.area_id == from and r == "event" and area.runner.history.size() > said
	if ok:
		# Step back off the exit so the next walk doesn't bump it again.
		var p: Vector3 = area.player.position
		var away := signf((area._bounds[0] + area._bounds[2]) / 2.0 - p.x)
		await _walk(Vector2(p.x + away * 1.0, 0.0), 0.2)
	return ok


## Walks up to an actor and presses Interact on it.
func _use(id: String) -> bool:
	for attempt in 4:
		var actor: Dictionary = area.actors.get(id, {})
		if actor.is_empty() or not actor.active:
			t.check(false, "%s: actor '%s' is there to use (active=%s)" % [Game.area_id, id, actor.get("active", "missing")])
			return false
		var d: Dictionary = actor.data
		var reach := float(d.get("radius", maxf(1.8, float(d.get("block", 0.0)) + 0.9)))
		var stand := maxf(float(d.get("block", 0.0)) + 0.2, reach * 0.75)
		var pos: Vector3 = actor.node.position
		var spot := Vector2(pos.x, pos.z + stand)
		if spot.y > float(area._bounds[3]):
			var side := signf(area.player.position.x - pos.x)
			spot = Vector2(pos.x + stand * (side if side != 0.0 else -1.0), pos.z)
		var r := await _go(spot.x, spot.y, 0.15)
		if r == "left":
			return false
		await t.get_tree().process_frame
		# A field enemy this close would take the Interact press: fight it first.
		var foe: Node3D = null
		for e in area.enemies:
			if is_instance_valid(e) and e.visible and Vector2(e.position.x - area.player.position.x, e.position.z - area.player.position.z).length() < 1.7:
				foe = e
		if foe != null:
			await _walk(Vector2(foe.position.x, foe.position.z), 0.1)
			continue
		if area._target.is_empty() or str(area._target.data.get("id", "")) != id:
			continue
		await area.interact()
		await _settle()
		return true
	t.check(false, "%s: couldn't reach and use '%s'" % [Game.area_id, id])
	return false


## Fights the named field enemies of this area by walking into them.
func _clear_enemies(ids: Array) -> void:
	for id in ids:
		var flag := "defeated.%s.%s" % [Game.area_id, id]
		for attempt in 6:
			if Game.check(flag):
				break
			var enemy: Node3D = null
			for e in area.enemies:
				if is_instance_valid(e) and str(e.data.get("id", "")) == id:
					enemy = e
			if enemy == null:
				break
			await _walk(Vector2(enemy.position.x, enemy.position.z), 0.1)
		t.check(Game.check(flag), "field enemy %s beaten and stays gone" % flag)


# =====================================================================================
# Battles
# =====================================================================================

func _fight(encounter: String, opts: Dictionary) -> void:
	var enc: Dictionary = DB.encounters.get(encounter, {})
	t.check(not enc.is_empty(), "encounter %s exists" % encounter)
	for e in enc.get("enemies", []):
		t.check(DB.enemies.has(e), "%s: enemy %s exists" % [encounter, e])
	if _sweep:
		t.check(false, "replay: %s in %s starts a battle (%s) again" % [_sweep_actor, Game.area_id, encounter])
	_kit_up()
	Game.battle_request = opts.duplicate()
	Game.battle_request["encounter"] = encounter
	Game.last_battle = {}

	if encounter == _lose_next:
		_lose_next = ""
		await _game_over_and_load(encounter)
		return

	var odds := _odds(encounter)
	t.check(odds.win_rounds <= odds.lose_rounds,
		"%s at level %d looks winnable on paper (party kills in ~%d rounds, enemies in ~%.1f)" % [encounter, Rules.level(), odds.win_rounds, odds.lose_rounds])
	var snap := _snap_game(false)
	seed(hash(encounter) + battles.size())
	var how := "good"
	var result: Dictionary = await _run_battle("good")
	if str(result.get("outcome", "")) != "win":
		_restore(snap)
		how = "perfect"
		result = await _run_battle("perfect")
		notes.append("%s (lv %d) lost by the auto party at Good timing; won only with Perfect" % [encounter, Rules.level()])
	if str(result.get("outcome", "")) != "win":
		t.check(false, "%s can't be won by the party at level %d even with perfect timing (outcome %s)" % [encounter, Rules.level(), result.get("outcome", "?")])
		_restore(snap)
		var xp := 0
		var scrap := 0
		for e in enc.get("enemies", []):
			xp += int(DB.enemies.get(e, {}).get("xp", 0))
			scrap += int(DB.enemies.get(e, {}).get("scrap", 0))
		Game.add_scrap(scrap)
		Rules.add_xp(xp)
		Rules.heal_all()
		result = {"outcome": "win", "rewards": {"xp": xp, "scrap": scrap}}
		how = "forced"
	var hp := []
	for id in Game.party:
		hp.append("%s %d/%d" % [id, Rules.current_hp(id), Rules.max_integrity(id)])
	battles.append("%-18s %-15s lv%d %-7s xp+%s  %s" % [encounter, Game.area_id, Rules.level(), how,
		str(result.get("rewards", {}).get("xp", 0)), ", ".join(PackedStringArray(hp))])
	var old := area.get_instance_id()
	Game.end_battle(result)
	area = await _wait_new_area(old)


func _run_battle(sync: String) -> Dictionary:
	var battle = BattleScene.instantiate()
	battle.fast = true
	battle.auto = true
	battle.forced_sync = sync
	var box := {"result": {}}
	battle.finish_hook = func(r): box.result = r
	t.add_child(battle)
	for i in 12000:
		await t.get_tree().process_frame
		if not box.result.is_empty():
			break
	battle.queue_free()
	await t.get_tree().process_frame
	return box.result


## Rough odds from rules stats: rounds for the two front robots to deal the
## enemies' total Integrity (Good hits), against rounds for the enemies to wear
## down the whole party (Good guards, every enemy alive the whole fight).
func _odds(encounter: String) -> Dictionary:
	var front := []
	for id in Game.party:
		if front.size() < 2:
			front.append(id)
	var foes: Array = DB.encounters.get(encounter, {}).get("enemies", [])
	var foe_hp := 0.0
	var foe_plating := 0.0
	for e in foes:
		var d: Dictionary = DB.enemies.get(e, {})
		foe_hp += float(d.get("integrity", 5)) + float(d.get("phase2", {}).get("integrity", 0))
		foe_plating += float(d.get("plating", 0))
	foe_plating /= maxf(1.0, foes.size())
	var our_plating := 0.0
	for id in front:
		our_plating += Rules.stat(id, "plating")
	our_plating /= maxf(1.0, front.size())
	var dealt := 0.0
	for id in front:
		dealt += Rules.damage(Rules.stat(id, "power"), roundi(foe_plating), "good")
	var taken := 0.0
	for e in foes:
		taken += Rules.guarded(Rules.damage(int(DB.enemies.get(e, {}).get("power", 1)), roundi(our_plating), "good"), "good")
	var our_hp := 0.0
	for id in Game.party:
		our_hp += Rules.max_integrity(id)
	return {"win_rounds": int(ceil(foe_hp / maxf(dealt, 0.1))), "lose_rounds": our_hp / maxf(taken, 0.5)}


## What a player does in the pause menu between fights: fit parts, install chips.
func _kit_up() -> void:
	Rules.ensure_full()
	var fits := {"reinforced_chassis": ["stamp", "chassis"], "magnet_hand": ["stamp", "tool"]}
	for part in fits:
		var who: String = fits[part][0]
		if Game.count(part) > 0 and who in Game.party and not Game.robots[who].get("parts", {}).has(fits[part][1]):
			t.check(Rules.equip(who, fits[part][1], part), "equip %s on %s" % [part, who])
	for chip in CHIP_PRIORITY:
		if Rules.can_install(chip):
			Rules.install_chip(chip)


func _equipped(part: String) -> int:
	var n := 0
	for id in Game.robots:
		if part in Game.robots[id].get("parts", {}).values():
			n += 1
	return n


func _fought(encounter: String) -> bool:
	for line in battles:
		if str(line).begins_with(encounter + " "):
			return true
	return false


## Loses `encounter` (an event battle with lose "gameover"), lands on the
## title, then loads the last save like Continue does.
func _game_over_and_load(encounter: String) -> void:
	var old := area.get_instance_id()
	Game.end_battle({"outcome": "lose", "rewards": {}})
	var title_up := false
	for i in 300:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != old and cur.scene_file_path == Game.TITLE_SCENE:
			title_up = true
			break
	t.check(title_up, "losing %s goes to the title (game over)" % encounter)
	t.check(not Game.has_meta("world_resume"),
		"BUG CHECK: game over to %s should drop the parked rest of the event (Game meta world_resume still set)" % encounter)
	battles.append("%-18s %-15s lv%d %-7s (deliberate game over)" % [encounter, Game.area_id, Rules.level(), "lose"])
	var before := _cur_id()
	t.check(Game.load_game(SLOT), "load the save after the game over")
	area = await _wait_new_area(before)


# =====================================================================================
# Save and load
# =====================================================================================

## Files a route report at `box` (heal + save), scrambles memory, loads the
## slot for real and checks everything came back.
func _save_load_roundtrip(box: String, label: String) -> void:
	var saves_before := saves
	await _use(box)
	t.check(saves == saves_before + 1, "%s: the post box saved" % label)
	var want := _snap_game(true)
	Game.flags = {}
	Game.items = {}
	Game.scrap = 0
	Game.party = ["stamp"]
	Game.progress = {"level": 1, "xp": 0}
	var before := _cur_id()
	t.check(Game.load_game(SLOT), "%s: load_game succeeds" % label)
	area = await _wait_new_area(before)
	await _settle()
	t.check(Game.area_id == want.area_id, "%s: load returns to %s" % [label, want.area_id])
	t.check(JSON.stringify(Game.party) == JSON.stringify(want.party), "%s: party restored" % label)
	t.check(Game.flags.keys().size() == want.flags.keys().size() and Game.flags.keys().all(func(k): return want.flags.has(k)), "%s: every story flag restored" % label)
	var items_ok := true
	for id in want.items:
		items_ok = items_ok and Game.count(id) == int(want.items[id])
	t.check(items_ok and Game.items.size() == want.items.size(), "%s: inventory restored" % label)
	t.check(Game.scrap == int(want.scrap) and Rules.level() == int(want.progress.level), "%s: scrap and level restored" % label)
	t.check(JSON.stringify(Game.chips_installed) == JSON.stringify(want.chips_installed), "%s: installed chips restored" % label)
	var pos := Vector2(area.player.position.x, area.player.position.z)
	t.check(pos.distance_to(want.player_pos) < 0.3, "%s: player back where they saved (%s vs %s)" % [label, pos, want.player_pos])
	for id in Game.party:
		t.check(Rules.current_hp(id) == Rules.max_integrity(id), "%s: %s saved at full repair" % [label, id])


func _snap_game(full: bool) -> Dictionary:
	var s := {"party": Game.party.duplicate(true), "robots": Game.robots.duplicate(true),
		"progress": Game.progress.duplicate(true), "charge": Game.charge, "items": Game.items.duplicate(true),
		"chips_installed": Game.chips_installed.duplicate(true), "scrap": Game.scrap}
	if full:
		s.merge({"flags": Game.flags.duplicate(true), "area_id": Game.area_id, "player_pos": Game.player_pos,
			"playtime": Game.playtime, "pending_entry": Game.pending_entry, "pending_event": Game.pending_event,
			"battle_request": Game.battle_request.duplicate(true), "last_battle": Game.last_battle.duplicate(true)})
	return s


func _restore(s: Dictionary) -> void:
	for key in s:
		Game.set(key, s[key])


# =====================================================================================
# After the story: order checks, replay sweep, new game after a game over
# =====================================================================================

func _on_flag(flag: String) -> void:
	if Game.flags.has(flag) and not flag in flag_log:
		flag_log.append(flag)


## Every flag a story exit or actor waits on was set during the walkthrough;
## every ability an area asks for was in the party by the time it mattered.
func _story_order_checks() -> void:
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		for exit in a.get("exits", []):
			var need := str(exit.get("requires_flag", ""))
			if need != "" and not need.begins_with("!") and not need.begins_with("item:"):
				t.check(need in flag_log, "%s exit to %s: flag '%s' gets set in story order" % [id, exit.get("to", ""), need])
		for actor in a.get("actors", []) + a.get("pieces", []):
			var need := str(actor.get("if_flag", ""))
			if need != "" and not need.begins_with("!") and not need.begins_with("item:"):
				t.check(need in flag_log, "%s actor %s: if_flag '%s' gets set in story order" % [id, actor.get("id", "?"), need])
		for thing in a.get("exits", []) + a.get("actors", []) + a.get("pieces", []):
			var req := str(thing.get("requires", ""))
			if req != "" and _abilities_at_entry.has(id) and not req in _abilities_at_entry[id]:
				notes.append("%s: '%s' needs %s, which the party lacks on first visit (optional/backtrack)" % [id, thing.get("id", thing.get("to", "?")), req])
		for actor in a.get("actors", []):
			if actor.get("hidden", false) and _abilities_at_entry.has(id) and not "scan" in _abilities_at_entry[id]:
				notes.append("%s: hidden '%s' needs Mercy, who joins later (backtrack)" % [id, actor.get("id", "?")])
	t.check(flag_log.find("howie_joined") < flag_log.find("cleared.titan_field.field_rubble"), "Howie joins before the first smash")
	t.check(flag_log.find("mercy_joined") < flag_log.find("found.cul_de_sac.hedge_gap"), "Mercy joins before the hedge needs a scan")
	t.check(flag_log.find("halo_ping") < flag_log.find("ch2_started"), "Chapter 1 ends before Chapter 2 starts")


var _sweep_actor := ""

## Goes back through every story area with the full end-of-Chapter-2 party and
## uses every actor twice: the second use must not pay out or fight again.
func _replay_sweep() -> void:
	_sweep = true
	for id in _story_areas():
		var old := _cur_id()
		var entries: Dictionary = DB.area(id).get("entries", {})
		Game.goto_area(id, str(entries.keys()[0]))
		area = await _wait_new_area(old)
		if area == null:
			continue
		var before := _wealth()
		await _settle()
		t.check(_wealth() == before, "replay: re-entering %s pays nothing (on_enter/triggers)" % id)
		for e in area.enemies:
			t.check(not Game.check("defeated.%s.%s" % [id, e.data.get("id", "")]), "replay: beaten enemy %s stays gone" % e.data.get("id", ""))
		# Hidden things: stand by each and scan.
		for aid in area.actors:
			if area.actors[aid].hidden:
				area.player.position = area.actors[aid].node.position + Vector3(0, 0, 1.0)
				area.scan()
				t.check(area.actors[aid].active, "replay: Mercy's scan finds %s in %s" % [aid, id])
		for aid in area.actors.keys():
			var actor: Dictionary = area.actors[aid]
			if not actor.active or not actor.data.has("event"):
				continue
			_sweep_actor = aid
			await _sweep_use(actor)
			var first := _wealth()
			if not actor.active:
				continue
			await _sweep_use(actor)
			t.check(_wealth() == first, "replay: using %s in %s again pays out again (%s -> %s)" % [aid, id, first, _wealth()])
	_sweep = false
	_sweep_actor = ""


func _sweep_use(actor: Dictionary) -> void:
	area.player.position = actor.node.position + Vector3(0, 0, 0.5)
	await area.use_actor(actor)
	await _settle()


func _wealth() -> String:
	var keys := Game.items.keys()
	keys.sort()
	var parts := []
	for k in keys:
		parts.append("%s=%d" % [k, int(Game.items[k])])
	return "scrap=%d party=%s %s" % [Game.scrap, ",".join(PackedStringArray(Game.party)), " ".join(PackedStringArray(parts))]


## Lose to Prim (game over), then start a New Game from the title: the new game
## must not play Prim's aftermath.
func _new_game_after_game_over() -> void:
	var old := _cur_id()
	Game.goto_area("hoa_clubhouse", "from_close")
	area = await _wait_new_area(old)
	await _settle()
	Game.clear_flag("prim_beaten")   # stage the fight again
	Game.clear_flag("ledger_read")
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	area.player.position = area.actors.prim.node.position + Vector3(0, 0, 1.5)
	await t.get_tree().process_frame
	area.runner.run(area.actors.prim.data.event)
	for i in 600:
		await t.get_tree().process_frame
		if area.requested.has("battle"):
			break
	if not area.requested.has("battle"):
		t.check(false, "prim event asks for its battle")
		return
	Game.battle_request = {"encounter": "prim_boss", "lose": "gameover"}
	var before := area.get_instance_id()
	Game.end_battle({"outcome": "lose", "rewards": {}})
	for i in 300:
		await t.get_tree().process_frame
		var cur: Node = t.get_tree().current_scene
		if cur != null and cur.get_instance_id() != before and cur.scene_file_path == Game.TITLE_SCENE:
			break
	var title := _cur_id()
	Game.new_game()
	area = await _wait_new_area(title)
	if area == null:
		return
	await _settle()
	t.check(Game.area_id == "depot_interior" and not Game.check("prim_beaten"),
		"BUG CHECK: New Game after a game over to Prim must not play Prim's aftermath (prim_beaten=%s in a fresh game)" % Game.check("prim_beaten"))
	if Game.check("prim_beaten"):
		notes.append("stale world_resume: New Game after losing to Prim sets prim_beaten in the fresh save")


# =====================================================================================
# Static checks on the story data
# =====================================================================================

func _story_areas() -> Array:
	var ids := []
	for id in DB.area_ids():
		var chapter := int(DB.area(id).get("chapter", 0))
		if not str(id).begins_with("dev_") and chapter >= 1 and chapter <= 2:
			ids.append(id)
	ids.sort()
	return ids


## Flattens an event (id or inline) into every command it can run.
func _flatten(event, out: Array, seen: Dictionary, refs: Array) -> void:
	var cmds: Array = []
	if event is String:
		if event == "" or seen.has(event):
			return
		seen[event] = true
		refs.append(event)
		cmds = DB.event(event)
	elif event is Array:
		cmds = event
	for c in cmds:
		if not c is Dictionary:
			continue
		out.append(c)
		if c.has("if"):
			_flatten(c.get("then", []), out, seen, refs)
			_flatten(c.get("else", []), out, seen, refs)
		if c.has("choice"):
			for option in c.choice:
				if option is Array and option.size() > 1:
					_flatten(option[1], out, seen, refs)


func _static_checks() -> void:
	var set_flags := {}
	var used_flags := {}   # flag -> where
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		for e in a.get("enemies", []):
			set_flags["defeated.%s.%s" % [id, e.get("id", "")]] = true
			var enc: Dictionary = DB.encounters.get(str(e.get("encounter", "")), {})
			t.check(not enc.is_empty(), "%s enemy %s: encounter %s exists" % [id, e.get("id", ""), e.get("encounter", "")])
		for trig in a.get("triggers", []):
			set_flags["trig.%s.%s" % [id, trig.get("id", "")]] = true
		for thing in a.get("actors", []) + a.get("pieces", []):
			if str(thing.get("requires", "")) == "smash":
				set_flags["cleared.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.get("hidden", false):
				set_flags["found.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.has("sets_flag"):
				set_flags[str(thing.sets_flag)] = true
		for thing in a.get("actors", []) + a.get("pieces", []) + a.get("exits", []) + a.get("enemies", []) + a.get("triggers", []):
			for key in ["if_flag", "unless_flag", "requires_flag"]:
				if thing.has(key):
					used_flags[str(thing[key]).trim_prefix("!")] = "%s %s" % [id, key]
		for exit in a.get("exits", []):
			var to: Dictionary = DB.area(str(exit.get("to", "")))
			t.check(not to.is_empty() and to.get("entries", {}).has(str(exit.get("entry", ""))),
				"%s exit -> %s:%s exists" % [id, exit.get("to", ""), exit.get("entry", "")])

	# Every event the story areas can run, with the actor ids of its area.
	for id in _story_areas():
		var a: Dictionary = DB.area(id)
		var actor_ids := {"player": true, "stamp": true, "howie": true, "mercy": true}
		for thing in a.get("actors", []) + a.get("pieces", []):
			if thing.has("id"):
				actor_ids[str(thing.id)] = true
		var roots := []
		for thing in a.get("actors", []) + a.get("pieces", []):
			roots.append(thing.get("event", ""))
			roots.append(thing.get("on_use", ""))
		for thing in a.get("triggers", []):
			roots.append(thing.get("event", ""))
		for exit in a.get("exits", []):
			roots.append(exit.get("locked_event", ""))
		roots.append(a.get("on_enter", ""))
		for root in roots:
			if root is String and root != "":
				t.check(not DB.event(root).is_empty(), "%s: event %s exists" % [id, root])
			var cmds := []
			var refs := []
			_flatten(root, cmds, {}, refs)
			for ref in refs:
				t.check(not DB.event(ref).is_empty(), "%s: event %s (from a choice) exists" % [id, ref])
			for c in cmds:
				_check_command(c, id, actor_ids, set_flags, used_flags)

	# Events nobody can run are fine, but their flags still count as "set somewhere".
	for ev in DB.events:
		var cmds := []
		_flatten(ev, cmds, {}, [])
		for c in cmds:
			if c.has("flag"):
				set_flags[str(c.flag)] = true
	for flag in used_flags:
		t.check(set_flags.has(flag), "flag '%s' (%s) is set by some event or the engine" % [flag, used_flags[flag]])

	# Items, parts, chips the data hands out.
	for e in DB.enemies:
		for d in DB.enemies[e].get("drops", []):
			t.check(DB.kind_of(str(d.get("id", ""))) != "", "enemy %s drops real thing %s" % [e, d.get("id", "")])
	for p in ["stamp", "howie", "mercy"]:
		t.check(DB.party.has(p) and str(DB.party[p].get("field", "")) != "", "%s has a field ability" % p)


func _check_command(c: Dictionary, area_id: String, actor_ids: Dictionary, set_flags: Dictionary, used_flags: Dictionary) -> void:
	if c.has("flag"):
		set_flags[str(c.flag)] = true
	if c.has("if"):
		var cond := str(c["if"]).trim_prefix("!")
		if not cond.begins_with("item:"):
			used_flags[cond] = "%s if" % area_id
		else:
			t.check(DB.kind_of(cond.substr(5)) != "", "%s: condition item %s exists" % [area_id, cond])
	for key in ["give", "take"]:
		if c.has(key):
			t.check(DB.kind_of(str(c[key])) != "", "%s: %s '%s' is a real item/part/chip" % [area_id, key, c[key]])
	if c.has("battle"):
		t.check(DB.encounters.has(str(c.battle)), "%s: battle %s exists" % [area_id, c.battle])
	if c.has("goto"):
		var to: Dictionary = DB.area(str(c.goto))
		t.check(not to.is_empty() and to.get("entries", {}).has(str(c.get("entry", "start"))),
			"%s: goto %s:%s exists" % [area_id, c.goto, c.get("entry", "")])
	for key in ["join", "leave"]:
		if c.has(key):
			t.check(DB.party.has(str(c[key])), "%s: %s %s is a party robot" % [area_id, key, c[key]])
	for key in ["show", "hide", "move", "face"]:
		if c.has(key):
			t.check(actor_ids.has(str(c[key])), "%s: %s target '%s' is an actor in this area" % [area_id, key, c[key]])


func _fail(what: String) -> bool:
	t.check(false, "walkthrough stopped: %s (in %s)" % [what, Game.area_id])
	return false


func _print_summary() -> void:
	print("--- walkthrough: areas in order ---")
	print("  " + " > ".join(PackedStringArray(visited)))
	print("--- walkthrough: battles (%d) ---" % battles.size())
	for line in battles:
		print("  " + str(line))
	print("--- walkthrough: level %d at the end of Chapter 2, %d saves written ---" % [_end_level, saves])
	for note in notes:
		print("  NOTE: " + str(note))
