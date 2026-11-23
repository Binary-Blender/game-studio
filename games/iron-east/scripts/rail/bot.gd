extends RefCounted
## The walkthrough bot: plays Iron East through the same calls the board makes, like a
## sensible (not brilliant) player. It proves every region can be opened without going
## bankrupt, and anchors the tuning (stack/07). Reaction delays keep it human-paced.
##
## Each decision: fix broken trains (after a short delay); keep a cushion of cash for the
## quarter's bills (selling a bond if it must); otherwise build the best-value line it can
## afford and put a train on it, or add a train where passengers are piling up; repay
## bonds when flush.

const REACTION := 2.0      # seconds before it notices a breakdown
const THINK := 3.0         # seconds between decisions
const LOCO_PREF := ["pioneer", "grasshopper"]
## How many of the best-looking pairs it routes when choosing a line.
const SHORTLIST := 6

var _think := 0.0
var _noticed := {}         # train id -> seconds since it broke down


func act(world, dt: float) -> void:
	if world.state != "playing":
		return
	for i in world.trains.size():
		var train: Dictionary = world.trains[i]
		if train.broken > 0.0:
			_noticed[train.id] = _noticed.get(train.id, 0.0) + dt
			if _noticed[train.id] >= REACTION:
				world.click_train(i)
				_noticed.erase(train.id)
	_think -= dt
	if _think > 0.0:
		return
	_think = THINK
	var bills: float = world.quarter_costs() * 1.2
	if world.cash < bills and world.bonds < world.bond_limit():
		world.sell_bond()
		return
	if world.bonds > 0 and world.cash > float(world.rules.bonds.size) + bills * 3.0 + 40.0:
		world.repay_bond()
		return
	var spare: float = world.cash - bills - 5.0
	var crowded := _crowded_line(world)
	var plan := _best_line(world)
	var loco := _loco(world)
	if loco.is_empty():
		return
	if crowded >= 0 and spare >= float(loco.cost) and (plan.is_empty() or _lines_with_trains(world) >= 2):
		world.add_train(crowded, loco.id)
		return
	if not plan.is_empty() and spare >= float(plan.cost) + float(loco.cost):
		world.build_line(plan.a, plan.b)
		world.add_train(world.lines.size() - 1, loco.id)
		return
	# Nothing affordable: borrow to build if the business can carry it (and it's early).
	if not plan.is_empty() and world.bonds < world.bond_limit() and world.cash + float(world.rules.bonds.size) - bills - 5.0 >= float(plan.cost) + float(loco.cost) and world.history.size() >= 1 and world.history[-1].profit > 0.0:
		world.sell_bond()


## The best line to build next: {a, b, cost} or {}. Pairs are first scored as the crow
## flies, and only the most promising few are routed (routing every pair after every
## build stalled a frame).
func _best_line(world) -> Dictionary:
	var candidates := []
	for a in world.cities.size():
		for b in range(a + 1, world.cities.size()):
			if not world.city_open(a) or not world.city_open(b):
				continue
			if _served(world, a) and _served(world, b):
				continue   # both already have trains: links between them add little
			var distance: float = world.distance(a, b)
			if distance < 3.0:
				continue
			candidates.append([_value(world, a, b, distance) / (distance * 3.0 + 15.0), a, b])
	candidates.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var best := {}
	var best_score := 0.0
	for candidate: Array in candidates.slice(0, SHORTLIST):
		var plan: Dictionary = world.plan_line(candidate[1], candidate[2])
		if plan.path.is_empty():
			continue
		var score: float = _value(world, candidate[1], candidate[2], world.distance(candidate[1], candidate[2])) / maxf(5.0, float(plan.cost) + 15.0)
		if score > best_score:
			best_score = score
			best = {"a": candidate[1], "b": candidate[2], "cost": plan.cost}
	return best


## What a line between two cities is worth to the bot: bigger towns, farther apart (fares
## go by distance), more if goods can flow.
func _value(world, a: int, b: int, distance: float) -> float:
	var ca: Dictionary = world.cities[a]
	var cb: Dictionary = world.cities[b]
	var value: float = (int(ca.size) + int(cb.size)) * distance
	if (ca.mill and cb.market) or (cb.mill and ca.market):
		value *= 1.5
	return value


func _served(world, city: int) -> bool:
	for line: Dictionary in world.lines:
		if int(line.a) == city or int(line.b) == city:
			return true
	return false


func _lines_with_trains(world) -> int:
	var used := {}
	for train: Dictionary in world.trains:
		used[train.line] = true
	return used.size()


## A line whose cities have more passengers waiting than its trains can carry.
func _crowded_line(world) -> int:
	var best := -1
	var best_wait := 0.0
	for i in world.lines.size():
		var line: Dictionary = world.lines[i]
		var count := 0
		for train: Dictionary in world.trains:
			if int(train.line) == i:
				count += 1
		if count >= 3:
			continue
		var waiting: float = world.cities[line.a].passengers + world.cities[line.b].passengers
		if waiting > 50.0 * count and waiting > best_wait:
			best_wait = waiting
			best = i
	return best


func _loco(world) -> Dictionary:
	for id: String in LOCO_PREF:
		var loco: Dictionary = world.locomotive(id)
		if not loco.is_empty() and int(loco.year) <= world.year:
			return loco
	return {}
