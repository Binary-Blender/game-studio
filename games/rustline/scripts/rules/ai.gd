extends RefCounted
## The AI: plays a side through the same calls the board makes, one action at a time, so
## the game can animate each. It plays the enemy, and (as the walkthrough bot) the
## player's side too, proving a battle can be won (stack/07).
##
## Each action is the best one any ready unit has: every cell it can reach, scored for
## what it could do there (attack, capture, or just stand) against how much danger the
## cell is in next turn. Hits are worth the scrap they destroy, a commander far more;
## a commander keeps out of harm. Units head for their goals by the way they can really
## go (bridges, not the near bank); guns for a cell in range; menders for hurt friends.
## When no unit has anything left, it builds at its factories (the unit that best answers
## what the other side fields, or nothing, to afford a much better one next turn), then
## ends the turn. It never cheats: it knows only what the player sees.
##
## Abilities: Overclock with most of the army still to move; Patchwork once the side has
## lost a lot of health; Barrage when it would hurt three or more units or bring their hurt
## commander low; Bulwark at the end of a turn with many units under threat. An enemy
## Overclock that could be ready next turn widens that side's threat (its meter is shown).

const Battle := preload("res://scripts/rules/battle.gd")

## How much a cell's danger next turn counts against standing there (a share of the
## damage the enemy could do to the unit, in scrap). Lower is bolder.
var caution := 0.6
## Whether it uses its commander's ability when it's ready.
var use_abilities := true

var _danger := {}
var _danger_version := -1
var _danger_side := -1
## A decision in progress (think()): the battle version it's for, the other side's units
## still to map for danger, our units still to weigh, and the best so far.
var _thinking := {}
## The unit being weighed (see _begin_unit()), cell by cell, so a slice can stop part way.
var _unit := {}


## The next thing to do for the side whose turn it is: {kind: "ability"}, {kind: "act",
## unit, cell, action: "attack"|"capture"|"wait", target}, {kind: "build", building,
## type} or {kind: "end"}.
func next_action(battle: Battle) -> Dictionary:
	var action := think(battle, INF)
	return action


## The same decision, spread over frames: works for up to `budget_ms`, then returns {} if
## it hasn't finished (call again next frame) or the action when it has. The work comes in
## small steps (an enemy's threat a cell at a time, a unit's options a cell at a time), and
## a heavy one (a unit's reach) isn't started in the last 60% of a slice.
func think(battle: Battle, budget_ms: float) -> Dictionary:
	var started := Time.get_ticks_usec()
	var deadline := started + int(budget_ms * 1000.0) if budget_ms < INF else 1 << 62
	if battle.state != "playing":
		_thinking = {}
		_unit = {}
		return {"kind": "end"}
	var me := battle.side
	if _thinking.get("version", -1) != battle.version or int(_thinking.get("side", -1)) != me:
		if use_abilities and battle.ability_ready(me) and _worth_using(battle):
			return {"kind": "ability"}
		_thinking = {"version": battle.version, "side": me, "units": battle.ready_units(), "best": {}, "score": -INF}
		_unit = {}
		_begin_danger(battle, me)
	# A heavy step (an enemy's reach, a unit's reach) isn't started late in a slice.
	var late := started + int(budget_ms * 400.0) if budget_ms < INF else 1 << 62
	while true:
		var mapping := not _danger_todo.is_empty() or not _danger_cells.is_empty() or not _danger_starts.is_empty()
		var fresh_step := _danger_cells.is_empty() and _danger_starts.is_empty() if mapping else _unit.is_empty() and not (_thinking.units as Array).is_empty()
		if fresh_step and Time.get_ticks_usec() >= late:
			return {}
		if mapping:
			_danger_step(battle, deadline)
		elif not _unit.is_empty():
			if _unit_step(battle, deadline):
				var choice: Dictionary = _unit.best
				_unit = {}
				if not choice.is_empty() and float(choice.score) > float(_thinking.score):
					_thinking.score = float(choice.score)
					_thinking.best = choice
		elif not (_thinking.units as Array).is_empty():
			_unit = _begin_unit(battle, int(_thinking.units.pop_front()))
		else:
			var best: Dictionary = _thinking.best
			if not best.is_empty():
				_thinking = {}
				return best
			var build := _best_build(battle)
			if not build.is_empty():
				_thinking = {}
				return build
			# Bulwark last, once everyone stands where they'll weather the other side's turn.
			# Its danger map may be out of date (our attacks changed theirs): map it in steps
			# first, like the rest, and come back here when it's done.
			if use_abilities and battle.ability_ready(me) and battle.ability_id(me) == "bulwark":
				_begin_danger(battle, me)
				if not _danger_todo.is_empty() or not _danger_cells.is_empty() or not _danger_starts.is_empty():
					continue
				if _worth_bulwark(battle):
					_thinking = {}
					return {"kind": "ability"}
			_thinking = {}
			return {"kind": "end"}
		if Time.get_ticks_usec() >= deadline:
			return {}
	return {}


