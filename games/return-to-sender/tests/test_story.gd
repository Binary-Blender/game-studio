extends RefCounted
## Story data checks: every area and event is well formed and uses only the
## names the contract (docs/architecture.md) promises will exist.

const COMMANDS := ["say", "choice", "flag", "unflag", "if", "join", "leave", "give", "take", "scrap",
	"battle", "goto", "move", "face", "wait", "shake", "fade", "sfx", "music", "title", "heal", "save",
	"show", "hide", "shop"]
const ENCOUNTERS := ["rats_pair", "rats_trio", "drone_single", "drones_pair", "ticks_swarm", "rustler_rats",
	"rustlers_pair", "turret_post", "reclaimer_boss", "lawnbots_pair", "sprinkler_lawnbot", "watch_patrol",
	"watch_squad", "prim_boss", "tutorial_rat",
	# Chapter 3
	"carts_pair", "carts_herd", "mannequins_pair", "mannequin_ads", "ads_trio", "sump_pair", "sump_mannequin",
	"kiosk_post", "reclaimer_mk2_boss", "customer_boss"]
const ITEMS := ["oil_can", "spare_cell", "coolant", "patch_kit", "scrap_bomb", "magnet_hand",
	"reinforced_chassis", "chip_first_strike", "chip_counter",
	# Chapter 3
	"mall_soda", "gift_card", "foam_patch", "cart_wheel", "mannequin_arm", "chip_haggle", "chip_wade_guard"]
const ART := ["stamp", "howie", "mercy", "grader", "signal", "lollipop", "lawnbot_npc", "prim",
	"scrap_rat", "stray_drone", "tick", "rustler", "sentry_turret", "reclaimer", "lawn_bot",
	"sprinkler_sentinel", "watch_bot", "prim_boss",
	"sky_dusk", "halo", "sun", "skyline_far", "skyline_near", "scrap_heaps", "suburb_far",
	"depot", "depot_interior_wall", "shelf", "sorting_machine", "fence", "barrel", "tires", "sign_depot",
	"titan_head", "road_sign", "wrecked_car", "bridge_broken", "rubble_pile", "gate_slot", "relay_tower",
	"generator", "crate", "house_a", "house_b", "house_c", "picket_fence", "mailbox", "lawn_patch",
	"tree_dead", "school", "playground", "community_center", "hedge", "street_lamp",
	"ground_dirt", "ground_asphalt", "ground_lawn",
	"interior_back_wall", "hanging_lamp", "ground_concrete", "cable_car", "walk_signal", "ledger",
	# Chapter 3: characters (portraits are named in "say" lines)
	"pick", "pick_portrait", "valued_customer", "valued_customer_portrait", "mop", "mop_portrait", "coin",
	"coin_portrait", "mannequin_guard", "cart_stray", "ad_drone", "sump_crawler", "security_kiosk",
	"reclaimer_mk2", "valued_customer_boss",
	# Chapter 3: environments
	"mall_facade", "shopping_cart", "lamp_post_lot", "store_front_a", "store_front_b", "store_front_c",
	"food_counter", "escalator", "mall_fountain", "kiosk", "mannequin_display", "planter", "clothing_rack",
	"cinema_marquee", "vault_door", "dig_mound", "mall_back_wall", "water_surface", "ground_mall_tile",
	"battle_mall", "battle_foodcourt", "battle_mall_boss"]
const ABILITIES := ["flatpack", "smash", "scan", "wade", "dig"]
const PARTY := ["stamp", "howie", "mercy", "pick"]
const SHOPS := ["customer_service", "mop_closet", "pick_stall"]
const CH3_BACKDROPS := ["mall_flooded", "mall_lot", "mall_tunnels"]

var t
var _area := ""


