extends RefCounted
## The battle's rules (scripts/rules/battle.gd) on the Outpost map and on small test
## setups: moving (costs, cliffs, other units), damage and the forecast, counters, ranged
## units and high ground, capturing, income, building, the commander's ability, undo, the
## ways a battle ends, and saves. Then the 1.0 units on small hand-built maps: flyers
## (air movement, no cover), who can hit whom (a 0 in the damage table) and counters,
## the forecast for every pairing, the siege walker's range, menders' repairs, and saves
## with all of them. Then 0.4's commanders: each ability at ranks 1-3, rank-scaled charge,
## the battle options and per-map factory lists and starting scrap, and saves (0.3's too).

const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")


func fresh() -> Battle:
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules())
	return b


## A battle with only the given units: [[type, side, cell], ...] (commanders added out of
## the way if not given, so the battle doesn't end at once).
func with_units(list: Array) -> Battle:
	var b := fresh()
	b.units = []
	var has := [false, false]
	for item: Array in list:
		b._add_unit(item[0], item[1], item[2])
		if item[0] == "commander":
			has[item[1]] = true
	if not has[0]:
		b._add_unit("commander", 0, Vector2i(0, 13))
	if not has[1]:
		b._add_unit("commander", 1, Vector2i(13, 0))
	return b


## A battle on a small hand-built map: `tiles` and `heights` rows, and [[type, side, cell],
## ...] (commanders added in the bottom corners if not given). No buildings.
func tiny(tiles: Array, heights: Array, list: Array, options := {}) -> Battle:
	var b := Battle.new()
	b.setup({"id": "tiny", "tiles": tiles, "heights": heights, "buildings": [], "units": [], "commanders": ["vell", "grist"]}, DB.rules(), options)
	var has := [false, false]
	for item: Array in list:
		b._add_unit(item[0], item[1], item[2])
		if item[0] == "commander":
			has[item[1]] = true
	if not has[0]:
		b._add_unit("commander", 0, Vector2i(0, tiles.size() - 1))
	if not has[1]:
		b._add_unit("commander", 1, Vector2i(str(tiles[0]).length() - 1, tiles.size() - 1))
	return b


## A flat open map, w by h, all at level 0.
func flat(w: int, h: int, list: Array, options := {}) -> Battle:
	var rows := []
	var levels := []
	for y in h:
		rows.append(".".repeat(w))
		levels.append("0".repeat(w))
	return tiny(rows, levels, list, options)


func unit_types() -> Array:
	var out := []
	for u: Dictionary in DB.rules().units:
		out.append(str(u.id))
	return out


