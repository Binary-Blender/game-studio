extends RefCounted
## The railroad and its world, and every rule of Iron East: the map and its regions,
## cities and their cargo, track and lines, trains, the quarterly books, bonds, shares,
## the share price, breakdowns, bankruptcy and opening new regions. No drawing and no
## input: the board (scripts/board.gd) draws it and calls build_line(), add_train() and
## click_train(); tests and the walkthrough bot drive it the same way.
##
## Money is in $1,000s. Time advances in fixed TICKs so results don't depend on frame
## rate. Everything a save needs is in to_dict() / from_dict().

const Routing := preload("res://scripts/rail/routing.gd")
const TICK := 0.1

var map: Dictionary = {}
var rules: Dictionary = {}
var width := 0
var height := 0
var terrain: Array = []          # rows of characters
var cities: Array = []           # {id, name, cell, size, mill, market, region, passengers, goods}
var city_at := {}                # Vector2i -> city index
var links := {}                  # link_key(a, b) -> true: track between two neighbouring cells
var track := {}                  # Vector2i -> true: a cell with track
var lines: Array = []            # {a, b, path: Array[Vector2i], length}
var trains: Array = []           # see add_train()
var unlocked := 1                # regions open (map.regions[0 .. unlocked-1])

var cash := 0.0
var bonds := 0
var shares := 0
var player_shares := 0
var price := 0.0
var assets := 0.0                # what's been spent on track and trains (for the market)
var year := 1830
var quarter := 1
var quarter_time := 0.0
var revenue := 0.0               # this quarter so far
var history: Array = []          # {year, quarter, revenue, costs, profit, price}
## The highest fortune at any quarter's end: the score kept in the top fortunes.
var peak_fortune := 0.0
## The year that peak came (for the best fortunes list).
var peak_year := 0
## Stays the same for one railroad across saves, checkpoints and tries again, so the best
## fortunes list holds each railroad once.
var run_id := ""
## Bond interest owed so far this quarter (charged for the time each bond is held), and
## repairs paid this quarter: both go on the quarter's books.
var interest_owed := 0.0
var repairs := 0.0
## The quarter (index into history) the current region's goal counts from.
var goal_from := 0
## "playing" or "bankrupt"
var state := "playing"
## Bumped by anything that changes what the board draws (track, trains, cities' needs).
var version := 0
var events: Array = []
var rng := RandomNumberGenerator.new()

var _routes := {}               # "a|b" -> [path, cost] while the track and regions stay as they are
var _routes_key := ""
var _costs := PackedFloat32Array()
var _tick := 0.0
var _elapsed := 0.0
var _next_breakdown := INF
var _next_train_id := 1


func setup(map_data: Dictionary, rules_data: Dictionary, seed_value: int = 1) -> void:
	map = map_data.duplicate(true)
	rules = rules_data.duplicate(true)
	width = int(map.size[0])
	height = int(map.size[1])
	terrain = map.terrain.duplicate()
	cities = []
	city_at = {}
	for c: Dictionary in map.cities:
		var city := c.duplicate(true)
		city.passengers = 0.0
		city.goods = 0.0
		city_at[Vector2i(int(c.cell[0]), int(c.cell[1]))] = cities.size()
		cities.append(city)
	var start: Dictionary = rules.start
	cash = float(start.cash)
	peak_fortune = 0.0
	peak_year = year
	run_id = "%08x" % (seed_value & 0xffffffff)
	interest_owed = 0.0
	repairs = 0.0
	goal_from = 0
	shares = int(start.shares)
	player_shares = int(start.player_shares)
	price = float(start.price)
	year = int(start.year)
	rng.seed = seed_value
	_next_breakdown = float(rules.breakdowns.first)


# --- the map -------------------------------------------------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func ground(cell: Vector2i) -> String:
	return terrain[cell.y][cell.x]


