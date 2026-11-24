extends RefCounted
## The walkthrough bot: plays Iron East through the same calls the board makes, like a
## sensible (not brilliant) player. It proves every region can be opened without going
## bankrupt, and anchors the tuning (stack/07). Reaction delays keep it human-paced.
##
## Each decision: fix broken trains (after a short delay); take a perk card when it may;
## keep a cushion of cash for the
## quarter's bills (selling a bond if it must), and more when the forecast is bad; otherwise add a train where crates or
## passengers pile up, or buy longer hauls once the network has junctions, or start an
## industry that has a buyer on the network, or build the line whose trade pays best for
## what it costs (a town that makes something to one that wants it); repay bonds when
## flush. Once a quarter's costs eat most of its takings, it adds no more trains or lines.
##
## With `naive`, it plays like someone who hasn't noticed the goods: it joins the nearest
## unconnected pairs of towns and puts a train on each (the 0.1 way to play), so the
## walkthrough can prove that choosing towns for their trade matters.

const REACTION := 2.0      # seconds before it notices a breakdown
const THINK := 3.0         # seconds between decisions
const LOCO_PREF := ["ten_wheeler", "american", "pioneer", "grasshopper"]
## Events worth saving cash for, coming or under way.
const BAD := ["strike", "winter", "panic"]
## Past this share of the takings going on costs, it stops adding trains and lines.
const SATURATED := 0.75
## How many of the best-looking pairs it routes when choosing a line.
const SHORTLIST := 6

var naive := false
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
	# A washed-out bridge: rebuild it as soon as the cash allows (a minute's thought).
	for i in world.lines.size():
		if world.washed_out(i) and world.cash >= float(world.lines[i].washed):
			world.rebuild_line(i)
			return
	# A perk is free: take one whenever one may be taken (the naive player ignores them).
	if not naive and world.perk_ready():
		for card: Dictionary in world.opportunities.duplicate():
			if world.is_perk(card) and world.take_card(int(card.id)) == "taken":
				return
	var bills: float = world.quarter_costs() * 1.2
	if world.cash < bills and world.bonds < world.bond_limit():
		world.sell_bond()
		return
	if world.bonds > 0 and world.cash > float(world.rules.bonds.size) + bills * 3.0 + 40.0:
		world.repay_bond()
		return
	# A sensible player stops adding trains and lines once the costs eat nearly all the
	# takings (they'd only add to the bills), but still reaches farther and starts works.
	var full := not naive and _saturated(world)
	var spare: float = world.cash - bills - 5.0 - _reserve(world)
	var loco := _loco(world)
	if loco.is_empty():
		return
	var plan := _naive_line(world) if naive else _best_line(world)
	if naive:
		if not plan.is_empty() and spare >= float(plan.cost) + float(loco.cost):
			world.build_line(plan.a, plan.b)
			world.add_train(world.lines.size() - 1, loco.id)
		return
	var crowded := _crowded_line(world)
	if crowded >= 0 and not full and spare >= float(loco.cost) and (plan.is_empty() or _lines_with_trains(world) >= 2):
		world.add_train(crowded, loco.id)
		return
	# Once the network has junctions, reaching farther (and new sources) beats yet another
	# line with its running costs: a sensible player turns to these as stocks run down.
	var next: Dictionary = world.next_engine()
	if not next.is_empty() and world.lines.size() >= 4 + 2 * world.engine and spare >= float(next.cost) + 5.0:
		world.upgrade_engines()
		return
	var industry := _best_industry(world)
	if not industry.is_empty() and spare >= float(world.rules.industry.cost) + 5.0:
		world.build_industry(industry.city, industry.good)
		return
	if not plan.is_empty() and not full and spare >= float(plan.cost) + float(loco.cost):
		world.build_line(plan.a, plan.b)
		world.add_train(world.lines.size() - 1, loco.id)
		return
	if full:
		return
	# Nothing affordable: borrow to build if the business can carry it.
	if not plan.is_empty() and world.bonds < world.bond_limit() and world.cash + float(world.rules.bonds.size) - bills - 5.0 >= float(plan.cost) + float(loco.cost) and world.history.size() >= 1 and world.history[-1].profit > 0.0:
		world.sell_bond()


## True when last quarter's costs ate most of its takings (the railroad has outgrown its
## trade).
func _saturated(world) -> bool:
	if world.history.is_empty():
		return false
	var last: Dictionary = world.history[-1]
	return float(last.costs) > float(last.revenue) * SATURATED


## Cash to put by when the forecast is bad (a strike, a winter or a panic next quarter):
## half a quarter's bills, so a lean quarter can't bankrupt it.
func _reserve(world) -> float:
	if naive or not (str(world.next_event.kind) in BAD or str(world.event.kind) in BAD):
		return 0.0
	return world.quarter_costs() * 0.5