func run(t) -> void:
	var b := fresh()
	t.check(b.width == 14 and b.height == 14, "Outpost is 14 by 14")
	t.check(b.units.size() == 12 and b.units.filter(func(u: Dictionary) -> bool: return u.side == 0).size() == 6, "six units a side")
	t.check(b.buildings.size() == 12 and b.buildings_of(0) == 2 and b.buildings_of(1) == 2, "twelve buildings; each side starts with its headquarters and a factory")
	t.check(b.side == 0 and b.round_number == 1 and b.scrap[0] == 40, "you move first, with 20 scrap plus your first income")
	# The map is fair: the same from either side.
	for y in b.height:
		for x in b.width:
			var c := Vector2i(x, y)
			var m := Vector2i(b.width - 1 - x, b.height - 1 - y)
			if b.tile(c) != b.tile(m) or b.level(c) != b.level(m):
				t.check(false, "Outpost is symmetric at %s" % c)

	# Moving: costs, water, cliffs, ruins for wheels.
	var scav := b.unit_at(Vector2i(1, 10))
	var reached := b.reach(scav)
	t.check(reached.has(Vector2i(1, 8)) and int(reached[Vector2i(1, 8)][0]) == 2, "a scavenger reaches the yard two tiles up for 2")
	t.check(not reached.keys().any(func(c: Vector2i) -> bool: return b.tile(c) == "~"), "nobody walks on water")
	t.check(b.step_cost("scavenger", Vector2i(6, 10), Vector2i(6, 9)) == 0, "a two-level step is a cliff")
	t.check(b.step_cost("scavenger", Vector2i(5, 10), Vector2i(5, 9)) == 2, "climbing a level costs one more")
	t.check(b.step_cost("scavenger", Vector2i(5, 9), Vector2i(5, 10)) == 1, "going down costs nothing extra")
	t.check(b.step_cost("scout", Vector2i(3, 9), Vector2i(2, 9)) == 0, "wheels can't enter ruins")
	t.check(not reached.has(Vector2i(2, 11)), "it can't stop on a friend")
	var through := with_units([["scout", 0, Vector2i(3, 11)], ["scavenger", 0, Vector2i(3, 10)], ["scavenger", 1, Vector2i(4, 10)]])
	var scout := through.unit_at(Vector2i(3, 11))
	var scout_reach := through.reach(scout)
	t.check(scout_reach.has(Vector2i(3, 9)) and not scout_reach.has(Vector2i(3, 10)), "it passes through friends but doesn't stop on them")
	t.check(not scout_reach.has(Vector2i(5, 10)) or int(scout_reach[Vector2i(5, 10)][0]) > 2, "enemies block the way")
	t.check(through.move_unit(scout, Vector2i(3, 9)) == "moved" and through.units[scout].cell == Vector2i(3, 9), "moving through a friend works")
	t.check(through.move_unit(scout, Vector2i(3, 8)) != "moved", "a unit moves once a turn")
	t.check(through.undo_move(scout) == "undone" and through.units[scout].cell == Vector2i(3, 11), "a move can be taken back")
	t.check(through.can_move(scout), "and the unit can move again")

	# Damage: base x health x (1 - cover), rounded; the forecast is exactly what happens.
	var fight := with_units([["brawler", 0, Vector2i(4, 4)], ["scout", 1, Vector2i(5, 4)]])
	var brawler := fight.unit_at(Vector2i(4, 4))
	var target := fight.unit_at(Vector2i(5, 4))
	t.check(fight.damage(brawler, 10, Vector2i(4, 4), target, Vector2i(5, 4)) == roundi(8.5 * 0.9), "a brawler takes 8 off a scout on open ground (8.5 x 90%)")
	fight.units[brawler].hp = 5
	t.check(fight.damage(brawler, 5, Vector2i(4, 4), target, Vector2i(5, 4)) == roundi(8.5 * 0.5 * 0.9), "a unit at half health hits half as hard")
	fight.units[brawler].hp = 10
	var f := fight.forecast(brawler, target, Vector2i(4, 4))
	t.check(fight.move_unit(brawler, Vector2i(4, 4)) == "moved" and fight.attack(brawler, target) == "attacked", "it attacks after staying put")
	var hit := fight.unit_at(Vector2i(5, 4))
	t.check(hit >= 0 and fight.units[hit].hp == int(f.target_hp) and fight.units[fight.unit_at(Vector2i(4, 4))].hp == int(f.attacker_hp), "the forecast is exactly what happened")
	var poke := with_units([["scout", 0, Vector2i(4, 4)], ["brawler", 1, Vector2i(5, 4)]])
	var pf := poke.forecast(poke.unit_at(Vector2i(4, 4)), poke.unit_at(Vector2i(5, 4)), Vector2i(4, 4))
	t.check(int(pf.damage) == 1 and int(pf.counter) == roundi(8.5 * 0.9 * 0.9), "a scout pokes a brawler for 1, and the brawler (at 9) hits back for 7")
	t.check(fight.units[fight.unit_at(Vector2i(4, 4))].done, "and the attacker is done for the turn")
	var kill := with_units([["artillery", 0, Vector2i(4, 4)], ["scavenger", 1, Vector2i(4, 6)]])
	kill.units[kill.unit_at(Vector2i(4, 6))].hp = 3
	kill.move_unit(kill.unit_at(Vector2i(4, 4)), Vector2i(4, 4))
	t.check(kill.attack(kill.unit_at(Vector2i(4, 4)), kill.unit_at(Vector2i(4, 6))) == "attacked" and kill.unit_at(Vector2i(4, 6)) < 0, "a unit with no health left is destroyed")
	t.check(kill.lost[1] == 1 and kill.events.any(func(e: Dictionary) -> bool: return e.kind == "destroyed"), "and counted")

	# Ranged: 2-3 tiles, not after moving, never countered, +1 range from high ground.
	var guns := with_units([["artillery", 0, Vector2i(4, 4)], ["brawler", 1, Vector2i(4, 5)], ["brawler", 1, Vector2i(4, 7)]])
	var art := guns.unit_at(Vector2i(4, 4))
	var near := guns.unit_at(Vector2i(4, 5))
	var far := guns.unit_at(Vector2i(4, 7))
	t.check(not guns.targets_from(art, Vector2i(4, 4)).has(near) and guns.targets_from(art, Vector2i(4, 4)).has(far), "artillery can't hit next to it, but can 3 away")
	var gf := guns.forecast(art, far, Vector2i(4, 4))
	t.check(int(gf.counter) == 0, "nobody hits back at artillery")
	guns.move_unit(art, Vector2i(3, 4))
	t.check(guns.targets_from(art, Vector2i(3, 4)).is_empty() and guns.attack(art, guns.unit_at(Vector2i(4, 7))) != "attacked", "artillery can't fire after moving")
	var hill := with_units([["artillery", 0, Vector2i(6, 9)], ["scout", 1, Vector2i(6, 13)]])
	var hill_art := hill.unit_at(Vector2i(6, 9))
	t.check(hill.level(Vector2i(6, 9)) == 2 and hill.targets_from(hill_art, Vector2i(6, 9)).has(hill.unit_at(Vector2i(6, 13))), "from the ridge, artillery reaches 4")
	t.check(is_equal_approx(hill.defence(Vector2i(6, 9), Vector2i(6, 11)), 0.35 + 0.2), "ruins on a ridge two levels up: 35% + 20% cover")
	t.check(is_equal_approx(hill.defence(Vector2i(6, 11), Vector2i(6, 9)), 0.1), "attacking downhill gives the defender nothing extra")

	# Capturing: two turns at full health; leaving starts it over.
	var cap := fresh()
	var crew := cap.unit_at(Vector2i(1, 10))
	cap.move_unit(crew, Vector2i(1, 8))
	t.check(cap.can_capture(crew) and cap.capture(crew) == "capturing", "a scavenger starts taking a yard")
	var yard := cap.building_at(Vector2i(1, 8))
	t.check(int(cap.buildings[yard].capture) == 10, "it took 10 of 20 points")
	cap.end_turn()
	cap.end_turn()
	cap.move_unit(crew, Vector2i(1, 8))
	t.check(cap.capture(crew) == "captured" and int(cap.buildings[yard].owner) == 0, "the second turn takes it")
	var income_before := cap.income(0)
	t.check(income_before == 30, "three buildings pay 30 a turn")
	var scrap_before: int = cap.scrap[0]
	cap.end_turn()
	cap.end_turn()
	t.check(cap.scrap[0] == scrap_before + 30, "income arrives at the start of the turn")
	var reset := fresh()
	var r_crew := reset.unit_at(Vector2i(1, 10))
	reset.move_unit(r_crew, Vector2i(1, 8))
	reset.capture(r_crew)
	reset.end_turn()
	reset.end_turn()
	reset.move_unit(r_crew, Vector2i(1, 9))
	t.check(int(reset.buildings[reset.building_at(Vector2i(1, 8))].capture) == 20, "walking off a capture starts it over")
	t.check(not reset.can_capture(reset.unit_at(Vector2i(3, 11))), "a brawler can't capture")
	var oops := fresh()
	var o_crew := oops.unit_at(Vector2i(1, 10))
	oops.move_unit(o_crew, Vector2i(1, 8))
	oops.capture(o_crew)
	oops.end_turn()
	oops.end_turn()
	oops.move_unit(o_crew, Vector2i(1, 9))
	oops.undo_move(o_crew)
	t.check(int(oops.buildings[oops.building_at(Vector2i(1, 8))].capture) == 10 and oops.capture(o_crew) == "captured", "undoing a step off a capture keeps its progress")

	# Building.
	var factory := b.building_at(Vector2i(3, 12))
	t.check(b.can_build_at(factory), "your factory is free to build at")
	t.check(b.build(factory, "brawler") == "Not enough scrap", "a brawler costs more than 40")
	t.check(b.build(factory, "scout") == "built" and b.scrap[0] == 0, "a scout for 40")
	var new_scout := b.unit_at(Vector2i(3, 12))
	t.check(new_scout >= 0 and not b.can_move(new_scout), "a new unit waits until next turn")
	t.check(not b.can_build_at(factory), "a factory with a unit on it can't build")
	t.check(not b.can_build_at(b.building_at(Vector2i(10, 1))), "nor can you build at theirs")

	# The commander's ability.
	var boost := fresh()
	t.check(not boost.ability_ready(0), "Overclock starts empty")
	boost.power[0] = 20
	var scout_i := boost.unit_at(Vector2i(2, 11))
	var before := boost.reach(scout_i).size()
	t.check(boost.ability_ready(0) and boost.use_ability(0) == "used" and boost.power[0] == 0, "full, it can be used, and empties")
	t.check(boost.move_points(scout_i) == 8 and boost.reach(scout_i).size() > before, "every unit moves 2 more this turn")
	boost.end_turn()
	boost.end_turn()
	t.check(boost.move_points(scout_i) == 6, "only for that turn")
	t.check(not boost.ability_ready(1) and str(boost.ability(1).ability_name) == "Scrap Rush" and int(boost.ability(1).charge) == 22, "Grist's Scrap Rush (22 to charge) isn't ready on your turn")
	var charge := with_units([["brawler", 0, Vector2i(4, 4)], ["scout", 1, Vector2i(5, 4)]])
	charge.move_unit(charge.unit_at(Vector2i(4, 4)), Vector2i(4, 4))
	charge.attack(charge.unit_at(Vector2i(4, 4)), charge.unit_at(Vector2i(5, 4)))
	t.check(charge.power[0] > 0, "fighting charges it")

	# Turns.
	var turns := fresh()
	turns.move_unit(turns.unit_at(Vector2i(2, 11)), Vector2i(4, 9))
	turns.end_turn()
	t.check(turns.side == 1 and turns.round_number == 1, "then the enemy's turn")
	t.check(turns.units[turns.unit_at(Vector2i(4, 9))].done, "a move left hanging counts as waiting")
	turns.end_turn()
	t.check(turns.side == 0 and turns.round_number == 2 and turns.ready_units().size() == 6, "a new round: every unit ready again")

	# How it ends.
	var duel := with_units([["brawler", 0, Vector2i(4, 4)], ["commander", 1, Vector2i(5, 4)]])
	duel.units[duel.unit_at(Vector2i(5, 4))].hp = 1
	duel.move_unit(duel.unit_at(Vector2i(4, 4)), Vector2i(4, 4))
	duel.attack(duel.unit_at(Vector2i(4, 4)), duel.unit_at(Vector2i(5, 4)))
	t.check(duel.state == "over" and duel.winner == 0 and duel.reason == "commander", "felling their commander wins")
	t.check(duel.attack(0, 0) != "attacked" and duel.end_turn() != "ended", "nothing more happens after the end")
	var hq := with_units([["scavenger", 0, Vector2i(12, 1)]])
	var raider := hq.unit_at(Vector2i(12, 1))
	hq.buildings[hq.building_at(Vector2i(12, 1))].capture = 5
	hq.buildings[hq.building_at(Vector2i(12, 1))].capturer = int(hq.units[raider].id)
	hq.move_unit(raider, Vector2i(12, 1))
	t.check(hq.capture(raider) == "captured" and hq.state == "over" and hq.winner == 0 and hq.reason == "hq", "taking their headquarters wins")

	# Saves.
	var mid := fresh()
	mid.move_unit(mid.unit_at(Vector2i(1, 10)), Vector2i(1, 8))
	mid.capture(mid.unit_at(Vector2i(1, 8)))
	mid.power[0] = 7
	var saved: Dictionary = JSON.parse_string(JSON.stringify(mid.to_dict()))
	t.check(Battle.valid_save(saved), "a save is valid")
	var loaded := fresh()
	loaded.from_dict(saved)
	t.check(JSON.stringify(loaded.to_dict()) == JSON.stringify(mid.to_dict()), "a saved battle loads exactly as it was")
	t.check(not Battle.valid_save({"units": "nope"}) and not Battle.valid_save(null), "junk isn't a save")
	var broken: Dictionary = saved.duplicate(true)
	broken.units[0].erase("cell")
	t.check(not Battle.valid_save(broken), "a unit without a cell isn't a save")
	var short: Dictionary = saved.duplicate(true)
	short.scrap = [5]
	t.check(not Battle.valid_save(short), "nor is a save with one side's scrap")
	var odd_guard: Dictionary = saved.duplicate(true)
	odd_guard["guarded"] = ["yes", 0]
	t.check(not Battle.valid_save(odd_guard), "nor one whose Bulwark flags aren't flags")
	odd_guard["guarded"] = [true, 0]
	t.check(Battle.valid_save(odd_guard), "(true or a number is fine)")
	# Saved mid-move (leaving while a unit was on its way): the move is taken back.
	var half := fresh()
	half.move_unit(half.unit_at(Vector2i(2, 11)), Vector2i(4, 9))
	var half_loaded := fresh()
	half_loaded.from_dict(JSON.parse_string(JSON.stringify(half.to_dict())))
	var back := half_loaded.unit_at(Vector2i(2, 11))
	t.check(back >= 0 and half_loaded.can_move(back), "a unit saved mid-move is back where it started, free to move")
	saved.version = 99
	t.check(not Battle.valid_save(saved), "a save from a newer version is refused")

	new_units(t)
	commanders(t)