## The region a cell belongs to (index into map.regions), or -1.
func region_of(cell: Vector2i) -> int:
	for i in map.regions.size():
		var r: Array = map.regions[i].rect
		if cell.x >= int(r[0]) and cell.y >= int(r[1]) and cell.x < int(r[0]) + int(r[2]) and cell.y < int(r[1]) + int(r[3]):
			return i
	return -1


func is_open(cell: Vector2i) -> bool:
	var r := region_of(cell)
	return r >= 0 and r < unlocked


func city_open(index: int) -> bool:
	return int(cities[index].region) < unlocked


func city_cell(index: int) -> Vector2i:
	return Vector2i(int(cities[index].cell[0]), int(cities[index].cell[1]))


## How far apart two cities are as the crow flies, in tiles: what a delivery pays by (a
## winding route costs time, not extra fares).
func distance(a: int, b: int) -> float:
	return Vector2(city_cell(a)).distance_to(Vector2(city_cell(b)))


func link_key(a: Vector2i, b: Vector2i) -> int:
	return Routing.link(a.y * width + a.x, b.y * width + b.x, width * height)


## The two cells a link joins.
func link_cells(key: int) -> Array:
	var cells := width * height
	var a := key / cells
	var b := key % cells
	return [Vector2i(a % width, a / width), Vector2i(b % width, b / width)]


func has_link(a: Vector2i, b: Vector2i) -> bool:
	return links.has(link_key(a, b))


## What one new tile of track costs on this cell (INF where it can't go).
func tile_cost(cell: Vector2i) -> float:
	if not is_open(cell):
		return INF
	return float(rules.track_cost.get(ground(cell), INF))


# --- building -------------------------------------------------------------------------

## The cheapest route for a line between two cities: {ok, reason, path, cost, length}.
func plan_line(a: int, b: int) -> Dictionary:
	var result := {"ok": false, "reason": "", "path": [], "cost": 0.0, "length": 0.0}
	if a == b or a < 0 or b < 0:
		result.reason = "Drag to another city"
		return result
	if not city_open(a) or not city_open(b):
		result.reason = "That region isn't open yet"
		return result
	for line: Dictionary in lines:
		if (int(line.a) == a and int(line.b) == b) or (int(line.a) == b and int(line.b) == a):
			result.reason = "Already connected"
			return result
	var route := _route(a, b)
	var path: Array = route[0]
	if path.is_empty():
		result.reason = "No way through"
		return result
	var cost: float = route[1]
	result.ok = true
	result.path = path
	result.cost = snappedf(cost, 0.1)
	result.length = Routing.length_of(path)
	if cash < result.cost:
		result.ok = false
		result.reason = "Not enough money"
	return result


## The cheapest path between two cities and what its new track costs: [path, cost].
## Routes only change when track is laid or a region opens, so they're kept until then
## (the bot and the drag preview ask for the same ones over and over).
func _route(a: int, b: int) -> Array:
	var key := "%d|%d" % [links.size(), unlocked]
	if key != _routes_key:
		_routes_key = key
		_routes.clear()
		_costs.resize(width * height)
		for y in height:
			for x in width:
				_costs[y * width + x] = tile_cost(Vector2i(x, y))
	var pair := "%d|%d" % [a, b]
	if not _routes.has(pair):
		var path := Routing.find(city_cell(a), city_cell(b), _costs, links, width, height)
		var cost := 0.0
		for i in range(1, path.size()):
			if not has_link(path[i - 1], path[i]):
				var d: Vector2i = path[i] - path[i - 1]
				cost += tile_cost(path[i]) * (1.41421356 if d.x != 0 and d.y != 0 else 1.0)
		_routes[pair] = [path, cost]
	return _routes[pair]


