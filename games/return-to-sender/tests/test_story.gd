extends RefCounted
## Story data checks: every area and event is well formed and uses only the
## names the contract (docs/architecture.md) promises will exist.

const COMMANDS := ["say", "choice", "flag", "unflag", "if", "join", "leave", "give", "take", "scrap",
	"battle", "goto", "move", "face", "wait", "shake", "fade", "sfx", "music", "title", "heal", "save",
	"show", "hide"]
const ENCOUNTERS := ["rats_pair", "rats_trio", "drone_single", "drones_pair", "ticks_swarm", "rustler_rats",
	"rustlers_pair", "turret_post", "reclaimer_boss", "lawnbots_pair", "sprinkler_lawnbot", "watch_patrol",
	"watch_squad", "prim_boss", "tutorial_rat"]
const ITEMS := ["oil_can", "spare_cell", "coolant", "patch_kit", "scrap_bomb", "magnet_hand",
	"reinforced_chassis", "chip_first_strike", "chip_counter"]
const ART := ["stamp", "howie", "mercy", "grader", "signal", "lollipop", "lawnbot_npc", "prim",
	"scrap_rat", "stray_drone", "tick", "rustler", "sentry_turret", "reclaimer", "lawn_bot",
	"sprinkler_sentinel", "watch_bot", "prim_boss",
	"sky_dusk", "halo", "sun", "skyline_far", "skyline_near", "scrap_heaps", "suburb_far",
	"depot", "depot_interior_wall", "shelf", "sorting_machine", "fence", "barrel", "tires", "sign_depot",
	"titan_head", "road_sign", "wrecked_car", "bridge_broken", "rubble_pile", "gate_slot", "relay_tower",
	"generator", "crate", "house_a", "house_b", "house_c", "picket_fence", "mailbox", "lawn_patch",
	"tree_dead", "school", "playground", "community_center", "hedge", "street_lamp",
	"ground_dirt", "ground_asphalt", "ground_lawn",
	"interior_back_wall", "hanging_lamp", "ground_concrete", "cable_car", "walk_signal", "ledger"]
const ABILITIES := ["flatpack", "smash", "scan"]
const PARTY := ["stamp", "howie", "mercy"]

var t
var _area := ""


func run(runner) -> void:
	t = runner
	# dev_* areas are the world workstream's test rooms, not story content.
	var ids: Array = DB.area_ids().filter(func(i): return not str(i).begins_with("dev_"))
	t.check(ids.size() >= 12, "chapters 1-2 have at least 12 areas (got %d)" % ids.size())
	var start: String = DB.config.get("start_area", "")
	t.check(ids.has(start), "start area '%s' exists" % start)
	if ids.has(start):
		t.check(DB.area(start).entries.has(DB.config.get("start_entry", "")), "start entry exists")
	t.check(not DB.event(DB.config.get("start_event", "")).is_empty(), "start event exists")

	for id in ids:
		_area = id
		_check_area(DB.area(id))
	for id in DB.events:
		_area = "event " + id
		_check_commands(DB.events[id])
	_check_reachable(start)