## The 1.0 units: lancer, flyer, mender and siege walker.
func new_units(t) -> void:
	# Flyers: every tile costs 1, water too, and height and cliffs don't matter.
	# x:          0123456
	var sky_tiles := ["..~~.#.", "...:...", "......."]
	var sky_hills := ["0000020", "0300000", "0000000"]
	var sky := tiny(sky_tiles, sky_hills, [["flyer", 0, Vector2i(0, 0)], ["scavenger", 0, Vector2i(1, 0)]])
	var fly := sky.unit_at(Vector2i(0, 0))
	t.check(sky.is_air(fly) and not sky.is_air(sky.unit_at(Vector2i(1, 0))), "a flyer is an air unit; a scavenger isn't")
	t.check(sky.step_cost("flyer", Vector2i(1, 0), Vector2i(2, 0)) == 1 and sky.step_cost("scavenger", Vector2i(1, 0), Vector2i(2, 0)) == 0, "a flyer crosses water for 1; a scavenger can't")
	t.check(sky.step_cost("flyer", Vector2i(0, 1), Vector2i(1, 1)) == 1 and sky.step_cost("scavenger", Vector2i(0, 1), Vector2i(1, 1)) == 0, "a flyer goes up a three-level cliff for 1; a scavenger can't")
	t.check(sky.step_cost("flyer", Vector2i(1, 1), Vector2i(2, 1)) == 1, "and down it for 1")
	t.check(sky.step_cost("flyer", Vector2i(2, 1), Vector2i(3, 1)) == 1 and sky.step_cost("scout", Vector2i(2, 1), Vector2i(3, 1)) == 3, "rubble costs a flyer 1 (wheels 3)")
	t.check(sky.step_cost("flyer", Vector2i(4, 0), Vector2i(5, 0)) == 1 and sky.step_cost("scout", Vector2i(4, 1), Vector2i(5, 1)) == 1 and sky.step_cost("brawler", Vector2i(4, 0), Vector2i(5, 0)) == 0, "a flyer enters raised ruins for 1, where treads can't")
	var fly_reach := sky.reach(fly)
	t.check(fly_reach.has(Vector2i(2, 0)) and int(fly_reach[Vector2i(2, 0)][0]) == 2 and fly_reach.has(Vector2i(3, 0)), "a flyer can stop over water")
	t.check(fly_reach.has(Vector2i(4, 0)) and int(fly_reach[Vector2i(4, 0)][0]) == 4, "it crosses the water in a straight line for 4")
	t.check(fly_reach.has(Vector2i(5, 0)) and int(fly_reach[Vector2i(5, 0)][0]) == 5, "and lands on ruins two levels up for 5")
	t.check(fly_reach.values().all(func(v: Array) -> bool: return int(v[0]) <= 6) and not fly_reach.has(Vector2i(6, 2)), "no further than its 6 points")
	var walk_reach := sky.reach(sky.unit_at(Vector2i(1, 0)))
	t.check(not walk_reach.keys().any(func(c: Vector2i) -> bool: return sky.tile(c) == "~"), "the scavenger beside it still can't walk on water")
	var cliff := tiny(sky_tiles, sky_hills, [["flyer", 0, Vector2i(0, 1)], ["scavenger", 0, Vector2i(0, 0)]])
	var c_fly := cliff.unit_at(Vector2i(0, 1))
	t.check(int(cliff.reach(c_fly)[Vector2i(2, 1)][0]) == 2, "a flyer goes straight over the hill for 2")
	t.check(not cliff.reach(cliff.unit_at(Vector2i(0, 0))).has(Vector2i(1, 1)), "where a scavenger can't climb")
	t.check(cliff.move_unit(c_fly, Vector2i(2, 0)) == "moved" and cliff.units[c_fly].cell == Vector2i(2, 0) and cliff.tile(Vector2i(2, 0)) == "~", "a flyer moves out over the water")
	t.check(cliff.undo_move(c_fly) == "undone" and cliff.units[c_fly].cell == Vector2i(0, 1), "and the move can be taken back")
	var blocked := flat(5, 3, [["flyer", 0, Vector2i(0, 0)], ["scavenger", 1, Vector2i(1, 0)], ["scavenger", 1, Vector2i(0, 1)]])
	t.check(blocked.reach(blocked.unit_at(Vector2i(0, 0))).size() == 1, "enemies still block a flyer's way")

	# Flyers get no cover or height defence; ground units still do, flyers or not.
	var perch := tiny(sky_tiles, sky_hills, [["lancer", 0, Vector2i(4, 0)], ["flyer", 1, Vector2i(5, 0)]])
	var lance := perch.unit_at(Vector2i(4, 0))
	var perched := perch.unit_at(Vector2i(5, 0))
	t.check(perch.tile(Vector2i(5, 0)) == "#" and perch.level(Vector2i(5, 0)) == 2, "(the perch is ruins two levels up)")
	t.check(perch.cover(perched, Vector2i(5, 0), Vector2i(4, 0)) == 0.0 and is_equal_approx(perch.defence(Vector2i(5, 0), Vector2i(4, 0)), 0.55), "a flyer in high ruins gets no cover, where the ground there gives 55%")
	var pf2 := perch.forecast(lance, perched, Vector2i(4, 0))
	t.check(int(pf2.damage) == 7 and float(pf2.defence) == 0.0, "a lancer takes its full 7 off a flyer in high ruins")
	var dug := tiny(sky_tiles, sky_hills, [["lancer", 0, Vector2i(4, 0)], ["scavenger", 1, Vector2i(5, 0)]])
	var df := dug.forecast(dug.unit_at(Vector2i(4, 0)), dug.unit_at(Vector2i(5, 0)), Vector2i(4, 0))
	t.check(int(df.damage) == roundi(4.5 * 0.45) and is_equal_approx(float(df.defence), 0.55), "a scavenger there gets 55%: the lancer takes only 2")
	var strafe := tiny(sky_tiles, sky_hills, [["flyer", 0, Vector2i(4, 0)], ["scavenger", 1, Vector2i(5, 0)]])
	var sf := strafe.forecast(strafe.unit_at(Vector2i(4, 0)), strafe.unit_at(Vector2i(5, 0)), Vector2i(4, 0))
	t.check(is_equal_approx(float(sf.defence), 0.55) and int(sf.damage) == roundi(6.0 * 0.45), "a ground unit keeps its cover and height against a flyer")
	var low := flat(5, 3, [["commander", 0, Vector2i(1, 1)], ["flyer", 1, Vector2i(2, 1)]])
	var lf := low.forecast(low.unit_at(Vector2i(1, 1)), low.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(lf.damage) == 3 and float(lf.defence) == 0.0, "a flyer on open ground gets no 10% either (commander takes its full 3)")
	t.check(int(lf.counter) == roundi(3.0 * 0.7 * 0.9) and is_equal_approx(float(lf.counter_defence), 0.1), "and the flyer at 7 hits back at the grounded commander through its 10%")

	# Who can hit a flyer: lancers (flak), flyers and commanders; nobody else.
	for type: String in unit_types():
		var ranged := bool(DB.rules().units.filter(func(u: Dictionary) -> bool: return str(u.id) == type)[0].get("ranged", false))
		var at := Vector2i(4, 1) if ranged else Vector2i(2, 1)
		var air := flat(7, 3, [[type, 0, Vector2i(1, 1)], ["flyer", 1, at]])
		var shooter := air.unit_at(Vector2i(1, 1))
		var can := ["lancer", "flyer", "commander"].has(type)
		t.check(air.can_hit(type, "flyer") == can and air.targets_from(shooter, Vector2i(1, 1)).has(air.unit_at(at)) == can, "a %s %s target a flyer" % [type, "can" if can else "can't"])
		if not can:
			air.move_unit(shooter, Vector2i(1, 1))
			t.check(air.attack(shooter, air.unit_at(at)) != "attacked" and air.units[air.unit_at(at)].hp == 10, "and a %s's attack on one is refused" % type)
	# Who can hit a mender: everyone but another mender; a mender hits nobody.
	for type: String in unit_types():
		var ranged := bool(DB.rules().units.filter(func(u: Dictionary) -> bool: return str(u.id) == type)[0].get("ranged", false))
		var at := Vector2i(4, 1) if ranged else Vector2i(2, 1)
		var med := flat(7, 3, [[type, 0, Vector2i(1, 1)], ["mender", 1, at]])
		var can := type != "mender"
		t.check(med.targets_from(med.unit_at(Vector2i(1, 1)), Vector2i(1, 1)).has(med.unit_at(at)) == can, "a %s %s target a mender" % [type, "can" if can else "can't"])
	for type: String in unit_types():
		t.check(not flat(3, 3, []).can_hit("mender", type), "a mender can't attack a %s" % type)
	var pacifist := flat(5, 3, [["mender", 0, Vector2i(1, 1)], ["scavenger", 1, Vector2i(2, 1)], ["artillery", 1, Vector2i(1, 0)]])
	var pac := pacifist.unit_at(Vector2i(1, 1))
	t.check(pacifist.targets_from(pac, Vector2i(1, 1)).is_empty(), "a mender has no targets even with enemies beside it")
	pacifist.move_unit(pac, Vector2i(1, 1))
	t.check(pacifist.attack(pac, pacifist.unit_at(Vector2i(2, 1))) != "attacked" and pacifist.units[pacifist.unit_at(Vector2i(2, 1))].hp == 10, "and its attack is refused")

	# Counters respect can_hit.
	var nip := flat(5, 3, [["flyer", 0, Vector2i(1, 1)], ["scout", 1, Vector2i(2, 1)]])
	var nf := nip.forecast(nip.unit_at(Vector2i(1, 1)), nip.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(nf.damage) == 5 and int(nf.target_hp) == 5 and int(nf.counter) == 0, "a scout hit by a flyer (for 5) can't hit back")
	var flak := flat(5, 3, [["flyer", 0, Vector2i(1, 1)], ["lancer", 1, Vector2i(2, 1)]])
	var ff := flak.forecast(flak.unit_at(Vector2i(1, 1)), flak.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(ff.damage) == 3 and int(ff.counter) == roundi(7.0 * 0.7) and int(ff.attacker_hp) == 5, "a lancer hit by a flyer (for 3) hits back at 7 for 5, no cover for the flyer")
	flak.move_unit(flak.unit_at(Vector2i(1, 1)), Vector2i(1, 1))
	t.check(flak.attack(flak.unit_at(Vector2i(1, 1)), flak.unit_at(Vector2i(2, 1))) == "attacked" and flak.units[flak.unit_at(Vector2i(1, 1))].hp == 5 and flak.units[flak.unit_at(Vector2i(2, 1))].hp == 7, "and that's what happens")
	var heavy := flat(5, 3, [["flyer", 0, Vector2i(1, 1)], ["brawler", 1, Vector2i(2, 1)]])
	t.check(int(heavy.forecast(heavy.unit_at(Vector2i(1, 1)), heavy.unit_at(Vector2i(2, 1)), Vector2i(1, 1)).counter) == 0, "a brawler can't hit back at a flyer either")
	var dogfight := flat(5, 3, [["flyer", 0, Vector2i(1, 1)], ["flyer", 1, Vector2i(2, 1)]])
	var dff := dogfight.forecast(dogfight.unit_at(Vector2i(1, 1)), dogfight.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(dff.damage) == 5 and int(dff.counter) == roundi(5.0 * 0.5), "flyers fight flyers with no cover on either side")
	var mug := flat(5, 3, [["scout", 0, Vector2i(1, 1)], ["mender", 1, Vector2i(2, 1)]])
	var mf := mug.forecast(mug.unit_at(Vector2i(1, 1)), mug.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(mf.damage) == roundi(6.0 * 0.9) and int(mf.counter) == 0 and int(mf.attacker_hp) == 10, "a mender never hits back")
	var stab := flat(5, 3, [["lancer", 0, Vector2i(1, 1)], ["brawler", 1, Vector2i(2, 1)]])
	var stf := stab.forecast(stab.unit_at(Vector2i(1, 1)), stab.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(stf.damage) == roundi(7.5 * 0.9) and int(stf.counter) == roundi(6.0 * 0.3 * 0.9), "a lancer breaks a brawler (7) and takes 2 back")

	# The forecast is exactly what attack() does, for every pairing that can fight, with a
	# hurt attacker against a defender in raised ruins (the ranged ones from 3 away).
	var ring_tiles := [".........", "..#.#....", "........."]
	var ring_hills := ["000000000", "001010000", "000000000"]
	var pairs := 0
	for a_type: String in unit_types():
		var ranged := bool(DB.rules().units.filter(func(u: Dictionary) -> bool: return str(u.id) == a_type)[0].get("ranged", false))
		var at := Vector2i(4, 1) if ranged else Vector2i(2, 1)
		for d_type: String in unit_types():
			var arena := tiny(ring_tiles, ring_hills, [[a_type, 0, Vector2i(1, 1)], [d_type, 1, at]])
			var ai_ := arena.unit_at(Vector2i(1, 1))
			var di := arena.unit_at(at)
			if not arena.can_hit(a_type, d_type):
				t.check(not arena.targets_from(ai_, Vector2i(1, 1)).has(di), "a %s can't target a %s (0 damage)" % [a_type, d_type])
				continue
			pairs += 1
			arena.units[ai_].hp = 7
			arena.units[di].hp = 8
			var fc := arena.forecast(ai_, di, Vector2i(1, 1))
			var no_counter := ranged or arena.is_ranged(di) or not arena.can_hit(d_type, a_type)
			if no_counter and int(fc.counter) != 0:
				t.check(false, "a %s attacking a %s takes no counter" % [a_type, d_type])
			if arena.is_air(di) and float(fc.defence) != 0.0:
				t.check(false, "a flyer defending gets no cover (against a %s)" % a_type)
			arena.move_unit(ai_, Vector2i(1, 1))
			var res := arena.attack(ai_, di)
			var a_now := arena.unit_at(Vector2i(1, 1))
			var d_now := arena.unit_at(at)
			var ok := res == "attacked" \
				and (d_now < 0 if bool(fc.kills) else (d_now >= 0 and int(arena.units[d_now].hp) == int(fc.target_hp))) \
				and (a_now < 0 if bool(fc.dies) else (a_now >= 0 and int(arena.units[a_now].hp) == int(fc.attacker_hp)))
			if not ok:
				t.check(false, "the forecast is exactly what happens: %s attacking %s" % [a_type, d_type])
	t.check(pairs == 9 * 9 - 9 - 5, "every pairing that can fight was tried (all but the mender's 9 and 5 more against flyers)")

	# Siege walker: 3-5 tiles, 6 from high ground, not after moving, never trades blows.
	var line := flat(10, 3, [["siege", 0, Vector2i(0, 0)], ["scout", 1, Vector2i(1, 0)], ["scout", 1, Vector2i(2, 0)], ["scout", 1, Vector2i(3, 0)], ["scout", 1, Vector2i(5, 0)], ["scout", 1, Vector2i(6, 0)]])
	var siege := line.unit_at(Vector2i(0, 0))
	var st := line.targets_from(siege, Vector2i(0, 0))
	t.check(not st.has(line.unit_at(Vector2i(1, 0))) and not st.has(line.unit_at(Vector2i(2, 0))), "a siege walker can't hit 1 or 2 away")
	t.check(st.has(line.unit_at(Vector2i(3, 0))) and st.has(line.unit_at(Vector2i(5, 0))), "it hits 3 and 5 away")
	t.check(not st.has(line.unit_at(Vector2i(6, 0))), "but not 6 on level ground")
	var sfc := line.forecast(siege, line.unit_at(Vector2i(5, 0)), Vector2i(0, 0))
	t.check(int(sfc.damage) == roundi(7.0 * 0.9) and int(sfc.counter) == 0, "it takes 6 off a scout 5 away, and nobody hits back")
	var tower := tiny([".........", ".........", "........."], ["000000000", "100000000", "000000000"],
		[["siege", 0, Vector2i(0, 1)], ["scout", 1, Vector2i(2, 1)], ["scout", 1, Vector2i(3, 1)], ["scout", 1, Vector2i(6, 1)], ["scout", 1, Vector2i(7, 1)]])
	var tw := tower.unit_at(Vector2i(0, 1))
	var tt := tower.targets_from(tw, Vector2i(0, 1))
	t.check(tt.has(tower.unit_at(Vector2i(6, 1))) and not tt.has(tower.unit_at(Vector2i(7, 1))), "from high ground it reaches 6, not 7")
	t.check(tt.has(tower.unit_at(Vector2i(3, 1))) and not tt.has(tower.unit_at(Vector2i(2, 1))), "and still not closer than 3")
	var walk := flat(10, 3, [["siege", 0, Vector2i(0, 0)], ["brawler", 1, Vector2i(4, 0)]])
	var sw := walk.unit_at(Vector2i(0, 0))
	t.check(walk.move_unit(sw, Vector2i(1, 0)) == "moved" and walk.targets_from(sw, Vector2i(1, 0)).is_empty(), "a siege walker can't fire after moving")
	t.check(walk.attack(sw, walk.unit_at(Vector2i(4, 0))) != "attacked" and walk.units[walk.unit_at(Vector2i(4, 0))].hp == 10, "its attack is refused")
	t.check(walk.undo_move(sw) == "undone" and walk.move_unit(sw, Vector2i(0, 0)) == "moved" and walk.attack(sw, walk.unit_at(Vector2i(4, 0))) == "attacked", "taken back and staying put, it fires")
	var rush := flat(5, 3, [["brawler", 0, Vector2i(1, 1)], ["siege", 1, Vector2i(2, 1)]])
	var rf := rush.forecast(rush.unit_at(Vector2i(1, 1)), rush.unit_at(Vector2i(2, 1)), Vector2i(1, 1))
	t.check(int(rf.damage) == roundi(7.5 * 0.9) and int(rf.counter) == 0, "a siege walker caught up close can't hit back")
	var skyward := flat(10, 3, [["siege", 0, Vector2i(0, 0)], ["flyer", 1, Vector2i(4, 0)]])
	t.check(skyward.targets_from(skyward.unit_at(Vector2i(0, 0)), Vector2i(0, 0)).is_empty(), "nor can it shoot at a flyer")

	# Menders: at the start of their side's turn, +2 to each friend beside them.
	#   (0,1) our scav    (2,1) our scav
	#   (0,2) THEIR mender (1,2) their scav (2,2) OUR mender (3,2) our brawler
	#                                       (2,3) our scout    (3,3) our scav (diagonal)
	#                                       (2,4) our scav (two away)
	var ward := flat(7, 5, [["mender", 0, Vector2i(2, 2)], ["scavenger", 0, Vector2i(2, 1)], ["brawler", 0, Vector2i(3, 2)],
		["scout", 0, Vector2i(2, 3)], ["scavenger", 0, Vector2i(3, 3)], ["scavenger", 0, Vector2i(2, 4)], ["scavenger", 0, Vector2i(0, 1)],
		["scavenger", 1, Vector2i(1, 2)], ["mender", 1, Vector2i(0, 2)]])
	var hp_at := func(c: Vector2i) -> int: return int(ward.units[ward.unit_at(c)].hp)
	for c: Vector2i in [Vector2i(2, 2), Vector2i(2, 1), Vector2i(3, 3), Vector2i(2, 4), Vector2i(0, 1), Vector2i(1, 2)]:
		ward.units[ward.unit_at(c)].hp = 5
	ward.units[ward.unit_at(Vector2i(3, 2))].hp = 9
	ward.events = []
	ward.end_turn()
	var their_repairs := ward.events.filter(func(e: Dictionary) -> bool: return e.kind == "repaired")
	t.check(hp_at.call(Vector2i(1, 2)) == 7 and their_repairs.size() == 1, "their mender mends their scavenger at the start of their turn")
	t.check(hp_at.call(Vector2i(0, 1)) == 5, "but not our unit beside it")
	t.check(hp_at.call(Vector2i(2, 1)) == 5 and hp_at.call(Vector2i(3, 2)) == 9, "and ours mend nothing on their turn")
	ward.events = []
	ward.end_turn()
	t.check(hp_at.call(Vector2i(2, 1)) == 7, "our mender mends a unit beside it by 2 at the start of our turn")
	t.check(hp_at.call(Vector2i(3, 2)) == 10, "up to full health, no more")
	t.check(hp_at.call(Vector2i(2, 3)) == 10, "a unit at full health stays at 10")
	t.check(hp_at.call(Vector2i(2, 2)) == 5, "a mender doesn't mend itself")
	t.check(hp_at.call(Vector2i(3, 3)) == 5 and hp_at.call(Vector2i(2, 4)) == 5, "diagonal or two away isn't beside it")
	t.check(hp_at.call(Vector2i(1, 2)) == 7, "an enemy beside our mender isn't mended")
	t.check(hp_at.call(Vector2i(0, 1)) == 5, "and theirs did nothing on our turn")
	var repairs := ward.events.filter(func(e: Dictionary) -> bool: return e.kind == "repaired")
	var by_id := {}
	for e: Dictionary in repairs:
		by_id[int(e.unit)] = e
	var scav_id := int(ward.units[ward.unit_at(Vector2i(2, 1))].id)
	var brawler_id := int(ward.units[ward.unit_at(Vector2i(3, 2))].id)
	t.check(repairs.size() == 2 and by_id.has(scav_id) and by_id.has(brawler_id), "one \"repaired\" event for each unit mended, none for the rest")
	t.check(by_id.has(scav_id) and int(by_id[scav_id].amount) == 2 and by_id[scav_id].cell == Vector2i(2, 1), "the event says who, where and how much (2)")
	t.check(by_id.has(brawler_id) and int(by_id[brawler_id].amount) == 1, "a mend capped at full health says 1")
	var turn_at := ward.events.find_custom(func(e: Dictionary) -> bool: return e.kind == "turn")
	t.check(turn_at >= 0 and ward.events.find_custom(func(e: Dictionary) -> bool: return e.kind == "repaired") > turn_at, "repairs come after the turn starts")
	# Two menders stack, and mend each other.
	var pair := flat(7, 5, [["mender", 0, Vector2i(1, 0)], ["mender", 0, Vector2i(3, 0)], ["scavenger", 0, Vector2i(2, 0)],
		["mender", 0, Vector2i(1, 2)], ["mender", 0, Vector2i(2, 2)]])
	pair.units[pair.unit_at(Vector2i(2, 0))].hp = 3
	pair.units[pair.unit_at(Vector2i(1, 2))].hp = 5
	pair.units[pair.unit_at(Vector2i(2, 2))].hp = 5
	pair.end_turn()
	pair.end_turn()
	t.check(int(pair.units[pair.unit_at(Vector2i(2, 0))].hp) == 7, "a unit between two menders gets 4")
	t.check(int(pair.units[pair.unit_at(Vector2i(1, 2))].hp) == 7 and int(pair.units[pair.unit_at(Vector2i(2, 2))].hp) == 7, "two menders side by side mend each other")
	pair.units[pair.unit_at(Vector2i(2, 0))].hp = 9
	pair.end_turn()
	pair.end_turn()
	t.check(int(pair.units[pair.unit_at(Vector2i(2, 0))].hp) == 10, "two menders together still stop at 10")
	# A mender mends a flyer too, and nothing happens once the battle is over.
	var tend := flat(5, 3, [["mender", 0, Vector2i(1, 1)], ["flyer", 0, Vector2i(2, 1)]])
	tend.units[tend.unit_at(Vector2i(2, 1))].hp = 4
	tend.end_turn()
	tend.end_turn()
	t.check(int(tend.units[tend.unit_at(Vector2i(2, 1))].hp) == 6, "a mender mends a flyer beside it")

	# Saves with the new units: a flyer over water, a hurt lancer beside a mender, a siege walker.
	var kit := with_units([["flyer", 0, Vector2i(0, 6)], ["mender", 0, Vector2i(5, 5)], ["lancer", 0, Vector2i(5, 4)],
		["siege", 1, Vector2i(8, 2)], ["mender", 1, Vector2i(9, 2)], ["lancer", 1, Vector2i(10, 2)]])
	t.check(kit.tile(Vector2i(0, 6)) == "~", "(the flyer is over Outpost's river)")
	kit.units[kit.unit_at(Vector2i(0, 6))].hp = 6
	kit.units[kit.unit_at(Vector2i(5, 4))].hp = 4
	kit.units[kit.unit_at(Vector2i(10, 2))].hp = 3
	kit.wait(kit.unit_at(Vector2i(5, 5)))
	var kit_saved: Dictionary = JSON.parse_string(JSON.stringify(kit.to_dict()))
	t.check(Battle.valid_save(kit_saved), "a save with flyers, menders, lancers and siege walkers is valid")
	var kit_loaded := fresh()
	kit_loaded.from_dict(kit_saved)
	t.check(JSON.stringify(kit_loaded.to_dict()) == JSON.stringify(kit.to_dict()), "and loads exactly as it was")
	var k_fly := kit_loaded.unit_at(Vector2i(0, 6))
	t.check(k_fly >= 0 and str(kit_loaded.units[k_fly].type) == "flyer" and kit_loaded.is_air(k_fly) and kit_loaded.units[k_fly].hp == 6, "the flyer is still over the water, hurt")
	t.check(kit_loaded.reach(k_fly).keys().any(func(c: Vector2i) -> bool: return c != Vector2i(0, 6) and kit_loaded.tile(c) == "~"), "and still flies over it")
	t.check(kit_loaded.unit_at(Vector2i(8, 2)) >= 0 and kit_loaded.is_ranged(kit_loaded.unit_at(Vector2i(8, 2))), "the siege walker loads as a ranged unit")
	kit_loaded.end_turn()
	t.check(int(kit_loaded.units[kit_loaded.unit_at(Vector2i(10, 2))].hp) == 5, "their mender keeps mending after loading")
	kit_loaded.end_turn()
	t.check(int(kit_loaded.units[kit_loaded.unit_at(Vector2i(5, 4))].hp) == 6, "and so does ours")
	var odd: Dictionary = kit_saved.duplicate(true)
	odd.units[0].type = "zeppelin"
	t.check(Battle.valid_save(odd), "a unit of an unknown type doesn't spoil the save")
	var odd_loaded := fresh()
	odd_loaded.from_dict(odd)
	t.check(odd_loaded.units.size() == kit.units.size() - 1, "it is left out on loading")