func run(runner) -> void:
	t = runner
	# dev_* areas are the world workstream's test rooms, not story content.
	var ids: Array = DB.area_ids().filter(func(i): return not str(i).begins_with("dev_"))
	t.check(ids.size() >= 19, "chapters 1-3 have at least 19 areas (got %d)" % ids.size())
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
	_check_staging(ids)
	_check_chapter3(ids)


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
		if actor.has("on_use"):
			_event_exists(actor.on_use)
		_check_treasure(actor)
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
	for zone in a.get("water", []):
		var zx: Array = zone.get("x", [])
		var zz: Array = zone.get("z", [])
		_ok(zx.size() == 2 and zz.size() == 2 and zx[0] < zx[1] and zz[0] < zz[1], "water zone has x and z ranges")
		_ok(["deep", "shallow"].has(zone.get("depth", "")), "water depth is deep or shallow")
		if zx.size() == 2:
			_ok(zx[1] > b[0] and zx[0] < b[2], "water zone overlaps the strip")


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
				if c.has("portrait"):
					_ok(ART.has(c.portrait), "portrait '%s' in contract" % c.portrait)
			"shop":
				_ok(SHOPS.has(c.shop), "shop '%s' in contract" % c.shop)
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


## A one-time treasure ("unless_flag": "got.<...>") must set its own flag when
## used, or it pays out every time.
func _check_treasure(actor: Dictionary) -> void:
	var gate := str(actor.get("unless_flag", ""))
	if not gate.begins_with("got."):
		return
	var sets := str(actor.get("sets_flag", "")) == gate
	for root in [actor.get("event", ""), actor.get("on_use", "")]:
		for c in _flatten(root):
			if str(c.get("flag", "")) == gate:
				sets = true
	_ok(sets, "treasure '%s' sets its flag %s" % [actor.get("id", "?"), gate])


## show / hide / move / face name an actor of the area the event runs in.
func _check_staging(ids: Array) -> void:
	for id in ids:
		var a: Dictionary = DB.area(id)
		var names := {"player": true}
		for p in PARTY:
			names[p] = true
		for thing in a.get("actors", []) + a.get("pieces", []):
			if thing.has("id"):
				names[str(thing.id)] = true
		var roots := [a.get("on_enter", "")]
		for thing in a.get("actors", []) + a.get("pieces", []):
			roots.append(thing.get("event", ""))
			roots.append(thing.get("on_use", ""))
		for thing in a.get("triggers", []):
			roots.append(thing.get("event", ""))
		for exit in a.get("exits", []):
			roots.append(exit.get("locked_event", ""))
		_area = id
		for root in roots:
			for c in _flatten(root):
				for key in ["show", "hide", "move", "face"]:
					if c.has(key):
						_ok(names.has(str(c[key])), "%s '%s' (in %s) is an actor here" % [key, c[key], root])