## The best line to build next: {a, b, cost} or {}. Pairs are first scored as the crow
## flies, and only the most promising few are routed (routing every pair after every
## build stalled a frame).
func _best_line(world) -> Dictionary:
	var candidates := []
	for a in world.cities.size():
		for b in range(a + 1, world.cities.size()):
			if not world.city_open(a) or not world.city_open(b) or _connected(world, a, b):
				continue
			var distance: float = world.distance(a, b)
			if distance < 3.0:
				continue
			if not _trades(world, a, b):
				continue   # passengers alone don't pay for a new line and its train
			var value := _value(world, a, b, distance)
			candidates.append([value / (distance * 3.0 + 15.0), a, b, value])
	candidates.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var best := {}
	var best_score := 0.0
	for candidate: Array in candidates.slice(0, SHORTLIST):
		var plan: Dictionary = world.plan_line(candidate[1], candidate[2])
		if plan.path.is_empty():
			continue
		var score: float = candidate[3] / maxf(5.0, float(plan.cost) + 20.0)
		if score > best_score:
			best_score = score
			best = {"a": candidate[1], "b": candidate[2], "cost": plan.cost}
	return best


## What a line between two cities is worth a quarter, roughly: the crates each makes that
## the other wants (a quarter's refill plus some of the stock on hand), and passengers.
func _value(world, a: int, b: int, distance: float) -> float:
	var pay: float = float(world.rules.crates.base) + float(world.rules.crates.per_tile) * distance
	var value := 0.0
	for pair: Array in [[a, b], [b, a]]:
		var from: Dictionary = world.cities[pair[0]]
		for good: String in from.stock:
			if world.wants(pair[1], good):
				value += (world.refill(from, good) + float(from.stock[good]) / 3.0) * pay
	var passengers: float = (float(world.rules.city.passengers[int(world.cities[a].size)]) + float(world.rules.city.passengers[int(world.cities[b].size)])) * float(world.rules.quarter_seconds) * 0.5
	value += passengers * float(world.rules.rates.passengers) * distance
	return value


## True when one of the two makes something the other wants.
func _trades(world, a: int, b: int) -> bool:
	for good: String in world.cities[a].makes:
		if world.wants(b, good):
			return true
	for good: String in world.cities[b].makes:
		if world.wants(a, good):
			return true
	return false


## The naive player's next line: the nearest pair of open towns not yet joined.
func _naive_line(world) -> Dictionary:
	var best := {}
	var best_d := INF
	for a in world.cities.size():
		for b in range(a + 1, world.cities.size()):
			if not world.city_open(a) or not world.city_open(b) or _connected(world, a, b):
				continue
			var d: float = world.distance(a, b)
			if d < best_d:
				var plan: Dictionary = world.plan_line(a, b)
				if not plan.path.is_empty():
					best_d = d
					best = {"a": a, "b": b, "cost": plan.cost}
	return best


## A new industry worth starting: {city, good} for a town on the network where a crate
## of that good would find a buyer, or {}.
func _best_industry(world) -> Dictionary:
	if world.lines.size() < 3:
		return {}
	var best := {}
	var best_value := 25.0
	for city in world.cities.size():
		if not _served(world, city):
			continue
		for good: String in world.industry_options(city):
			var route: Dictionary = world.best_route(city, good, [city], world.engine_range())
			if route.is_empty():
				continue
			var value: float = float(route.value) * float(world.rules.industry.refill)
			if value > best_value:
				best_value = value
				best = {"city": city, "good": good}
	return best


func _connected(world, a: int, b: int) -> bool:
	for line: Dictionary in world.lines:
		if (int(line.a) == a and int(line.b) == b) or (int(line.a) == b and int(line.b) == a):
			return true
	return false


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


## A line with more waiting for it than its trains can carry: crates whose way on is this
## line, and passengers at its ends.
func _crowded_line(world) -> int:
	var best := -1
	var best_load := 0.0
	for i in world.lines.size():
		var line: Dictionary = world.lines[i]
		var count := 0
		for train: Dictionary in world.trains:
			if int(train.line) == i:
				count += 1
		if count == 0 or count >= 3 or world.washed_out(i):
			continue
		var crates := 0.0
		for end: int in [int(line.a), int(line.b)]:
			var city: Dictionary = world.cities[end]
			for good: String in city.stock:
				var route: Dictionary = world.best_route(end, good, [end], world.engine_range())
				if not route.is_empty() and int(route.lines[0]) == i:
					crates += floorf(float(city.stock[good]))
			crates += city.waiting.size() * 0.5   # changing trains: some of them for this line
		var passengers: float = world.cities[line.a].passengers + world.cities[line.b].passengers
		var load := crates / (2.0 * count) + passengers / (50.0 * count)
		if load > 1.5 and load > best_load:
			best_load = load
			best = i
	return best


func _loco(world) -> Dictionary:
	for id: String in LOCO_PREF:
		var loco: Dictionary = world.locomotive(id)
		if not loco.is_empty() and int(loco.year) <= world.year:
			return loco
	return {}