func _check_area(a: Dictionary) -> void:
	for key in ["id", "name", "chapter", "bounds", "entries", "pieces", "actors", "exits", "backdrop", "ground"]:
		_ok(a.has(key), "has '%s'" % key)
	var b: Array = a.get("bounds", [0, 0, 0, 0])
	_ok(b.size() == 4 and b[0] < b[2] and b[1] < b[3], "bounds are [x_min, z_min, x_max, z_max]")
	_ok(b[2] - b[0] >= 20, "a strip at least 20 m long")
	_ok(ART.has(a.get("ground", "")), "ground art '%s' in contract" % a.get("ground", ""))
	for entry in a.get("entries", {}):
		_ok(_inside(a.entries[entry], b, 0.0), "entry '%s' inside bounds" % entry)
	for piece in a.get("pieces", []):
		_ok(ART.has(piece.get("art", "")), "piece art '%s' in contract" % piece.get("art", ""))
		_check_requires(piece)
	for actor in a.get("actors", []):
		_ok(actor.has("id") and actor.has("pos") and actor.has("event"), "actor has id, pos, event")
		if actor.has("art"):
			_ok(ART.has(actor.art), "actor art '%s' in contract" % actor.art)
		_ok(_inside(actor.get("pos", [0, 0]), b, 1.0), "actor '%s' inside bounds" % actor.get("id", "?"))
		_event_exists(actor.get("event", ""))
	for exit in a.get("exits", []):
		var target: Dictionary = DB.area(exit.get("to", ""))
		_ok(not target.is_empty(), "exit target '%s' exists" % exit.get("to", ""))
		if not target.is_empty():
			_ok(target.entries.has(exit.get("entry", "")), "exit entry '%s' exists in %s" % [exit.get("entry", ""), exit.to])
		_ok(_inside(exit.get("pos", [0, 0]), b, 1.5), "exit to %s near bounds" % exit.get("to", ""))
		if exit.has("locked_event"):
			_event_exists(exit.locked_event)
		_check_requires(exit)
	for enemy in a.get("enemies", []):
		_ok(ENCOUNTERS.has(enemy.get("encounter", "")), "encounter '%s' in contract" % enemy.get("encounter", ""))
		_ok(ART.has(enemy.get("art", "")), "enemy art '%s' in contract" % enemy.get("art", ""))
		_ok(_inside(enemy.get("pos", [0, 0]), b, 0.0), "enemy '%s' inside bounds" % enemy.get("id", "?"))
	for trigger in a.get("triggers", []):
		_event_exists(trigger.get("event", ""))
	if a.has("on_enter"):
		_event_exists(a.on_enter)


func _check_requires(thing: Dictionary) -> void:
	if thing.has("requires"):
		_ok(ABILITIES.has(thing.requires), "requires '%s' is an ability" % thing.requires)


func _check_commands(commands: Array) -> void:
	for c in commands:
		_ok(typeof(c) == TYPE_DICTIONARY and c.size() > 0, "command is an object")
		if typeof(c) != TYPE_DICTIONARY or c.is_empty():
			continue
		var kind := ""
		for key in c:
			if COMMANDS.has(key):
				kind = key
				break
		_ok(kind != "", "known command: %s" % JSON.stringify(c).left(60))
		match kind:
			"say":
				_ok(str(c.get("text", "")) != "", "say has text")
			"choice":
				for option in c.choice:
					_ok(option.size() == 2, "choice option is [text, event]")
					_event_exists(option[1])
			"if":
				_check_commands(c.get("then", []))
				_check_commands(c.get("else", []))
			"give", "take":
				_ok(ITEMS.has(c[kind]), "item '%s' in contract" % c[kind])
			"battle":
				_ok(ENCOUNTERS.has(c.battle), "encounter '%s' in contract" % c.battle)
			"join", "leave":
				_ok(PARTY.has(c[kind]), "party member '%s'" % c[kind])
			"goto":
				_ok(not DB.area(c.goto).is_empty(), "goto area '%s' exists" % c.goto)


## Every area can be reached from the start by following exits.
func _check_reachable(start: String) -> void:
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		for exit in DB.area(id).get("exits", []):
			var to: String = exit.get("to", "")
			if to != "" and not seen.has(to):
				seen[to] = true
				queue.append(to)
	for id in DB.area_ids().filter(func(i): return not str(i).begins_with("dev_")):
		t.check(seen.has(id), "area '%s' is reachable from the start" % id)


func _event_exists(id: String) -> void:
	_ok(not DB.event(id).is_empty(), "event '%s' exists" % id)


func _inside(pos: Array, b: Array, slack: float) -> bool:
	return pos.size() == 2 and pos[0] >= b[0] - slack and pos[0] <= b[2] + slack \
		and pos[1] >= b[1] - slack and pos[1] <= b[3] + slack


func _ok(ok: bool, what: String) -> void:
	if not ok:
		t.check(false, "%s: %s" % [_area, what])