## Chapter 3, the Drowned Mall: 6-7 areas, entered from the end of Chapter 2,
## all reachable, with its set pieces and new mechanics present.
func _check_chapter3(ids: Array) -> void:
	_area = "chapter 3"
	var ch3: Array = ids.filter(func(i): return int(DB.area(i).get("chapter", 0)) == 3)
	_ok(ch3.size() >= 6 and ch3.size() <= 7, "6 or 7 areas (got %d)" % ch3.size())
	for id in ch3:
		_ok(CH3_BACKDROPS.has(DB.area(id).get("backdrop", "")), "%s uses a mall backdrop" % id)

	# The road in: Chapter 2's last event goes to Chapter 3, and an exit stays open for backtracking.
	var first := ""
	for c in _flatten("ch2.to_be_continued"):
		if c.has("goto") and int(DB.area(str(c.goto)).get("chapter", 0)) == 3:
			first = str(c.goto)
			_ok(DB.area(first).get("entries", {}).has(str(c.get("entry", ""))), "ch2 ending lands on a real entry")
	_ok(first != "", "ch2.to_be_continued leads into a Chapter 3 area")
	var back_door := false
	for id in ids:
		if int(DB.area(id).get("chapter", 0)) == 2:
			for exit in DB.area(id).get("exits", []):
				if ch3.has(exit.get("to", "")):
					back_door = true
	_ok(back_door, "a Chapter 2 area has an exit into Chapter 3")
	if first != "":
		var seen := {first: true}
		var queue := [first]
		while not queue.is_empty():
			for exit in DB.area(queue.pop_front()).get("exits", []):
				var to := str(exit.get("to", ""))
				if ch3.has(to) and not seen.has(to):
					seen[to] = true
					queue.append(to)
		for id in ch3:
			_ok(seen.has(id), "%s reachable from %s by exits" % [id, first])
		_ok(str(DB.area(first).get("on_enter", "")) != "", "%s has an on_enter (the chapter card)" % first)

	# Everything Chapter 3's areas can run.
	var cmds := []
	var join_area := ""
	for id in ch3:
		var a: Dictionary = DB.area(id)
		var roots := [a.get("on_enter", "")]
		for thing in a.get("actors", []) + a.get("pieces", []):
			roots.append(thing.get("event", ""))
			roots.append(thing.get("on_use", ""))
		for thing in a.get("triggers", []):
			roots.append(thing.get("event", ""))
		for exit in a.get("exits", []):
			roots.append(exit.get("locked_event", ""))
		for root in roots:
			for c in _flatten(root):
				cmds.append(c)
				if str(c.get("join", "")) == "pick":
					join_area = id
	var has := func(key: String, value: String) -> bool:
		return cmds.any(func(c): return str(c.get(key, "")) == value)
	_ok(has.call("join", "pick"), "Pick joins in Chapter 3")
	_ok(has.call("battle", "reclaimer_mk2_boss"), "the Reclaimer returns (reclaimer_mk2_boss)")
	_ok(has.call("battle", "customer_boss"), "Valued Customer is the boss (customer_boss)")
	_ok(has.call("shop", "customer_service"), "the customer_service shop opens somewhere")
	_ok(has.call("title", "Chapter Three"), "the Chapter Three card")
	_ok(has.call("title", "To be continued"), "Chapter 3 ends with 'To be continued'")

	# New mechanics: deep water, wade-gated exits, a dig spot where Pick joins, field enemies.
	var deep_areas := 0
	var wade := 0
	var digs_after_join := 0
	var enemies := 0
	for id in ch3:
		var a: Dictionary = DB.area(id)
		if a.get("water", []).any(func(z): return z.get("depth", "") == "deep"):
			deep_areas += 1
		for thing in a.get("exits", []) + a.get("actors", []) + a.get("pieces", []):
			if str(thing.get("requires", "")) == "wade":
				wade += 1
			if str(thing.get("requires", "")) == "dig" and id == join_area:
				digs_after_join += 1
		enemies += a.get("enemies", []).size()
	_ok(deep_areas >= 3, "deep water in at least 3 areas (got %d)" % deep_areas)
	_ok(wade >= 1, "something requires wade")
	_ok(digs_after_join >= 1, "a dig spot in the area where Pick joins")
	_ok(enemies >= 10, "at least 10 field enemies (got %d)" % enemies)


## Every command an event (id or inline list) can run, through ifs and choices.
func _flatten(event) -> Array:
	return _flatten_into(event, {})


func _flatten_into(event, seen: Dictionary) -> Array:
	var out := []
	var cmds: Array = []
	if event is String:
		if event == "" or seen.has(event):
			return out
		seen[event] = true
		cmds = DB.event(event)
	elif event is Array:
		cmds = event
	for c in cmds:
		if not c is Dictionary:
			continue
		out.append(c)
		if c.has("if"):
			out.append_array(_flatten_into(c.get("then", []), seen))
			out.append_array(_flatten_into(c.get("else", []), seen))
		if c.has("choice"):
			for option in c.choice:
				if option is Array and option.size() > 1:
					out.append_array(_flatten_into(option[1], seen))
	return out


func _event_exists(id: String) -> void:
	_ok(not DB.event(id).is_empty(), "event '%s' exists" % id)


func _inside(pos: Array, b: Array, slack: float) -> bool:
	return pos.size() == 2 and pos[0] >= b[0] - slack and pos[0] <= b[2] + slack \
		and pos[1] >= b[1] - slack and pos[1] <= b[3] + slack


func _ok(ok: bool, what: String) -> void:
	if not ok:
		t.check(false, "%s: %s" % [_area, what])