## Carries out an action from next_action() at once (the game animates instead).
static func apply(battle: Battle, action: Dictionary) -> String:
	match str(action.kind):
		"ability":
			return battle.use_ability(battle.side)
		"build":
			return battle.build(int(action.building), str(action.type))
		"act":
			var index := battle.unit_by_id(int(action.unit))
			var moved := battle.move_unit(index, action.cell)
			if moved != "moved":
				battle.wait(index)
				return moved
			index = battle.unit_by_id(int(action.unit))
			match str(action.action):
				"attack":
					return battle.attack(index, battle.unit_by_id(int(action.target)))
				"capture":
					return battle.capture(index)
			return battle.wait(index)
		_:
			return battle.end_turn()


## Plays the side's whole turn at once.
func play_turn(battle: Battle) -> void:
	var owner := battle.side
	var guard := 0
	while battle.state == "playing" and battle.side == owner and guard < 200:
		guard += 1
		apply(battle, next_action(battle))


## Whether to use the side's ability now (asked before each action; Bulwark is asked at
## the end of the turn instead, see _worth_bulwark()).
func _worth_using(battle: Battle) -> bool:
	match battle.ability_id(battle.side):
		"overclock":
			return _worth_boosting(battle)
		"patchwork":
			return _worth_patching(battle)
		"barrage":
			return _worth_barrage(battle)
	return false


## Overclock is worth it when a good part of the army hasn't moved yet: at the start of
## the turn, with something to reach. (It charges again within a few fights, so saving it
## for a better moment rarely pays.)
func _worth_boosting(battle: Battle) -> bool:
	return battle.ready_units().size() >= 3


## Patchwork is worth it once the side has lost a lot of health: the repairs it would make
## come to two and a half units' worth of its mend, or its commander is badly hurt.
func _worth_patching(battle: Battle) -> bool:
	var me := battle.side
	var mend := roundi(battle.ability_amount(me))
	var full := int(battle.rules.hp)
	var gain := 0
	for u: Dictionary in battle.units:
		if int(u.side) == me:
			gain += mini(mend, full - int(u.hp))
	var commander := battle.commander_of(me)
	var commander_hurt := commander >= 0 and int(battle.units[commander].hp) <= full - mend - 2
	return float(gain) >= 2.5 * float(mend) or (commander_hurt and gain >= mend)


## Barrage is worth it when it would hurt three or more units, or bring their hurt
## commander low enough to finish (it never destroys anything itself).
func _worth_barrage(battle: Battle) -> bool:
	var me := battle.side
	var hurt := 0
	for i: int in battle.barrage_targets(me):
		var dealt := battle.barrage_damage(me, i)
		if dealt <= 0:
			continue
		hurt += 1
		if bool(battle.unit_info(i).get("commander", false)) and int(battle.units[i].hp) - dealt <= 4:
			return true
	return hurt >= 3


## Bulwark is worth it when many of the side's units stand where the other side could hit
## them hard next turn: three or more (or most of a small army) at risk of 3 hit points.
func _worth_bulwark(battle: Battle) -> bool:
	var me := battle.side
	var danger := _danger_map(battle, me)
	var threatened := 0
	var army := 0
	for i in battle.units.size():
		var u: Dictionary = battle.units[i]
		if int(u.side) != me:
			continue
		army += 1
		var commander := bool(battle.unit_info(i).get("commander", false))
		if _risk(danger.get(u.cell, {}), str(u.type), commander) >= 3.0:
			threatened += 1
	return threatened >= 3 or (army > 0 and threatened * 2 > army and threatened >= 2)


# --- choosing a unit's move ---------------------------------------------------------------------

## The best thing one unit can do now (all at once; think() does it a slice at a time).
func _best_for(battle: Battle, index: int) -> Dictionary:
	_danger_map(battle, int(battle.units[index].side))
	var job := _begin_unit(battle, index)
	var saved := _unit
	_unit = job
	_unit_step(battle, 1 << 62)
	_unit = saved
	return job.best