## Builds the line if it can be; returns "built" or the reason it can't.
func build_line(a: int, b: int) -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	var plan := plan_line(a, b)
	if not plan.ok:
		return plan.reason
	cash -= plan.cost
	assets += plan.cost
	var path: Array = plan.path
	for i in path.size():
		track[path[i]] = true
		if i > 0:
			links[link_key(path[i - 1], path[i])] = true
	lines.append({"a": a, "b": b, "path": path, "length": plan.length, "distance": distance(a, b)})
	version += 1
	events.append({"kind": "built", "line": lines.size() - 1, "cost": plan.cost})
	return "built"


## The locomotives on sale this year.
func locomotives_for_sale() -> Array:
	return rules.locomotives.filter(func(l: Dictionary) -> bool: return int(l.year) <= year)


func locomotive(id: String) -> Dictionary:
	for l: Dictionary in rules.locomotives:
		if l.id == id:
			return l
	return {}


## Buys a locomotive for a line; returns "added" or the reason it can't.
func add_train(line_index: int, loco_id: String) -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	if line_index < 0 or line_index >= lines.size():
		return "Pick a line first"
	var loco := locomotive(loco_id)
	if loco.is_empty() or int(loco.year) > year:
		return "Not built yet"
	if cash < float(loco.cost):
		return "Not enough money"
	cash -= float(loco.cost)
	assets += float(loco.cost)
	var line: Dictionary = lines[line_index]
	trains.append({"id": _next_train_id, "line": line_index, "loco": loco_id, "pos": 0.0, "dir": 1, "at": int(line.a),
		"state": "loading", "timer": float(rules.load_seconds), "passengers": 0.0, "goods": 0.0, "broken": 0.0, "earned": 0.0})
	_next_train_id += 1
	version += 1
	events.append({"kind": "train", "line": line_index, "loco": loco_id})
	return "added"


## A click on a train: fixes it if it's broken down. Returns "fixed" or "".
func click_train(index: int) -> String:
	var train: Dictionary = trains[index]
	if train.broken <= 0.0 or state != "playing":
		return ""
	var cost := float(rules.breakdowns.fix_cost)
	cash -= cost
	repairs += cost
	train.broken = 0.0
	version += 1
	events.append({"kind": "fixed", "train": index, "cost": cost})
	return "fixed"


# --- money -----------------------------------------------------------------------------

func bond_limit() -> int:
	return int(rules.bonds.limit) + int(rules.bonds.limit_per_region) * (unlocked - 1)


func sell_bond() -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	if bonds >= bond_limit():
		return "No more credit"
	bonds += 1
	cash += float(rules.bonds.size)
	events.append({"kind": "bond_sold"})
	return "sold"


func repay_bond() -> String:
	if bonds <= 0:
		return "No bonds to repay"
	if cash < float(rules.bonds.size):
		return "Not enough money"
	bonds -= 1
	cash -= float(rules.bonds.size)
	events.append({"kind": "bond_repaid"})
	return "repaid"


## Issues one share at the market price (less the discount): cash in, your stake diluted.
func issue_share() -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	if shares >= int(rules.shares.limit):
		return "No more shares to issue"
	var raised := price * float(rules.shares.issue_discount)
	cash += raised
	shares += 1
	price *= 0.97   # a little dilution straight away; the market settles it at the quarter
	events.append({"kind": "share_issued", "raised": raised})
	return "issued"


func fortune() -> float:
	return player_shares * price


func stake() -> float:
	return float(player_shares) / float(shares)


## Profit over the last four quarters (fewer at the start).
## Only quarters from `since` (an index into history) count.
func annual_profit(since := 0) -> float:
	var total := 0.0
	for report: Dictionary in history.slice(maxi(since, history.size() - 4)):
		total += float(report.profit)
	return total


## Quarters in a row (to the latest) that made a profit.
func profit_streak(since := 0) -> int:
	var streak := 0
	for i in range(history.size() - 1, since - 1, -1):
		if float(history[i].profit) <= 0.0:
			break
		streak += 1
	return streak


