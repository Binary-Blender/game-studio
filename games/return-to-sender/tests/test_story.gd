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
	"kiosk_post", "reclaimer_mk2_boss", "customer_boss",
	# Chapter 4
	"crows_trio", "crows_scarecrow", "mortar_pair", "wire_pair", "mortar_wire", "minelayer_post",
	"fire_control_boss", "widow_skirmish"]
const ITEMS := ["oil_can", "spare_cell", "coolant", "patch_kit", "scrap_bomb", "magnet_hand",
	"reinforced_chassis", "chip_first_strike", "chip_counter",
	# Chapter 3
	"mall_soda", "gift_card", "foam_patch", "cart_wheel", "mannequin_arm", "chip_haggle", "chip_wade_guard",
	# Chapter 4 (sealed_orders and white_flag are key items)
	"apple", "cider_cell", "field_dressing", "sealed_orders", "white_flag", "trench_plate", "pruning_hook",
	"chip_sandbag", "chip_steady_hands"]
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
	"battle_mall", "battle_foodcourt", "battle_mall_boss",
	# Chapter 4: characters
	"bushel", "bushel_portrait", "corporal_hatch", "corporal_hatch_portrait", "lieutenant_vane",
	"lieutenant_vane_portrait", "line_soldier", "line_soldier_other", "crow_drone", "mortar_bot", "wire_crawler", "scarecrow_sentry",
	"mine_layer", "gun_battery", "fire_control_boss", "fire_control_boss_portrait", "widow", "widow_portrait",
	# Chapter 4: environments (mail_sacks is Chapter 1's, already built)
	"apple_tree_a", "apple_tree_b", "apple_crate", "bushel_cart", "mine_marker", "mine", "sandbags",
	"barbed_wire", "trench_wall", "burnt_tank", "watchtower", "crater", "fire_control_bunker",
	"bunker_back_wall", "ground_orchard_tile", "ground_mud_tile", "picnic_blanket", "battle_orchard",
	"battle_trench", "battle_fire_control", "mail_sacks"]
const ABILITIES := ["flatpack", "smash", "scan", "wade", "dig"]
const PARTY := ["stamp", "howie", "mercy", "pick"]
const SHOPS := ["customer_service", "mop_closet", "pick_stall", "bushel_cart", "quartermaster"]
const CH3_BACKDROPS := ["mall_flooded", "mall_lot", "mall_tunnels"]
const CH4_BACKDROPS := ["orchard", "trenches", "bunker"]
const CH4_AREAS := ["orchard_edge", "orchard_rows", "line_trench", "no_mans_land", "other_trench", "fire_control",
	"orchard_gate"]
## A found mine is a blocker: the leader keeps this far from its centre (its
## block plus the leader's own size, with room to spare).
const MINE_CLEAR := 1.0
## Delivery flags nothing sets yet, because their chapter isn't written.
const FUTURE_FLAGS := ["parcel_delivered"]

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
	_check_chapter4(ids)
	_check_deliveries()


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
	_ok(has.call("title", "Chapter Three complete"), "Chapter 3 ends with 'Chapter Three complete' (then on into Chapter 4)")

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