## Starts weighing a unit: what holds for every cell it could reach, worked out once.
func _begin_unit(battle: Battle, index: int) -> Dictionary:
	var u: Dictionary = battle.units[index]
	var me := int(u.side)
	var odds := _odds(battle, me)
	var info := battle.unit_info(index)
	var commander := bool(info.get("commander", false))
	var fighter := not commander and int(info.get("heals", 0)) <= 0
	# Ahead, its fighters press on toward the other side's commander to end the battle; a
	# hurt commander draws them in too.
	var push := clampf((1.0 - odds) * 2.0, 0.0, 1.0)
	var their_commander := battle.commander_of(1 - me)
	if their_commander >= 0:
		push = maxf(push, clampf(float(int(battle.rules.hp) - int(battle.units[their_commander].hp)) / 6.0, 0.0, 1.0))
		if not fighter or not battle.can_hit(str(u.type), str(battle.units[their_commander].type)):
			push = 0.0
	var goals := _goals(battle, index)
	var factories := []
	for b: Dictionary in battle.buildings:
		if int(b.owner) == me and str(b.kind) == "factory":
			factories.append(b.cell)
	return {
		"index": index, "cells": _reach_cells(battle, index), "next": 0, "best": {},
		"worth": _worth(battle, index), "care": caution * odds * odds,
		"commander": commander, "fighter": fighter, "captures": bool(info.get("captures", false)),
		"air": battle.is_air(index), "factories": factories, "push": push,
		"goals": goals, "way": _way_field(battle, index, goals),
		"push_goals": [battle.units[their_commander].cell] if push > 0.0 else [],
		"push_way": _way_field(battle, index, [battle.units[their_commander].cell]) if push > 0.0 else PackedInt32Array(),
		# A gun only needs to get within range of its targets.
		"reach_far": int(info.range[1]) if battle.is_ranged(index) else 0,
	}


## Weighs the current unit's cells until done (true) or the deadline (in usec) passes.
func _unit_step(battle: Battle, deadline: int) -> bool:
	var job := _unit
	var index: int = job.index
	var u: Dictionary = battle.units[index]
	var me := int(u.side)
	var cells: Array = job.cells
	var best: Dictionary = job.best
	var commander: bool = job.commander
	var reach_far := float(job.reach_far)
	while int(job.next) < cells.size():
		var cell: Vector2i = cells[int(job.next)]
		job.next = int(job.next) + 1
		# The share of what's left of it the other side could destroy there next turn.
		var risk := minf(_risk(_danger.get(cell, {}), str(u.type), commander), float(u.hp)) / float(u.hp)
		var risk_cost := risk * float(job.worth) * float(job.care) * (1.0 if job.fighter or commander else 2.0)   # a mender can't fight back
		if commander:
			# Losing it loses the battle, however bold the side plays.
			risk_cost = risk * 300.0 * maxf(float(job.care), 0.5)
		var shelter := 0.0 if job.air else battle.defence(cell, cell) * 4.0
		var approach := -maxf(0.0, _way_at(battle, job.way, job.goals, cell) - reach_far) * 2.5
		if float(job.push) > 0.0:
			approach -= maxf(0.0, _way_at(battle, job.push_way, job.push_goals, cell) - reach_far) * 1.5 * float(job.push)
		if cell in job.factories:
			shelter -= 40.0   # standing there, whatever it does, keeps the factory from building
		var stand := approach + shelter - risk_cost + _mend_value(battle, index, cell) + _aim_value(battle, index, cell)
		_offer(best, {"kind": "act", "unit": int(u.id), "cell": cell, "action": "wait", "target": -1, "score": stand})
		for target: int in battle.targets_from(index, cell):
			var score := _attack_value(battle, index, target, cell) - risk_cost * 0.8 + shelter
			if score > float(best.get("score", -INF)):
				_offer(best, {"kind": "act", "unit": int(u.id), "cell": cell, "action": "attack", "target": int(battle.units[target].id), "score": score})
		var b := battle.building_at(cell)
		if b >= 0 and job.captures and int(battle.buildings[b].owner) != me:
			var building: Dictionary = battle.buildings[b]
			var left := int(building.capture) if int(building.capturer) == int(u.id) else int(battle.rules.capture_points)
			var value := 30.0 + (40.0 if left - int(u.hp) <= 0 else 0.0)
			if str(building.kind) == "hq":
				value += 400.0
			elif str(building.kind) == "factory":
				# Another unit a turn: worth most with scrap in the bank and nowhere to spend it.
				value += 25.0 + minf(float(battle.scrap[me]), 400.0) / 4.0
			if int(building.owner) >= 0:
				value += 15.0   # taking theirs hurts twice
			var score := value - risk_cost * (0.5 if not commander else 1.0) + shelter
			if score > float(best.get("score", -INF)):
				_offer(best, {"kind": "act", "unit": int(u.id), "cell": cell, "action": "capture", "target": -1, "score": score})
		if Time.get_ticks_usec() >= deadline:
			break
	return int(job.next) >= cells.size()


func _offer(best: Dictionary, choice: Dictionary) -> void:
	if best.is_empty() or float(choice.score) > float(best.score):
		best.clear()
		best.merge(choice)