## What this quarter's books will charge: running every train and the track's upkeep,
## the repairs paid, and the bonds' interest (owed so far, plus the rest of the quarter
## at today's bonds).
func quarter_costs() -> float:
	var left := 1.0 - quarter_time / float(rules.quarter_seconds)
	return _running_costs() + repairs + interest_owed + bonds * _interest_per_quarter() * left


## Roughly the cash there'll be once this quarter's bills are paid: today's cash, plus
## fares for the rest of the quarter at last quarter's pace, minus the bills still to pay
## (repairs were paid when they were made).
func cash_at_close() -> float:
	var left := 1.0 - quarter_time / float(rules.quarter_seconds)
	var pace := float(history[-1].revenue) if not history.is_empty() else 0.0
	return cash + pace * left - (quarter_costs() - repairs)


## How the quarter's end looks after spending `spend` now: "ok" (the cash covers the
## bills), "borrow" (it won't, but the bank will lend enough), or "danger" (bankruptcy).
func outlook(spend := 0.0) -> String:
	var after := cash_at_close() - spend
	if after >= 0.0:
		return "ok"
	if after + (bond_limit() - bonds) * float(rules.bonds.size) >= 0.0:
		return "borrow"
	return "danger"


## What building a planned line adds to this quarter: its cost now, plus the upkeep of
## its new tiles, charged in full at the close.
func plan_spend(plan: Dictionary) -> float:
	var fresh := 0
	for cell: Vector2i in plan.get("path", []):
		if not track.has(cell):
			fresh += 1
	return float(plan.get("cost", 0.0)) + fresh * float(rules.track_upkeep)


func _running_costs() -> float:
	var running := 0.0
	for train: Dictionary in trains:
		running += float(locomotive(train.loco).running)
	return running + track.size() * float(rules.track_upkeep)


func _interest_per_quarter() -> float:
	return float(rules.bonds.size) * float(rules.bonds.interest) / 4.0


## The goal for opening the next region, and how close the railroad is:
## {has_next, name, annual, need_annual, streak, need_streak, met}.
func goal() -> Dictionary:
	if unlocked >= map.regions.size():
		return {"has_next": false}
	var g: Dictionary = map.regions[unlocked - 1].goal
	var annual := annual_profit(goal_from)
	var streak := profit_streak(goal_from)
	return {"has_next": true, "name": map.regions[unlocked].name, "annual": annual, "need_annual": float(g.annual_profit),
		"streak": streak, "need_streak": int(g.profitable_quarters),
		"met": annual >= float(g.annual_profit) and streak >= int(g.profitable_quarters)}


# --- the clock ----------------------------------------------------------------------------

func update(delta: float) -> void:
	if state != "playing":
		return
	_tick += delta
	while _tick >= TICK and state == "playing":
		_tick -= TICK
		_step(TICK)


func _step(dt: float) -> void:
	_elapsed += dt
	var c: Dictionary = rules.city
	for city: Dictionary in cities:
		if int(city.region) >= unlocked:
			continue
		city.passengers = minf(float(c.passenger_cap[city.size]), city.passengers + float(c.passengers[city.size]) * dt)
		if city.mill:
			city.goods = minf(float(c.goods_cap), city.goods + float(c.goods) * dt)
	for i in trains.size():
		_move(i, dt)
	if _elapsed >= _next_breakdown:
		_next_breakdown = _elapsed + (float(rules.breakdowns.every) if _break_down() else 1.0)
	interest_owed += bonds * _interest_per_quarter() * dt / float(rules.quarter_seconds)
	quarter_time += dt
	if quarter_time >= float(rules.quarter_seconds):
		quarter_time -= float(rules.quarter_seconds)
		_end_quarter()