## Chapter 4, No-Man's Orchard: the seven contract areas, entered from the
## end of Chapter 3, with its set pieces, mines, shelling and deliveries.
func _check_chapter4(ids: Array) -> void:
	_area = "chapter 4"
	var ch4: Array = ids.filter(func(i): return int(DB.area(i).get("chapter", 0)) == 4)
	_ok(ch4.size() == 7, "7 areas (got %d)" % ch4.size())
	for id in CH4_AREAS:
		_ok(ch4.has(id), "contract area %s exists" % id)
	for id in ch4:
		_ok(CH4_BACKDROPS.has(DB.area(id).get("backdrop", "")), "%s uses an orchard, trenches or bunker backdrop" % id)

	# The road in: the Chapter 3 ladder lands in orchard_edge, and an exit joins the chapters too.
	var first := ""
	for c in _flatten("ch3.to_be_continued"):
		if c.has("goto") and int(DB.area(str(c.goto)).get("chapter", 0)) == 4:
			first = str(c.goto)
			_ok(DB.area(first).get("entries", {}).has(str(c.get("entry", ""))), "ch3 ending lands on a real entry")
	_ok(first == "orchard_edge", "ch3.to_be_continued leads into orchard_edge (got '%s')" % first)
	var back_door := false
	for id in ids:
		if int(DB.area(id).get("chapter", 0)) == 3:
			for exit in DB.area(id).get("exits", []):
				back_door = back_door or ch4.has(exit.get("to", ""))
	_ok(back_door, "a Chapter 3 area has an exit into Chapter 4")
	if first != "":
		var seen := {first: true}
		var queue := [first]
		while not queue.is_empty():
			for exit in DB.area(queue.pop_front()).get("exits", []):
				var to := str(exit.get("to", ""))
				if ch4.has(to) and not seen.has(to):
					seen[to] = true
					queue.append(to)
		for id in ch4:
			_ok(seen.has(id), "%s reachable from %s by exits" % [id, first])
		_ok(str(DB.area(first).get("on_enter", "")) != "", "%s has an on_enter (the chapter card)" % first)

	# Everything Chapter 4's areas can run.
	var cmds := []
	for id in ch4:
		var a: Dictionary = DB.area(id)
		var roots := [a.get("on_enter", ""), a.get("mine_hint", "")]
		for thing in a.get("actors", []) + a.get("pieces", []):
			roots.append(thing.get("event", ""))
			roots.append(thing.get("on_use", ""))
		for thing in a.get("triggers", []):
			roots.append(thing.get("event", ""))
		for exit in a.get("exits", []):
			roots.append(exit.get("locked_event", ""))
		for root in roots:
			cmds.append_array(_flatten(root))
	var has := func(key: String, value: String) -> bool:
		return cmds.any(func(c): return str(c.get(key, "")) == value)
	for enc in ["minelayer_post", "mortar_pair", "fire_control_boss", "widow_skirmish"]:
		_ok(has.call("battle", enc), "story fight %s happens" % enc)
	for s in ["bushel_cart", "quartermaster"]:
		_ok(has.call("shop", s), "the %s shop opens somewhere" % s)
	for key_item in ["sealed_orders", "white_flag"]:
		_ok(has.call("give", key_item) and has.call("take", key_item), "the %s key item is given and taken" % key_item)
	_ok(has.call("title", "Chapter Four"), "the Chapter Four card")
	var to_be_continued := false
	for c in cmds:
		if str(c.get("title", "")) == "To be continued" and str(c.get("subtitle", "")).begins_with("Chapter Five"):
			to_be_continued = true
	_ok(to_be_continued, "Chapter 4 ends 'To be continued' / 'Chapter Five...'")
	_ok(has.call("flag", "fire_control_beaten"), "beating Fire Control sets fire_control_beaten")

	# Mines, shelling, digs, Mercy's secrets, field enemies.
	var set_flags := _all_set_flags()
	var mined := 0
	var mines := 0
	var digs := 0
	var hidden := 0
	var enemies := 0
	for id in ch4:
		var a: Dictionary = DB.area(id)
		_area = id
		if not a.get("mines", []).is_empty():
			mined += 1
			mines += a.mines.size()
			_check_mines(a)
		for zone in a.get("shelling", []):
			var zx: Array = zone.get("x", [])
			var zz: Array = zone.get("z", [])
			_ok(zx.size() == 2 and zz.size() == 2 and zx[0] < zx[1] and zz[0] < zz[1], "shelling zone has x and z ranges")
			_ok(float(zone.get("period", 0)) >= 4.0, "shelling period gives time to step away")
			_ok(set_flags.has(str(zone.get("until_flag", ""))), "shelling stops on a flag some event sets")
		for thing in a.get("actors", []) + a.get("pieces", []):
			if str(thing.get("requires", "")) == "dig":
				digs += 1
			if thing.get("hidden", false):
				hidden += 1
		enemies += a.get("enemies", []).size()
	_area = "chapter 4"
	_ok(mined >= 2 and mines >= 40, "mines in at least 2 areas, 40 in all (got %d areas, %d mines)" % [mined, mines])
	_ok(not DB.area("no_mans_land").get("shelling", []).is_empty(), "no_mans_land is shelled")
	_ok(digs >= 6, "at least 6 dig spots (got %d)" % digs)
	_ok(hidden >= 4, "at least 4 things only Mercy's scan finds (got %d)" % hidden)
	_ok(enemies >= 8, "at least 8 field enemies (got %d)" % enemies)