## What an attack is worth: the scrap it destroys, less the scrap the counter costs.
func _attack_value(battle: Battle, index: int, target: int, from: Vector2i) -> float:
	var f := battle.forecast(index, target, from)
	var value := float(f.damage) / 10.0 * _worth(battle, target)
	if bool(battle.unit_info(target).get("commander", false)):
		# Every hit on a commander brings the win closer, more so as it weakens.
		value = float(f.damage) / float(battle.units[target].hp) * 200.0
	if bool(f.kills):
		value += _worth(battle, target) * 0.5
		if bool(battle.unit_info(target).get("commander", false)):
			value += 2000.0
	# Stopping a capture: above all of our headquarters (that would lose the battle).
	var b := battle.building_at(battle.units[target].cell)
	if b >= 0 and bool(battle.unit_info(target).get("captures", false)) and int(battle.buildings[b].owner) != int(battle.units[target].side):
		var building: Dictionary = battle.buildings[b]
		var stake := 30.0
		if str(building.kind) == "hq" and int(building.owner) == int(battle.units[index].side):
			stake = 1000.0
		elif int(building.owner) == int(battle.units[index].side):
			stake = 60.0
		var left := int(building.capture) if int(building.capturer) == int(battle.units[target].id) else int(battle.rules.capture_points)
		if bool(f.kills) or int(f.target_hp) < left:
			value += stake
		else:
			value += stake * 0.3 * float(f.damage) / float(battle.units[target].hp)
	value -= float(f.counter) / 10.0 * _worth(battle, index) * (3.0 if bool(battle.unit_info(index).get("commander", false)) else 1.0)
	if bool(f.dies):
		value -= _worth(battle, index)
	return value + 5.0


## A unit's worth in scrap (a commander's is its side's whole battle).
func _worth(battle: Battle, index: int) -> float:
	var unit := battle.unit_info(index)
	if bool(unit.get("commander", false)):
		return 90.0
	return float(unit.cost) * float(battle.units[index].hp) / 10.0 + 5.0


## For a mender: the scrap worth of the repairs it would make standing at `cell`.
func _mend_value(battle: Battle, index: int, cell: Vector2i) -> float:
	var heals := int(battle.unit_info(index).get("heals", 0))
	if heals <= 0:
		return 0.0
	var me := int(battle.units[index].side)
	var value := 0.0
	for d: Vector2i in Battle.DIRS:
		var i := battle.unit_at(cell + d)
		if i >= 0 and i != index and int(battle.units[i].side) == me:
			var missing := int(battle.rules.hp) - int(battle.units[i].hp)
			value += float(mini(heals, missing)) / 10.0 * _worth(battle, i) / maxf(0.1, float(battle.units[i].hp) / 10.0) * 0.6
	return value


## For a gun: what it could fire at from `cell` next turn if its targets stay put (half
## the best shot: they may move, or be destroyed first).
func _aim_value(battle: Battle, index: int, cell: Vector2i) -> float:
	if not battle.is_ranged(index):
		return 0.0
	var u: Dictionary = battle.units[index]
	var best := 0.0
	for i in battle.units.size():
		var e: Dictionary = battle.units[i]
		if int(e.side) == int(u.side) or not battle.can_hit(str(u.type), str(e.type)) or not battle.in_range(index, cell, e.cell):
			continue
		var hit := float(battle.damage(index, int(u.hp), cell, i, e.cell)) / 10.0 * _worth(battle, i)
		best = maxf(best, hit)
	return best * 0.5


## Where a unit wants to head: buildings it could take (for capturers), and enemy units.
## A mender heads for its own hurt units (or the army).
## A commander hangs back: it heads for buildings only.
func _goals(battle: Battle, index: int) -> Array:
	var u: Dictionary = battle.units[index]
	var me := int(u.side)
	var goals := []
	var captures := bool(battle.unit_info(index).get("captures", false))
	var commander := bool(battle.unit_info(index).get("commander", false))
	if captures:
		for b: Dictionary in battle.buildings:
			if int(b.owner) != me and battle.unit_at(b.cell) in [-1, index]:
				goals.append(b.cell)
	if int(battle.unit_info(index).get("heals", 0)) > 0:
		var hurt := []
		var army := []
		for i in battle.units.size():
			if i != index and int(battle.units[i].side) == me:
				army.append(battle.units[i].cell)
				if int(battle.units[i].hp) < int(battle.rules.hp):
					hurt.append(battle.units[i].cell)
		return hurt if not hurt.is_empty() else army
	if commander:
		# Stay near home: its own buildings, unless there's something to take close by.
		var near := goals.filter(func(c: Vector2i) -> bool: return _manhattan(c, u.cell) <= 4)
		if not near.is_empty():
			return near
		var home := []
		for b: Dictionary in battle.buildings:
			if int(b.owner) == me:
				home.append(b.cell)
		return home
	if not captures or goals.is_empty():
		# Enemies it can hurt (a brawler has no business beside a flyer it can't touch).
		var foes := []
		for i in battle.units.size():
			if int(battle.units[i].side) != me and battle.can_hit(str(u.type), str(battle.units[i].type)):
				foes.append(battle.units[i].cell)
		if foes.is_empty():
			# Nothing it can hurt: their commander's side of the map, or buildings to hold.
			var theirs := battle.commander_of(1 - me)
			if theirs >= 0:
				foes.append(battle.units[theirs].cell)
			else:
				for b: Dictionary in battle.buildings:
					if int(b.owner) != me:
						foes.append(b.cell)
		goals.append_array(foes)
	return goals