func _move(index: int, dt: float) -> void:
	var train: Dictionary = trains[index]
	if train.broken > 0.0:
		train.broken += dt
		return
	var line: Dictionary = lines[train.line]
	if train.state == "loading":
		train.timer -= dt
		if train.timer <= 0.0:
			_load(train, line)
			train.state = "moving"
		return
	var speed := float(locomotive(train.loco).speed)
	train.pos += speed * dt * train.dir
	if train.pos >= line.length or train.pos <= 0.0:
		train.pos = clampf(train.pos, 0.0, line.length)
		train.at = int(line.b) if train.dir > 0 else int(line.a)
		_unload(index, train, line)
		train.dir = -train.dir
		train.state = "loading"
		train.timer = float(rules.load_seconds)


## At a station: take on passengers (for the other end) and goods (if the other end
## wants them and this town makes them).
func _load(train: Dictionary, line: Dictionary) -> void:
	var here: Dictionary = cities[train.at]
	var there: Dictionary = cities[int(line.b) if train.at == int(line.a) else int(line.a)]
	var loco := locomotive(train.loco)
	var riders := minf(float(here.passengers), float(loco.passengers))
	here.passengers -= riders
	train.passengers = riders
	train.goods = 0.0
	if here.mill and there.market:
		var freight := minf(float(here.goods), float(loco.goods))
		here.goods -= freight
		train.goods = freight


func _unload(index: int, train: Dictionary, line: Dictionary) -> void:
	var rates: Dictionary = rules.rates
	var paid: float = (train.passengers * float(rates.passengers) + train.goods * float(rates.goods)) * float(line.distance)
	if paid > 0.0:
		cash += paid
		revenue += paid
		train.earned += paid
		events.append({"kind": "delivered", "train": index, "city": train.at, "paid": paid})
	train.passengers = 0.0
	train.goods = 0.0


## Breaks a random moving train down; false when there's none.
func _break_down() -> bool:
	var candidates := []
	for i in trains.size():
		if trains[i].broken <= 0.0 and trains[i].state == "moving":
			candidates.append(i)
	if candidates.is_empty():
		return false
	var index: int = candidates[rng.randi_range(0, candidates.size() - 1)]
	trains[index].broken = 0.001
	version += 1
	events.append({"kind": "breakdown", "train": index})
	return true


## The quarterly books: pay the costs, report, move the share price, then check for
## bankruptcy (a negative balance with no credit left) and the next region's goal.
func _end_quarter() -> void:
	var costs := _running_costs() + interest_owed
	cash -= costs
	costs += repairs   # on the books, but paid already, when they were made
	interest_owed = 0.0
	repairs = 0.0
	var profit := revenue - costs
	var report := {"year": year, "quarter": quarter, "revenue": revenue, "costs": costs, "profit": profit, "price_before": price}
	revenue = 0.0
	history.append(report)
	_move_price()
	report.price = price
	if fortune() > peak_fortune:
		peak_fortune = fortune()
		peak_year = year
	quarter += 1
	if quarter > 4:
		quarter = 1
		year += 1
		for loco: Dictionary in rules.locomotives:
			if int(loco.year) == year:
				events.append({"kind": "new_locomotive", "loco": loco.id})
	events.append({"kind": "quarter", "report": report})
	if cash < 0.0:
		# A bond to cover the shortfall if there's credit; otherwise it's over.
		while cash < 0.0 and bonds < bond_limit():
			sell_bond()
			events.append({"kind": "emergency_bond"})
		if cash < 0.0:
			state = "bankrupt"
			price = 0.0   # the shares are worthless (the peak fortune stays the score)
			events.append({"kind": "bankrupt"})
			return
	var g := goal()
	if g.get("has_next", false) and g.met:
		_open_region()


## Moves the price part of the way toward what the company is worth, with a little noise.
func _move_price() -> void:
	var m: Dictionary = rules.market
	var worth := cash - bonds * float(rules.bonds.size) + assets * float(m.asset_factor) + annual_profit() * float(m.profit_multiple)
	var target := maxf(float(m.min_price), worth / float(shares))
	price += (target - price) * float(m.pull)
	price *= 1.0 + rng.randf_range(-float(m.noise), float(m.noise))
	price = maxf(float(m.min_price), price)


