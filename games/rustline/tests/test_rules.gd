extends RefCounted
## The battle's rules (scripts/rules/battle.gd) on the Outpost map and on small test
## setups: moving (costs, cliffs, other units), damage and the forecast, counters, ranged
## units and high ground, capturing, income, building, the commander's ability, undo, the
## ways a battle ends, and saves.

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
	t.check(not boost.ability_ready(1) and int(boost.ability(1).get("charge", 0)) == 0, "Grist has no ability in this battle")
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
	# Saved mid-move (leaving while a unit was on its way): the move is taken back.
	var half := fresh()
	half.move_unit(half.unit_at(Vector2i(2, 11)), Vector2i(4, 9))
	var half_loaded := fresh()
	half_loaded.from_dict(JSON.parse_string(JSON.stringify(half.to_dict())))
	var back := half_loaded.unit_at(Vector2i(2, 11))
	t.check(back >= 0 and half_loaded.can_move(back), "a unit saved mid-move is back where it started, free to move")
	saved.version = 99
	t.check(not Battle.valid_save(saved), "a save from a newer version is refused")