## How far `cell` is from the nearest goal for this unit: as the crow flies for a gun (it
## fires over anything) or a flyer, otherwise in move points by the way it can actually go
## (round by the bridges, not to the near bank of the river).
func _way_at(battle: Battle, field: PackedInt32Array, goals: Array, cell: Vector2i) -> float:
	if field.is_empty():
		return _distance_to(cell, goals)
	var d := field[cell.y * battle.width + cell.x]
	return float(d) if d < UNREACHABLE else _distance_to(cell, goals) + 20.0


## The distance field _way_at() reads for this unit and these goals (empty: as the crow flies).
func _way_field(battle: Battle, index: int, goals: Array) -> PackedInt32Array:
	if battle.is_ranged(index) or battle.is_air(index) or goals.is_empty():
		return PackedInt32Array()
	return _field(battle, str(battle.units[index].type), goals)


const UNREACHABLE := 1 << 20
## Distance fields: {[move class, goals]: PackedInt32Array of move points to the nearest goal}.
var _fields := {}
## For the battle they were made for: {move class: [entering cost, level] for each cell}.
var _grids := {}
var _grid_battle: Battle = null


## What entering each cell costs a move class (0: it can't), and each cell's level:
## [enter, levels], made once a battle (the ground never changes).
func _grid(battle: Battle, move_class: String) -> Array:
	if _grid_battle != battle:
		_grid_battle = battle
		_grids = {}
		_fields = {}
	if not _grids.has(move_class):
		var enter := PackedInt32Array()
		var levels := PackedInt32Array()
		for y in battle.height:
			for x in battle.width:
				enter.append(int(battle.terrain(Vector2i(x, y)).cost.get(move_class, 0)))
				levels.append(battle.level(Vector2i(x, y)))
		_grids[move_class] = [enter, levels]
	return _grids[move_class]


## battle.reach(index).keys(): the same search (Battle._search()), so the same cells in the
## same order, on the grids above and an occupancy array instead of the rules' lookups;
## several times quicker, which keeps a think() slice short. A test checks it matches.
func _reach_cells(battle: Battle, index: int) -> Array:
	var u: Dictionary = battle.units[index]
	var type := str(u.type)
	var grid := _grid(battle, str(battle.info(type)["class"]))
	var enter: PackedInt32Array = grid[0]
	var levels: PackedInt32Array = grid[1]
	var flies := battle.is_air_type(type)
	var w := battle.width
	var h := battle.height
	var side := int(u.side)
	# Who stands where: -1 nobody, else the unit's index.
	var occupant := PackedInt32Array()
	occupant.resize(w * h)
	occupant.fill(-1)
	for i in battle.units.size():
		var c: Vector2i = battle.units[i].cell
		if occupant[c.y * w + c.x] < 0:
			occupant[c.y * w + c.x] = i
	var points := battle.move_points(index)
	var start: int = u.cell.y * w + u.cell.x
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(UNREACHABLE)
	dist[start] = 0
	var queued := PackedByteArray()
	queued.resize(w * h)
	var order := PackedInt32Array([start])
	var frontier := PackedInt32Array([start])
	queued[start] = 1
	while not frontier.is_empty():
		# The cheapest open cell next, the first of equals (as the rules pick it).
		var pick := 0
		for i in range(1, frontier.size()):
			if dist[frontier[i]] < dist[frontier[pick]]:
				pick = i
		var at := frontier[pick]
		frontier.remove_at(pick)
		queued[at] = 0
		var x := at % w
		var y := at / w
		for d: Vector2i in Battle.DIRS:
			var nx := x + d.x
			var ny := y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var next := ny * w + nx
			var cost := enter[next]
			if cost <= 0:
				continue
			if not flies:
				var climb := levels[next] - levels[at]
				if absi(climb) > 1:
					continue
				cost += maxi(climb, 0)
			var total := dist[at] + cost
			if total > points:
				continue
			var other := occupant[next]
			if other >= 0 and int(battle.units[other].side) != side:
				continue
			if dist[next] <= total:
				continue
			if dist[next] == UNREACHABLE:
				order.append(next)
			dist[next] = total
			if queued[next] == 0:
				queued[next] = 1
				frontier.append(next)
	var cells := []
	for at in order:
		if occupant[at] < 0 or occupant[at] == index:
			cells.append(Vector2i(at % w, at / w))
	return cells