func _open_region() -> void:
	var region: Dictionary = map.regions[unlocked]
	unlocked += 1
	goal_from = history.size()   # the next goal counts only from here
	cash += float(region.get("investment", 0))
	version += 1
	events.append({"kind": "region", "region": unlocked - 1, "investment": float(region.get("investment", 0))})


# --- saving -----------------------------------------------------------------------------

## Everything needed to carry on later (the map and rules come from data, by id).
func to_dict() -> Dictionary:
	var city_cargo := []
	for city: Dictionary in cities:
		city_cargo.append([city.passengers, city.goods])
	var saved_lines := []
	for line: Dictionary in lines:
		saved_lines.append({"a": line.a, "b": line.b, "path": line.path.map(func(c: Vector2i) -> Array: return [c.x, c.y])})
	return {"version": 1, "unlocked": unlocked, "cash": cash, "bonds": bonds, "shares": shares,
		"player_shares": player_shares, "price": price, "assets": assets, "year": year, "quarter": quarter,
		"quarter_time": quarter_time, "revenue": revenue, "history": history.duplicate(true), "state": state,
		"cities": city_cargo, "lines": saved_lines, "trains": trains.duplicate(true), "elapsed": _elapsed,
		"next_breakdown": _next_breakdown, "next_train_id": _next_train_id, "peak_fortune": peak_fortune,
		"peak_year": peak_year, "run_id": run_id, "interest_owed": interest_owed, "repairs": repairs, "goal_from": goal_from,
		# As text: JSON numbers are doubles, and a 64-bit state loses its low bits.
		"seed": str(rng.seed), "rng_state": str(rng.state)}


