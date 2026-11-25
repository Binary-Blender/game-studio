extends RefCounted
## The AI: plays a side through the same calls the board makes, one action at a time, so
## the game can animate each. It plays the enemy, and (as the walkthrough bot) the
## player's side too, proving a battle can be won (stack/07).
##
## Each action is the best one any ready unit has: every cell it can reach, scored for
## what it could do there (attack, capture, or just stand) against how much danger the
## cell is in next turn. Hits are worth the scrap they destroy, a commander far more;
## a commander keeps out of harm. When no unit has anything left, it builds at its
## factories (the unit that best answers what the other side fields), then ends the turn.
## It never cheats: it knows only what the player sees.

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


## The next thing to do for the side whose turn it is: {kind: "ability"}, {kind: "act",
## unit, cell, action: "attack"|"capture"|"wait", target}, {kind: "build", building,
## type} or {kind: "end"}.
func next_action(battle: Battle) -> Dictionary:
	var action := think(battle, INF)
	return action


## The same decision, spread over frames: works for up to `budget_ms`, then returns {} if
## it hasn't finished (call again next frame) or the action when it has.
func think(battle: Battle, budget_ms: float) -> Dictionary:
	var started := Time.get_ticks_usec()
	if battle.state != "playing":
		_thinking = {}
		return {"kind": "end"}
	var me := battle.side
	if _thinking.get("version", -1) != battle.version or int(_thinking.get("side", -1)) != me:
		if use_abilities and battle.ability_ready(me) and _worth_boosting(battle):
			return {"kind": "ability"}
		_thinking = {"version": battle.version, "side": me, "units": battle.ready_units(), "best": {}, "score": -INF}
		_begin_danger(battle, me)
	while true:
		if not _danger_todo.is_empty():
			_danger_step(battle)
		elif not (_thinking.units as Array).is_empty():
			var index: int = _thinking.units.pop_front()
			var choice := _best_for(battle, index)
			if not choice.is_empty() and float(choice.score) > float(_thinking.score):
				_thinking.score = float(choice.score)
				_thinking.best = choice
		else:
			var best: Dictionary = _thinking.best
			_thinking = {}
			if not best.is_empty():
				return best
			var build := _best_build(battle)
			if not build.is_empty():
				return build
			return {"kind": "end"}
		if float(Time.get_ticks_usec() - started) / 1000.0 >= budget_ms:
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


## Overclock is worth it when a good part of the army hasn't moved yet: at the start of
## the turn, with something to reach.
func _worth_boosting(battle: Battle) -> bool:
	return battle.ready_units().size() >= 3


# --- choosing a unit's move ---------------------------------------------------------------------

func _best_for(battle: Battle, index: int) -> Dictionary:
	var u: Dictionary = battle.units[index]
	var me := int(u.side)
	var reached := battle.reach(index)
	var danger := _danger_map(battle, me)
	var worth := _worth(battle, index)
	var care := caution * _odds(battle, me)
	var commander := bool(battle.unit_info(index).get("commander", false))
	var goals := _goals(battle, index)
	var best := {}
	var best_score := -INF
	for cell: Vector2i in reached:
		var risk := _risk(danger.get(cell, {}), str(u.type))
		var risk_cost := risk / 10.0 * worth * care * (3.0 if commander else 1.0)
		var shelter := battle.defence(cell, cell) * 4.0
		var approach := -_distance_to(cell, goals) * 2.5
		var stand := approach + shelter - risk_cost
		_offer(best, {"kind": "act", "unit": int(u.id), "cell": cell, "action": "wait", "target": -1, "score": stand})
		if float(best.get("score", -INF)) > best_score:
			best_score = float(best.score)
		for target: int in battle.targets_from(index, cell):
			var score := _attack_value(battle, index, target, cell) - risk_cost * 0.8 + shelter
			if score > float(best.get("score", -INF)):
				best = {"kind": "act", "unit": int(u.id), "cell": cell, "action": "attack", "target": int(battle.units[target].id), "score": score}
		var b := battle.building_at(cell)
		if b >= 0 and bool(battle.unit_info(index).get("captures", false)) and int(battle.buildings[b].owner) != me:
			var building: Dictionary = battle.buildings[b]
			var left := int(building.capture) if int(building.capturer) == int(u.id) else int(battle.rules.capture_points)
			var value := 30.0 + (40.0 if left - int(u.hp) <= 0 else 0.0)
			if str(building.kind) == "hq":
				value += 400.0
			if int(building.owner) >= 0:
				value += 15.0   # taking theirs hurts twice
			var score := value - risk_cost * (0.5 if not commander else 1.0) + shelter
			if score > float(best.get("score", -INF)):
				best = {"kind": "act", "unit": int(u.id), "cell": cell, "action": "capture", "target": -1, "score": score}
	return best