func _field(battle: Battle, type: String, goals: Array) -> PackedInt32Array:
	var move_class := str(battle.info(type)["class"])
	var grid := _grid(battle, move_class)
	var key := hash([move_class, goals])
	if _fields.has(key):
		return _fields[key]
	if _fields.size() > 64:
		_fields.clear()
	var enter: PackedInt32Array = grid[0]
	var levels: PackedInt32Array = grid[1]
	var flies := battle.is_air_type(type)
	var w := battle.width
	var h := battle.height
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(UNREACHABLE)
	var queue := PackedInt32Array()
	for g: Vector2i in goals:
		if not battle.in_bounds(g):
			continue
		if enter[g.y * w + g.x] > 0:
			dist[g.y * w + g.x] = 0
			queue.append(g.y * w + g.x)
			continue
		# A goal on ground it can't enter (an enemy on ruins, a flyer over water): reaching
		# the walkable cells beside it will do.
		for d: Vector2i in Battle.DIRS:
			var n := g + d
			if battle.in_bounds(n) and enter[n.y * w + n.x] > 0 and dist[n.y * w + n.x] > 0:
				dist[n.y * w + n.x] = 0
				queue.append(n.y * w + n.x)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		var cost := enter[at]   # stepping into `at` from a neighbour, on the way to the goal
		if cost <= 0:
			continue
		var x := at % w
		var y := at / w
		for k in 4:
			var prev := at
			match k:
				0:
					if x == 0: continue
					prev = at - 1
				1:
					if x == w - 1: continue
					prev = at + 1
				2:
					if y == 0: continue
					prev = at - w
				3:
					if y == h - 1: continue
					prev = at + w
			if enter[prev] <= 0:
				continue
			var step := cost
			if not flies:
				var climb := levels[at] - levels[prev]
				if absi(climb) > 1:
					continue
				step += maxi(climb, 0)
			if dist[at] + step < dist[prev]:
				dist[prev] = dist[at] + step
				queue.append(prev)
	_fields[key] = dist
	return dist


func _distance_to(cell: Vector2i, goals: Array) -> float:
	var best := 99.0
	for g: Vector2i in goals:
		best = minf(best, float(_manhattan(cell, g)))
	return best


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## For each cell, what each kind of unit standing there could lose to the other side next
## turn: {cell: {type: [all threats together, the worst one]}}. Made again only when the
## other side's units change (hurt, destroyed, or moved on their turn): our own moves
## barely change their reach. Built one enemy unit at a time (_danger_step).
func _danger_map(battle: Battle, me: int) -> Dictionary:
	_begin_danger(battle, me)
	while not _danger_todo.is_empty() or not _danger_cells.is_empty() or not _danger_starts.is_empty():
		_danger_step(battle, 1 << 62)
	return _danger


## The other side's units still to map for danger (ids); the one being mapped: its cells
## (by id) still to fill ({cell: where it would fire from}), and their keys to go.
var _danger_todo: Array = []
var _danger_cells := {}
var _danger_keys: Array = []
var _danger_from := -1
## While finding the cells: where the unit could fire from, still to look round
## (_threatened() in steps).
var _danger_starts: Array = []
## The kinds of unit the mapping side fields (only theirs are ever asked about).
var _danger_types: Array = []


func _begin_danger(battle: Battle, me: int) -> void:
	var signature := 0
	var types := []
	for u: Dictionary in battle.units:
		if int(u.side) != me:
			signature = hash([signature, u.id, u.hp, u.cell])
		elif not types.has(str(u.type)):
			types.append(str(u.type))
	types.sort()
	signature = hash([signature, types, _rushing(battle, 1 - me), battle.guard(me)])
	if _danger_version == signature and _danger_side == me:
		return
	_danger = {}
	_danger_version = signature
	_danger_side = me
	_danger_types = types
	_danger_todo = []
	_danger_cells = {}
	_danger_keys = []
	_danger_starts = []
	for u: Dictionary in battle.units:
		if int(u.side) != me:
			_danger_todo.append(int(u.id))