## True when `saved` has everything from_dict() needs, of the right kinds (a damaged or
## hand-edited save is refused, never half-loaded).
static func valid_save(saved: Dictionary) -> bool:
	const NUMBERS := ["unlocked", "cash", "bonds", "shares", "player_shares", "price", "assets", "year", "quarter", "quarter_time", "revenue", "elapsed", "next_breakdown", "next_train_id"]
	for key: String in ["seed", "rng_state"]:
		if not str(saved.get(key, "")).is_valid_int():
			return false
	for key: String in NUMBERS:
		if not typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT]:
			return false
	if not (saved.get("history") is Array and saved.get("cities") is Array and saved.get("lines") is Array and saved.get("trains") is Array and saved.get("state") in ["playing", "bankrupt"]):
		return false
	if int(saved.unlocked) < 1 or int(saved.shares) < 1 or int(saved.player_shares) < 0:
		return false
	for report: Variant in saved.history:
		if not report is Dictionary:
			return false
		for key: String in ["year", "quarter", "revenue", "costs", "profit", "price", "price_before"]:
			if not typeof(report.get(key)) in [TYPE_INT, TYPE_FLOAT]:
				return false
	for cargo: Variant in saved.cities:
		if not (cargo is Array and cargo.size() == 2 and typeof(cargo[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(cargo[1]) in [TYPE_INT, TYPE_FLOAT]):
			return false
	for line: Variant in saved.lines:
		if not (line is Dictionary and typeof(line.get("a")) in [TYPE_INT, TYPE_FLOAT] and typeof(line.get("b")) in [TYPE_INT, TYPE_FLOAT] and line.get("path") is Array and line.path.size() >= 2):
			return false
		for cell: Variant in line.path:
			if not (cell is Array and cell.size() == 2 and typeof(cell[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(cell[1]) in [TYPE_INT, TYPE_FLOAT]):
				return false
	for train: Variant in saved.trains:
		if not train is Dictionary or not train.get("loco") is String or not train.get("state") in ["loading", "moving"]:
			return false
		for key: String in ["id", "line", "pos", "dir", "at", "timer", "passengers", "goods", "broken", "earned"]:
			if not typeof(train.get(key)) in [TYPE_INT, TYPE_FLOAT]:
				return false
		if int(train.line) < 0 or int(train.line) >= saved.lines.size():
			return false
	return true


## A saved line's path: on the map, each step to a neighbouring cell, from city a to b.
func _path_ok(path: Array, a: int, b: int) -> bool:
	if path.size() < 2 or path[0] != city_cell(a) or path[-1] != city_cell(b):
		return false
	for i in path.size():
		if not in_bounds(path[i]) or (i > 0 and (absi(path[i].x - path[i - 1].x) > 1 or absi(path[i].y - path[i - 1].y) > 1 or path[i] == path[i - 1])):
			return false
	return true


## An optional number from a save, or the default.
static func _number(saved: Dictionary, key: String, default: float) -> float:
	return float(saved[key]) if typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT] else default


func from_dict(saved: Dictionary, map_data: Dictionary, rules_data: Dictionary) -> void:
	setup(map_data, rules_data, int(str(saved.seed)))
	rng.state = int(str(saved.rng_state))
	unlocked = int(saved.unlocked)
	cash = float(saved.cash)
	bonds = int(saved.bonds)
	shares = int(saved.shares)
	player_shares = int(saved.player_shares)
	price = float(saved.price)
	assets = float(saved.assets)
	year = int(saved.year)
	quarter = int(saved.quarter)
	quarter_time = float(saved.quarter_time)
	revenue = float(saved.revenue)
	history = saved.history.duplicate(true)
	state = str(saved.state)
	_elapsed = float(saved.elapsed)
	_next_breakdown = float(saved.next_breakdown)
	_next_train_id = int(saved.next_train_id)
	peak_year = int(_number(saved, "peak_year", year))
	run_id = str(saved.get("run_id", run_id))
	interest_owed = maxf(0.0, _number(saved, "interest_owed", 0.0))
	repairs = maxf(0.0, _number(saved, "repairs", 0.0))
	goal_from = clampi(int(_number(saved, "goal_from", 0)), 0, history.size())
	peak_fortune = _number(saved, "peak_fortune", 0.0)
	for i in mini(cities.size(), saved.cities.size()):
		cities[i].passengers = float(saved.cities[i][0])
		cities[i].goods = float(saved.cities[i][1])
	var line_index := {}   # saved line -> loaded line (a dropped line shifts the rest)
	for saved_index in saved.lines.size():
		var line: Dictionary = saved.lines[saved_index]
		if int(line.a) < 0 or int(line.b) < 0 or int(line.a) >= cities.size() or int(line.b) >= cities.size():
			continue   # a city this version doesn't have: drop the line (and its trains, below)
		var path: Array = line.path.map(func(p: Array) -> Vector2i: return Vector2i(int(p[0]), int(p[1])))
		if not _path_ok(path, int(line.a), int(line.b)):
			continue   # damaged, or the map changed under it
		for i in path.size():
			track[path[i]] = true
			if i > 0:
				links[link_key(path[i - 1], path[i])] = true
		line_index[saved_index] = lines.size()
		lines.append({"a": int(line.a), "b": int(line.b), "path": path, "length": Routing.length_of(path), "distance": distance(int(line.a), int(line.b))})
	for t: Dictionary in saved.trains:
		if locomotive(str(t.loco)).is_empty() or not line_index.has(int(t.line)):
			continue
		var train := t.duplicate(true)
		for key in ["id", "line", "dir", "at"]:
			train[key] = int(train[key])
		train.line = line_index[train.line]
		var line: Dictionary = lines[train.line]
		if not train.at in [int(line.a), int(line.b)] or not train.dir in [-1, 1]:
			train.merge({"at": int(line.a), "pos": 0.0, "dir": 1, "state": "loading"}, true)
		train.pos = clampf(float(train.pos), 0.0, float(line.length))
		trains.append(train)
	version += 1