func _offer(best: Dictionary, choice: Dictionary) -> void:
	if best.is_empty() or float(choice.score) > float(best.score):
		best.clear()
		best.merge(choice)


## What an attack is worth: the scrap it destroys, less the scrap the counter costs.
func _attack_value(battle: Battle, index: int, target: int, from: Vector2i) -> float:
	var f := battle.forecast(index, target, from)
	var value := float(f.damage) / 10.0 * _worth(battle, target)
	if bool(f.kills):
		value += _worth(battle, target) * 0.5
		if bool(battle.unit_info(target).get("commander", false)):
			value += 2000.0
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


## Where a unit wants to head: buildings it could take (for capturers), and enemy units.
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
		for i in battle.units.size():
			if int(battle.units[i].side) != me:
				goals.append(battle.units[i].cell)
	return goals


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
	while not _danger_todo.is_empty():
		_danger_step(battle)
	return _danger


## The other side's units still to map for danger (ids).
var _danger_todo: Array = []


func _begin_danger(battle: Battle, me: int) -> void:
	var signature := 0
	for u: Dictionary in battle.units:
		if int(u.side) != me:
			signature = hash([signature, u.id, u.hp, u.cell])
	if _danger_version == signature and _danger_side == me:
		return
	_danger = {}
	_danger_version = signature
	_danger_side = me
	_danger_todo = []
	for u: Dictionary in battle.units:
		if int(u.side) != me:
			_danger_todo.append(int(u.id))


func _danger_step(battle: Battle) -> void:
	var i := battle.unit_by_id(int(_danger_todo.pop_front()))
	if i < 0:
		return
	var e: Dictionary = battle.units[i]
	var cells := _threatened(battle, i)
	for cell: Vector2i in cells:
		var at: Dictionary = _danger.get_or_add(cell, {})
		for unit: Dictionary in battle.rules.units:
			var type := str(unit.id)
			var base := float(battle.rules.damage[str(e.type)][type]) * float(e.hp) / 10.0 * (1.0 - battle.defence(cell, cells[cell]))
			var sums: Array = at.get_or_add(type, [0.0, 0.0])
			sums[0] = float(sums[0]) + base
			sums[1] = maxf(float(sums[1]), base)


## How much a unit of `type` could lose on a cell: the worst single threat in full, and a
## part of the rest (they can't all reach it at once).
func _risk(at: Dictionary, type: String) -> float:
	var sums: Array = at.get(type, [0.0, 0.0])
	return float(sums[1]) + 0.4 * (float(sums[0]) - float(sums[1]))


## Bolder when its army outweighs the other side's, warier when outnumbered.
func _odds(battle: Battle, me: int) -> float:
	var values := [20.0, 20.0]
	for i in battle.units.size():
		values[int(battle.units[i].side)] += _worth(battle, i)
	return clampf(values[1 - me] / values[me], 0.25, 1.5)


## Cells an enemy unit could hit next turn, each with a cell it would fire from.
func _threatened(battle: Battle, index: int) -> Dictionary:
	var u: Dictionary = battle.units[index]
	var out := {}
	var starts := [u.cell]
	if not battle.is_ranged(index):
		# Where it could move next turn (as if it were its turn: our units still block it).
		var saved_side := battle.side
		var saved_moved: bool = u.moved
		var saved_done: bool = u.done
		battle.side = int(u.side)
		u.moved = false
		u.done = false
		starts = battle.reach(index).keys()
		battle.side = saved_side
		u.moved = saved_moved
		u.done = saved_done
	for from: Vector2i in starts:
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
	return out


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
	for u: Dictionary in battle.units:
		if int(u.side) == me:
			mine[str(u.type)] = int(mine.get(str(u.type), 0)) + 1
		else:
			theirs.append(u)
	var open := battle.buildings.filter(func(b: Dictionary) -> bool: return int(b.owner) != me).size()
	var cash := int(battle.scrap[me])
	if int(mine.get("scavenger", 0)) < mini(3, open) and cash >= int(battle.info("scavenger").cost):
		return "scavenger"
	var best := ""
	var best_value := 0.0
	for type: String in battle.rules.buildable:
		var cost := int(battle.info(type).cost)
		if cost > cash:
			continue
		var value := 0.0
		for e: Dictionary in theirs:
			var e_cost := float(battle.info(str(e.type)).cost) if not bool(battle.info(str(e.type)).get("commander", false)) else 90.0
			value += float(battle.rules.damage[type][str(e.type)]) * e_cost / 10.0
			value -= float(battle.rules.damage[str(e.type)][type]) * float(cost) / 10.0 * 0.7
		value = value / float(cost) - 0.15 * float(mine.get(type, 0))
		if value > best_value or best == "":
			best_value = value
			best = type
	if best == "" and cash >= int(battle.info("scavenger").cost):
		return "scavenger"
	return best