## Maps the next enemy unit's threat, a cell at a time until done or the deadline (usec).
func _danger_step(battle: Battle, deadline: int) -> void:
	if _danger_cells.is_empty() and _danger_starts.is_empty():
		# The next unit: where it could fire from.
		var i := battle.unit_by_id(int(_danger_todo.pop_front()))
		if i < 0:
			return
		_danger_from = int(battle.units[i].id)
		_danger_starts = _starts(battle, i)
		_danger_cells = {}
		_danger_keys = []
		if Time.get_ticks_usec() >= deadline:
			return
	var from := battle.unit_by_id(_danger_from)
	if from < 0:
		_danger_cells = {}
		_danger_keys = []
		_danger_starts = []
		return
	if not _danger_starts.is_empty():
		# What it could hit from there, a few firing cells at a time.
		while not _danger_starts.is_empty():
			_reach_from(battle, from, _danger_starts.pop_front(), _danger_cells)
			if Time.get_ticks_usec() >= deadline:
				break
		if not _danger_starts.is_empty():
			return
		_danger_keys = _danger_cells.keys()
		if _danger_keys.is_empty():
			return
		if Time.get_ticks_usec() >= deadline:
			return
	var e: Dictionary = battle.units[from]
	var row: Dictionary = battle.rules.damage[str(e.type)]
	# Behind our Bulwark (on through their turn), everything hits softer.
	var strength := float(e.hp) / 10.0 * (1.0 - battle.guard(1 - int(e.side)))
	while not _danger_keys.is_empty():
		var cell: Vector2i = _danger_keys.pop_back()
		var ground := battle.defence(cell, _danger_cells[cell])
		var at: Dictionary = _danger.get_or_add(cell, {})
		for type: String in _danger_types:
			var base := float(row[type]) * strength * (1.0 if battle.is_air_type(type) else 1.0 - ground)
			var sums: Array = at.get_or_add(type, [0.0, 0.0])
			sums[0] = float(sums[0]) + base
			sums[1] = maxf(float(sums[1]), base)
		if Time.get_ticks_usec() >= deadline:
			break
	if _danger_keys.is_empty():
		_danger_cells = {}


## Whether a side could Overclock on its next turn: its meter is nearly full (fights on our
## turn fill it more).
func _rushing(battle: Battle, owner: int) -> bool:
	var need := battle.charge_needed(owner)
	return battle.ability_id(owner) == "overclock" and need > 0 and float(battle.power[owner]) >= 0.7 * float(need) \
		and battle.commander_of(owner) >= 0


## How much a unit of `type` could lose on a cell: the worst single threat in full, and a
## part of the rest (they can't all reach it at once).
func _risk(at: Dictionary, type: String, all_of_them := false) -> float:
	var sums: Array = at.get(type, [0.0, 0.0])
	return float(sums[0]) if all_of_them else float(sums[1]) + 0.4 * (float(sums[0]) - float(sums[1]))


## Bolder when its army outweighs the other side's, warier when outnumbered.
func _odds(battle: Battle, me: int) -> float:
	var values := [20.0, 20.0]
	for i in battle.units.size():
		values[int(battle.units[i].side)] += _worth(battle, i)
	# Scrap in the bank is reinforcements (a factory builds one a turn, so only some of it).
	for owner in 2:
		values[owner] += 0.5 * minf(float(battle.scrap[owner]), 400.0)
	return clampf(values[1 - me] / values[me], 0.25, 1.5)


## Cells an enemy unit could hit next turn, each with a cell it would fire from.
func _threatened(battle: Battle, index: int) -> Dictionary:
	var out := {}
	for from: Vector2i in _starts(battle, index):
		_reach_from(battle, index, from, out)
	return out


## Where an enemy unit could fire from next turn: where it stands (a gun), or anywhere it
## could move (as if it were its turn: our units still block it). If its side's Overclock
## (shown on its meter) could be ready, it may move further.
func _starts(battle: Battle, index: int) -> Array:
	var u: Dictionary = battle.units[index]
	if battle.is_ranged(index):
		return [u.cell]
	var saved_side := battle.side
	var saved_moved: bool = u.moved
	var saved_done: bool = u.done
	var saved_boost: bool = battle.boosted[int(u.side)]
	battle.side = int(u.side)
	u.moved = false
	u.done = false
	battle.boosted[int(u.side)] = saved_boost or _rushing(battle, int(u.side))
	var starts := _reach_cells(battle, index)
	battle.side = saved_side
	battle.boosted[int(u.side)] = saved_boost
	u.moved = saved_moved
	u.done = saved_done
	return starts


## Adds to `out` the cells the unit could hit firing from `from` ({cell: from}, the first
## firing cell found for each).
func _reach_from(battle: Battle, index: int, from: Vector2i, out: Dictionary) -> void:
	var r := battle.attack_range(index, from, from)
	var far := int(r[1]) + (1 if battle.is_ranged(index) else 0)
	for dx in range(-far, far + 1):
		for dy in range(-far, far + 1):
			var d := absi(dx) + absi(dy)
			var cell := from + Vector2i(dx, dy)
			if d < int(r[0]) or d > far or not battle.in_bounds(cell) or out.has(cell):
				continue
			if battle.in_range(index, from, cell):
				out[cell] = from


# --- building ----------------------------------------------------------------------------

## The best unit to build at a free factory, or {}. Scavengers while there are buildings to
## take; otherwise whatever best answers the other side's army for its cost.
func _best_build(battle: Battle) -> Dictionary:
	var me := battle.side
	for b in battle.buildings.size():
		if not battle.can_build_at(b):
			continue
		var type := _choose_type(battle, me)
		if type != "":
			return {"kind": "build", "building": b, "type": type}
	return {}