## Mines sit inside the strip, clear of entries, exits and actors, with unique
## ids; and with every one of them found (so each is a blocker), the leader
## can still walk from every entry to every exit. A minefield is a puzzle,
## never a wall.
func _check_mines(a: Dictionary) -> void:
	var b: Array = a.bounds
	var ids := {}
	for m in a.mines:
		_ok(not ids.has(str(m.get("id", ""))) and str(m.get("id", "")) != "", "mine id '%s' is unique" % m.get("id", ""))
		ids[str(m.get("id", ""))] = true
		_ok(_inside(m.get("pos", []), b, 0.0), "mine %s inside bounds" % m.get("id", ""))
		var spots: Array = a.entries.values()
		for thing in a.get("exits", []) + a.get("actors", []):
			spots.append(thing.get("pos", [0, 0]))
		for p in spots:
			_ok(Vector2(p[0], p[1]).distance_to(Vector2(m.pos[0], m.pos[1])) >= 1.3,
				"mine %s keeps clear of %s" % [m.id, p])
	if a.has("mine_hint"):
		_event_exists(a.mine_hint)
	for entry in a.entries:
		for exit in a.get("exits", []):
			_ok(_mine_route(a, a.entries[entry], exit.pos, float(exit.get("radius", 1.2)) + 0.5),
				"with every mine found, %s -> exit to %s is still walkable" % [entry, exit.get("to", "?")])


func _mine_route(a: Dictionary, from: Array, to: Array, reach: float) -> bool:
	var b: Array = a.bounds
	var step := 0.15
	var nx := int((b[2] - b[0]) / step) + 1
	var nz := int((b[3] - b[1]) / step) + 1
	var circles: Array = []
	for m in a.mines:
		circles.append([float(m.pos[0]), float(m.pos[1]), MINE_CLEAR])
	for thing in a.get("pieces", []) + a.get("actors", []):
		if float(thing.get("block", 0)) > 0.0 and not thing.get("flat", false):
			circles.append([float(thing.pos[0]), float(thing.pos[1]), float(thing.block) + 0.35])
	var free := PackedByteArray()
	free.resize(nx * nz)
	for i in nx:
		for j in nz:
			var x: float = b[0] + i * step
			var z: float = b[1] + j * step
			var ok := 1
			for c in circles:
				if (x - c[0]) * (x - c[0]) + (z - c[1]) * (z - c[1]) < c[2] * c[2]:
					ok = 0
					break
			free[i * nz + j] = ok
	var si := clampi(roundi((float(from[0]) - b[0]) / step), 0, nx - 1)
	var sj := clampi(roundi((float(from[1]) - b[1]) / step), 0, nz - 1)
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	seen[si * nz + sj] = 1
	var queue: Array = [Vector2i(si, sj)]
	var goal := Vector2(float(to[0]), float(to[1]))
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if Vector2(b[0] + c.x * step, b[1] + c.y * step).distance_to(goal) <= reach:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.x < nx and n.y >= 0 and n.y < nz and seen[n.x * nz + n.y] == 0 and free[n.x * nz + n.y] == 1:
				seen[n.x * nz + n.y] = 1
				queue.append(n)
	return false


## data/deliveries.json, the Courier's Log: every entry is complete, and its
## flags are ones the story really sets (or belong to a chapter not written yet).
func _check_deliveries() -> void:
	_area = "deliveries.json"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/deliveries.json"))
	_ok(parsed is Dictionary and not parsed.is_empty(), "parses as a non-empty object")
	if not parsed is Dictionary:
		return
	var set_flags := _all_set_flags()
	for id in parsed:
		var d = parsed[id]
		_ok(d is Dictionary, "%s is an object" % id)
		if not d is Dictionary:
			continue
		for key in ["title", "from", "to", "start_flag", "done_flag", "text"]:
			_ok(str(d.get(key, "")) != "", "%s has '%s'" % [id, key])
		_ok(set_flags.has(str(d.get("start_flag", ""))), "%s starts on a flag the story sets (%s)" % [id, d.get("start_flag", "")])
		var done := str(d.get("done_flag", ""))
		_ok(set_flags.has(done) or FUTURE_FLAGS.has(done), "%s finishes on a flag the story sets (%s)" % [id, done])
	_ok(str(parsed.get("ivys_parcel", {}).get("start_flag", "")) == "opening_done", "Ivy's parcel is open from the very start")
	for id in ["sealed_orders", "return_to_sender", "white_flag", "bushel"]:
		_ok(parsed.has(id), "Chapter 4 delivery %s is in the log" % id)


## Every flag some event sets, plus the ones the engine sets for areas.
func _all_set_flags() -> Dictionary:
	var out := {}
	for ev in DB.events:
		for c in _flatten(ev):
			if c.has("flag"):
				out[str(c.flag)] = true
	for id in DB.area_ids():
		var a: Dictionary = DB.area(id)
		for thing in a.get("actors", []) + a.get("pieces", []):
			if str(thing.get("requires", "")) in ["smash", "dig"]:
				out["cleared.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.get("hidden", false):
				out["found.%s.%s" % [id, thing.get("id", "")]] = true
			if thing.has("sets_flag"):
				out[str(thing.sets_flag)] = true
	return out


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