func _hp(b: Battle, c: Vector2i) -> int:
	var i := b.unit_at(c)
	return int(b.units[i].hp) if i >= 0 else -1


func _kinds(b: Battle, kind: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return str(e.kind) == kind)


## 0.4: commanders, their abilities by rank, battle options, per-map data and saves.
func commanders(t) -> void:
	var rules := DB.rules()
	for id: String in ["vell", "mira", "okon", "brann", "grist"]:
		var c: Dictionary = rules.commanders.get(id, {})
		t.check(c.has("name") and c.has("ability") and c.has("ability_name") and int(c.get("charge", 0)) > 0 and str(c.get("about", "")) != "", "%s has a name, ability, charge and about" % id)
	t.check(str(rules.commanders.grist.ability) == "overclock" and str(rules.commanders.grist.ability_name) == "Scrap Rush", "Grist's Scrap Rush is an Overclock")

	# Charge: 15% less per rank above 1, rounded.
	var charges := {"vell": [20, 17, 14], "mira": [18, 15, 13], "okon": [24, 20, 17], "brann": [20, 17, 14], "grist": [22, 19, 15]}
	for id: String in charges:
		for rank: int in [1, 2, 3]:
			var cb := flat(5, 3, [], {"commanders": [id, id], "ranks": [rank, 1]})
			t.check(cb.charge_needed(0) == int(charges[id][rank - 1]) and int(cb.ability(0).charge) == cb.charge_needed(0) and int(cb.ability(0).rank) == rank,
				"%s at rank %d needs %d charge (got %d)" % [id, rank, int(charges[id][rank - 1]), cb.charge_needed(0)])
	var cap := flat(5, 3, [["brawler", 0, Vector2i(1, 1)], ["scout", 1, Vector2i(2, 1)]], {"ranks": [3, 1]})
	cap.power[0] = 13
	cap.move_unit(cap.unit_at(Vector2i(1, 1)), Vector2i(1, 1))
	cap.attack(cap.unit_at(Vector2i(1, 1)), cap.unit_at(Vector2i(2, 1)))
	t.check(cap.power[0] == 14 and cap.ability_ready(0), "a rank 3 meter fills at 14 and is ready")

	# Options.
	var opt := Battle.new()
	opt.setup(DB.map("outpost"), rules, {"commanders": ["mira", "okon"], "ranks": [3, 2], "mission": "m02"})
	t.check(opt.commanders == ["mira", "okon"] and opt.ranks == [3, 2] and opt.mission == "m02", "setup() takes commanders, ranks and the mission")
	t.check(opt.unit_name(opt.commander_of(0)) == "Mira", "the commander unit is named for the chosen commander")
	var odd := Battle.new()
	odd.setup(DB.map("outpost"), rules, {"commanders": ["nobody", "brann"], "ranks": [7, 0]})
	t.check(odd.commanders == ["vell", "brann"] and odd.ranks == [3, 1], "an unknown commander keeps the map's; ranks are kept to 1-3")
	var plain := fresh()
	t.check(plain.commanders == ["vell", "grist"] and plain.ranks == [1, 1] and plain.mission == "", "without options: the map's commanders at rank 1, no mission")
	t.check(plain.buildable() == rules.buildable and plain.starting_scrap == [20, 20], "and the rules' factory list and starting scrap")

	# A map's own factory list and starting scrap.
	var m: Dictionary = DB.map("outpost").duplicate(true)
	m["buildable"] = ["scavenger", "scout", "zeppelin"]
	m["starting_scrap"] = [5, 70]
	var own := Battle.new()
	own.setup(m, rules)
	t.check(own.buildable() == ["scavenger", "scout"], "a map's buildable list is used (unknown types left out)")
	t.check(own.scrap[0] == 5 + own.income(0) and own.scrap[1] == 70 and own.starting_scrap == [5, 70], "a map's starting scrap: 5 for you (plus income), 70 for the enemy")
	own.scrap[0] = 200
	var fac := own.building_at(Vector2i(3, 12))
	t.check(own.build(fac, "brawler") != "built" and own.unit_at(Vector2i(3, 12)) < 0 and own.scrap[0] == 200, "a unit not on the map's list can't be built")
	t.check(own.build(fac, "scout") == "built", "one on it can")

	# Overclock: +2 move at rank 1, +1 a rank above.
	for rank: int in [1, 2, 3]:
		var oc := flat(12, 3, [["scout", 0, Vector2i(1, 1)]], {"ranks": [rank, 1]})
		oc.power[0] = oc.charge_needed(0)
		var sc := oc.unit_at(Vector2i(1, 1))
		t.check(oc.use_ability(0) == "used" and oc.move_points(sc) == 6 + 2 + (rank - 1) and oc.boosted[0], "Overclock at rank %d: a scout moves %d" % [rank, 7 + rank])
		t.check(not oc.ability_ready(0), "and it can't be used twice")
		oc.end_turn()
		t.check(oc.move_points(sc) == 6, "it's over when the turn ends")
	var rush := flat(12, 3, [["scout", 1, Vector2i(5, 1)]])
	rush.end_turn()
	rush.power[1] = 22
	t.check(rush.use_ability(1) == "used" and rush.move_points(rush.unit_at(Vector2i(5, 1))) == 8, "Grist's Scrap Rush gives the enemy 2 more move")

	# Patchwork: every unit of yours mends 3 (+1 a rank), up to full; one event each.
	for rank: int in [1, 2, 3]:
		var pw := flat(7, 3, [["scavenger", 0, Vector2i(1, 1)], ["brawler", 0, Vector2i(2, 1)], ["scout", 0, Vector2i(3, 1)], ["flyer", 0, Vector2i(4, 1)],
			["scavenger", 1, Vector2i(6, 1)]], {"commanders": ["mira", "grist"], "ranks": [rank, 1]})
		pw.units[pw.unit_at(Vector2i(1, 1))].hp = 2
		pw.units[pw.unit_at(Vector2i(2, 1))].hp = 9
		pw.units[pw.unit_at(Vector2i(4, 1))].hp = 5
		pw.units[pw.unit_at(Vector2i(6, 1))].hp = 3
		pw.power[0] = pw.charge_needed(0)
		pw.events = []
		var v := pw.version
		var mend := 3 + rank - 1
		t.check(pw.use_ability(0) == "used" and pw.version > v and pw.power[0] == 0, "Patchwork (rank %d) is used" % rank)
		t.check(_hp(pw, Vector2i(1, 1)) == 2 + mend and _hp(pw, Vector2i(4, 1)) == 5 + mend, "rank %d mends %d" % [rank, mend])
		t.check(_hp(pw, Vector2i(2, 1)) == 10 and _hp(pw, Vector2i(3, 1)) == 10, "up to full, no more")
		t.check(_hp(pw, Vector2i(6, 1)) == 3, "the enemy isn't mended")
		var rep := _kinds(pw, "repaired")
		var amounts := {}
		for e: Dictionary in rep:
			amounts[int(e.unit)] = int(e.amount)
			if not (e.has("cell") and e.cell == pw.units[pw.unit_by_id(int(e.unit))].cell):
				t.check(false, "a repaired event says where")
		t.check(rep.size() == 3 and amounts.get(int(pw.units[pw.unit_at(Vector2i(2, 1))].id), 0) == 1, "one \"repaired\" event per mended unit (3), the capped one says 1")
		t.check(str(pw.events[0].kind) == "ability" and str(pw.events[0].ability) == "patchwork" and not pw.boosted[0], "after the ability event; nothing lasts")
		t.check(not pw.ability_ready(0), "and the meter is empty")

	# Barrage: enemies within 3 tiles of Okon take 2 (+1 a rank), never below 1 hp.
	for rank: int in [1, 2, 3]:
		var hit := 2 + rank - 1
		var bb := flat(9, 5, [["commander", 0, Vector2i(2, 2)], ["brawler", 1, Vector2i(3, 2)], ["scout", 1, Vector2i(2, 4)], ["flyer", 1, Vector2i(4, 3)],
			["scavenger", 1, Vector2i(5, 2)], ["lancer", 1, Vector2i(5, 4)], ["scavenger", 0, Vector2i(1, 2)], ["commander", 1, Vector2i(8, 4)]],
			{"commanders": ["okon", "grist"], "ranks": [rank, 1]})
		bb.units[bb.unit_at(Vector2i(2, 4))].hp = 2    # left at 1
		bb.units[bb.unit_at(Vector2i(4, 3))].hp = 1    # can't go lower: not hit
		bb.power[0] = bb.charge_needed(0)
		bb.events = []
		var enemy_power: int = bb.power[1]
		t.check(bb.use_ability(0) == "used", "Barrage (rank %d) is used" % rank)
		t.check(_hp(bb, Vector2i(3, 2)) == 10 - hit and _hp(bb, Vector2i(5, 2)) == 10 - hit, "rank %d: enemies 1 and 3 tiles away take %d" % [rank, hit])
		t.check(_hp(bb, Vector2i(2, 4)) == 1 and _hp(bb, Vector2i(4, 3)) == 1, "it never kills: a unit at 2 is left at 1, one at 1 untouched")
		t.check(_hp(bb, Vector2i(5, 4)) == 10 and _hp(bb, Vector2i(8, 4)) == 10, "4 tiles away is out of reach")
		t.check(_hp(bb, Vector2i(1, 2)) == 10, "your own units aren't hit")
		var shots := _kinds(bb, "barrage")
		var ok := shots.size() == 3
		for e: Dictionary in shots:
			var i := bb.unit_by_id(int(e.unit))
			ok = ok and i >= 0 and e.cell == bb.units[i].cell and int(e.damage) == (1 if bb.units[i].cell == Vector2i(2, 4) else hit)
		t.check(ok, "one \"barrage\" event per enemy hit: unit, cell and damage (%s)" % [shots])
		t.check(bb.lost[1] == 0 and _kinds(bb, "destroyed").is_empty() and bb.state == "playing", "nothing is destroyed")
		t.check(bb.power[1] == enemy_power + hit * 2 + 1, "the damage taken charges the enemy's meter")
	var finish := flat(9, 5, [["commander", 0, Vector2i(2, 2)], ["commander", 1, Vector2i(4, 2)]], {"commanders": ["okon", "grist"], "ranks": [3, 1]})
	finish.units[finish.commander_of(1)].hp = 3
	finish.power[0] = finish.charge_needed(0)
	finish.use_ability(0)
	t.check(finish.state == "playing" and _hp(finish, Vector2i(4, 2)) == 1, "a Barrage leaves even their commander at 1, never ending the battle")

	# Bulwark: your units take 30% less damage (+5% a rank) until your next turn starts.
	for rank: int in [1, 2, 3]:
		var share := 0.3 + 0.05 * (rank - 1)
		var bw := flat(7, 3, [["scout", 0, Vector2i(1, 1)], ["brawler", 1, Vector2i(2, 1)], ["artillery", 1, Vector2i(4, 1)], ["lancer", 0, Vector2i(6, 1)]],
			{"commanders": ["brann", "grist"], "ranks": [rank, 1]})
		var sc := bw.unit_at(Vector2i(1, 1))
		var br := bw.unit_at(Vector2i(2, 1))
		var plain_dmg := int(bw.forecast(br, sc, Vector2i(2, 1)).damage)
		bw.power[0] = bw.charge_needed(0)
		t.check(bw.use_ability(0) == "used" and bw.guarded[0] and is_equal_approx(bw.guard(0), share) and is_equal_approx(bw.guard(1), 0.0), "Bulwark (rank %d): %d%% less" % [rank, roundi(share * 100)])
		# On your own turn: a counter on your unit is softened, and the forecast says so.
		var sf := bw.forecast(sc, br, Vector2i(1, 1))
		var expect := floori(8.5 * float(sf.target_hp) / 10.0 * 0.9 * (1.0 - share) + 0.5)
		t.check(int(sf.counter) == expect and is_equal_approx(float(sf.counter_guard), share), "the forecast shows the counter softened (%d)" % expect)
		bw.move_unit(sc, Vector2i(1, 1))
		bw.attack(sc, br)
		t.check(_hp(bw, Vector2i(1, 1)) == int(sf.attacker_hp) and _hp(bw, Vector2i(2, 1)) == int(sf.target_hp), "and attack() does exactly that")
		bw.end_turn()
		t.check(bw.guarded[0], "it lasts through the enemy's turn")
		# The enemy's turn: their hits are softened, the forecast is exact.
		var br2 := bw.unit_at(Vector2i(2, 1))
		var sc2 := bw.unit_at(Vector2i(1, 1))
		var ef := bw.forecast(br2, sc2, Vector2i(2, 1))
		var raw := 8.5 * float(bw.units[br2].hp) / 10.0 * 0.9
		t.check(int(ef.damage) == mini(floori(raw * (1.0 - share) + 0.5), int(bw.units[sc2].hp)) and is_equal_approx(float(ef.guard), share), "the enemy's forecast shows Bulwark's reduction")
		var counter_before: int = int(ef.counter)
		bw.move_unit(br2, Vector2i(2, 1))
		bw.attack(br2, sc2)
		var sc_now := bw.unit_at(Vector2i(1, 1))
		var br_now := bw.unit_at(Vector2i(2, 1))
		t.check((sc_now < 0) == bool(ef.kills) and (sc_now < 0 or int(bw.units[sc_now].hp) == int(ef.target_hp)) and (br_now < 0 or int(bw.units[br_now].hp) == int(ef.attacker_hp)), "and attack() matches it")
		t.check(counter_before == 0 or ef.counter_guard == 0.0, "their unit gets no Bulwark from the counter")
		var art := bw.unit_at(Vector2i(4, 1))
		var lan := bw.unit_at(Vector2i(6, 1))
		t.check(art >= 0 and lan >= 0, "(the artillery and lancer are there)")
		if art >= 0 and lan >= 0:
			var af := bw.forecast(art, lan, Vector2i(4, 1))
			var want := floori(8.5 * float(bw.units[art].hp) / 10.0 * 0.9 * (1.0 - share) + 0.5)
			bw.move_unit(art, Vector2i(4, 1))
			t.check(int(af.damage) == want and bw.attack(art, lan) == "attacked" and _hp(bw, Vector2i(6, 1)) == int(af.target_hp), "ranged hits are softened too (%d), as forecast" % want)
		bw.end_turn()
		t.check(not bw.guarded[0] and is_equal_approx(bw.guard(0), 0.0), "it ends when your next turn starts")
		t.check(plain_dmg > 0, "(without it the brawler hits)")
	# Without Bulwark the forecast still matches what happens (no guard).
	var nb := flat(5, 3, [["brawler", 0, Vector2i(1, 1)], ["scout", 1, Vector2i(2, 1)]])
	t.check(float(nb.forecast(nb.unit_at(Vector2i(1, 1)), nb.unit_at(Vector2i(2, 1)), Vector2i(1, 1)).guard) == 0.0, "no Bulwark, no reduction")

	# Saves keep all of it.
	var sv := Battle.new()
	var sm: Dictionary = DB.map("outpost").duplicate(true)
	sm["buildable"] = ["scavenger", "lancer"]
	sm["starting_scrap"] = [30, 60]
	sv.setup(sm, rules, {"commanders": ["brann", "grist"], "ranks": [2, 1], "mission": "m03"})
	sv.power[0] = sv.charge_needed(0)
	sv.use_ability(0)
	sv.power[1] = 9
	var data: Dictionary = JSON.parse_string(JSON.stringify(sv.to_dict()))
	t.check(Battle.valid_save(data) and int(data.version) == Battle.SAVE_VERSION, "a 0.4 save is valid")
	var back := Battle.new()
	back.setup(DB.map("outpost"), rules)
	back.from_dict(data)
	t.check(JSON.stringify(back.to_dict()) == JSON.stringify(sv.to_dict()), "and loads exactly as it was (onto a plain setup)")
	t.check(back.commanders == ["brann", "grist"] and back.ranks == [2, 1] and back.mission == "m03" and back.guarded[0] and back.boosted[0], "commanders, ranks, mission and Bulwark come back")
	t.check(back.buildable() == ["scavenger", "lancer"] and back.starting_scrap == [30, 60] and back.charge_needed(0) == 17, "and the factory list, starting scrap and rank's charge")
	# A 0.3 save (none of these fields) loads as before.
	var old: Dictionary = data.duplicate(true)
	for key: String in ["commanders", "ranks", "mission", "buildable", "starting_scrap", "guarded"]:
		old.erase(key)
	old.version = 1
	old.power = [7, 0]
	t.check(Battle.valid_save(old), "a 0.3 save is still valid")
	var legacy := fresh()
	legacy.from_dict(old)
	t.check(legacy.commanders == ["vell", "grist"] and legacy.ranks == [1, 1] and legacy.mission == "" and legacy.power == [7, 0], "and loads with the map's commanders at rank 1")
	t.check(legacy.buildable() == rules.buildable and legacy.guarded == [false, false] and legacy.units.size() == sv.units.size(), "the rules' factory list, no Bulwark, every unit")
	var resaved: Dictionary = JSON.parse_string(JSON.stringify(legacy.to_dict()))
	t.check(Battle.valid_save(resaved) and resaved.has("commanders") and resaved.has("ranks"), "and saves again in the new shape")
	for bad: Array in [["ranks", "x"], ["commanders", [1, 2]], ["mission", 5], ["buildable", [3]], ["starting_scrap", [1]], ["guarded", true]]:
		var broken: Dictionary = data.duplicate(true)
		broken[bad[0]] = bad[1]
		t.check(not Battle.valid_save(broken), "a save with a malformed %s isn't valid" % bad[0])