func _choose_type(battle: Battle, me: int) -> String:
	var mine := {}
	var theirs := []
	var army := 0         # our fighting units (not the commander or menders)
	var ranged := 0
	var capturers := 0
	for u: Dictionary in battle.units:
		var type := str(u.type)
		if int(u.side) != me:
			theirs.append(u)
			continue
		mine[type] = int(mine.get(type, 0)) + 1
		var unit := battle.info(type)
		if bool(unit.get("commander", false)) or int(unit.get("heals", 0)) > 0:
			continue
		army += 1
		if bool(unit.get("ranged", false)):
			ranged += 1
		if bool(unit.get("captures", false)):
			capturers += 1
	var open := battle.buildings.filter(func(b: Dictionary) -> bool: return int(b.owner) != me).size()
	var cash := int(battle.scrap[me])
	# Enough units that capture while there are buildings to take (the best of them).
	var need_capturers := capturers < mini(3, open)
	# A factory builds one unit a turn, so a turn's build is worth spending on: up to what a
	# factory earns a turn, compare units by what they're worth; above it, worth per scrap.
	var factories := 0
	for b: Dictionary in battle.buildings:
		if int(b.owner) == me and str(b.kind) == "factory":
			factories += 1
	var budget := minf(float(cash), (float(battle.income(me)) + 0.5 * float(cash)) / float(maxi(1, factories)))
	var best := ""
	var best_value := -INF
	var wanted := ""         # the best of all, if it can be afforded by next turn
	var wanted_value := -INF
	var next_cash := cash + battle.income(me) / maxi(1, factories)
	for type: String in battle.buildable():
		var unit := battle.info(type)
		var cost := int(unit.cost)
		if cost > next_cash or (need_capturers and not bool(unit.get("captures", false))):
			continue
		var value := _type_value(battle, type, theirs)
		if int(unit.get("heals", 0)) > 0:
			value = _mender_value(battle, me, army, int(mine.get(type, 0)))
		elif bool(unit.get("ranged", false)) and float(ranged + 1) > 0.45 * float(army + 1):
			value *= 0.4   # ranged units need a front line to hide behind
		value = value / maxf(float(cost), budget) / (1.0 + 0.5 * float(mine.get(type, 0)))
		if value > wanted_value:
			wanted_value = value
			wanted = type
		if cost <= cash and value > best_value:
			best_value = value
			best = type
	# Saving a turn for a much better unit beats another of what it can afford now.
	if wanted != best and wanted_value > 1.3 * best_value:
		return ""
	return best


## What a unit of `type` is likely to destroy (in scrap) before it falls, against the other
## side's army as it stands: the scrap an attack takes off an average target, times the hits
## it can take (fewer for a brawler that trades blows, more for guns that sit back).
func _type_value(battle: Battle, type: String, theirs: Array) -> float:
	if theirs.is_empty():
		return 1.0
	var unit := battle.info(type)
	var dealt := 0.0
	var best := 0.0
	var taken := 0.0
	for e: Dictionary in theirs:
		var e_type := str(e.type)
		var e_worth := 90.0 if bool(battle.info(e_type).get("commander", false)) else float(battle.info(e_type).cost)
		var hit := float(battle.rules.damage[type][e_type]) / 10.0 * e_worth
		dealt += hit
		best = maxf(best, hit)
		taken += float(battle.rules.damage[e_type][type]) * float(e.hp) / 10.0
	dealt /= float(theirs.size())
	taken /= float(theirs.size())
	var offence := 0.6 * dealt + 0.4 * best
	if bool(unit.get("ranged", false)):
		# It can't move and fire, but it's never countered and keeps its distance.
		offence *= 0.75
		taken *= 0.6 if int(unit.range[1]) <= 3 else 0.45
	else:
		taken *= 1.5   # the counter-attack
	var hits := clampf(10.0 / maxf(taken, 1.0), 1.0, 5.0)
	return offence * hits


## A mender's worth: the repairs it makes over a few turns, which needs an army to mend
## (one for every six fighters, and only with two or more of them hurt).
func _mender_value(battle: Battle, me: int, army: int, menders: int) -> float:
	if menders >= floori(army / 6.0):
		return 0.0
	var worth := 0.0
	var hurt := 0
	for i in battle.units.size():
		var u: Dictionary = battle.units[i]
		if int(u.side) == me and not bool(battle.unit_info(i).get("commander", false)):
			worth += float(battle.unit_info(i).cost)
			if int(u.hp) < int(battle.rules.hp):
				hurt += 1
	if hurt < 2:
		return 0.0
	worth /= float(maxi(1, army + menders))
	var heals := float(battle.info("mender").get("heals", 0))
	return heals / 10.0 * worth * clampf(0.5 + 0.5 * float(hurt), 1.0, 2.5) * 3.0
