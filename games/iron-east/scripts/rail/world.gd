extends RefCounted
## The railroad and its world, and every rule of Iron East: the map and its regions,
## cities (passengers, and the goods each makes and wants), track and lines, trains,
## crates riding the network, engines and new industries, the quarterly books, bonds,
## shares, the share price, breakdowns, bankruptcy and opening new regions. No drawing
## and no input: the board (scripts/board.gd) draws it and calls build_line(),
## add_train() and click_train(); tests and the walkthrough bot drive it the same way.
##
## Goods: each city makes some goods (a stock of crates, full at the start, refilling
## slowly) and wants others. A crate rides the network, changing trains where lines
## meet, to the farthest city that wants it (as the crow flies from where it was made),
## by the fewest lines, no more lines than the engines' range, and it must stop at the
## first city on its way that wants it. It pays a base for each line ridden plus a rate x
## that crow-flies distance, so a detour earns only the small base, and a long haul
## across the network earns most. Passengers ride one line and pay by distance: the
## steady income that never runs out.
##
## Opportunities (0.3): a row of cards. Goals are paid when met (the first line into a town,
## an order of crates for a town, delivering every good); perks are taken, one a quarter
## (a land grant or engineers for the next line, a boom of crates, a free industry, a
## hotel paying for every crate delivered to its town). Major lines (map data) pay once
## for joining two far-apart towns through the railroad's own lines. Bonuses count as
## revenue.
##
## Events (0.4): each quarter has an event, announced a quarter ahead so the player can
## get ready: usually calm, or a hard winter (slower trains, more breakdowns), a bank
## panic (the share price falls, bond interest doubles), a strike (dearer running costs),
## a boom (one good's crates pay double), a harvest (one good refills twice as fast) or a
## fair (crowds in one town). effect() is how much the quarter's event multiplies a rule.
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
## {id, name, cell, size, region, makes, wants, industry, passengers, stock, waiting}:
## stock is crates on hand per good made (fractions refill); waiting holds crates
## changing trains here ({good, seen: cities visited (the first is where it was made),
## hops: lines ridden}).
var cities: Array = []
var city_at := {}                # Vector2i -> city index
var links := {}                  # link_key(a, b) -> true: track between two neighbouring cells
var track := {}                  # Vector2i -> true: a cell with track
var lines: Array = []            # {a, b, path: Array[Vector2i], length}
var trains: Array = []           # see add_train()
var unlocked := 1                # regions open (map.regions[0 .. unlocked-1])
var engine := 0                  # index into rules.engines: how far crates may travel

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
var freight := 0.0               # the part of it crates paid
var bonuses := 0.0               # the part of it goals and major lines paid
var crates_delivered := 0        # this quarter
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
## The cards on offer: {id, kind, city, good, need, have, reward} (see _make_card()).
var opportunities: Array = []
## Perks held: "land_grant" and "engineers" (true until a line uses them), "hotels" (cities).
var perks := {"land_grant": false, "engineers": false, "hotels": []}
var goods_delivered := {}        # good -> true: every good ever delivered
var majors_done: Array = []      # indices into map.major_lines already joined
var perk_quarter := -1           # history.size() when the last perk was taken (one a quarter)
var _next_card_id := 1
## This quarter's event and the next one's (announced a quarter ahead): {kind, good, city}.
var event := {"kind": "calm", "good": "", "city": -1}
var next_event := {"kind": "calm", "good": "", "city": -1}

## Bumped by anything that changes where crates can go (lines, trains, regions, a load).
var network_version := 0
var _network_version := -1      # the network_version _lines_at and _running were built for
var _lines_at := {}             # city -> line indices that end there
var _running := {}              # line index -> true when a train runs on it
var _best_routes := {}          # best_route() answers until the network changes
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
		city.industry = ""
		city.stock = {}
		for good: String in city.makes:
			city.stock[good] = stock_cap(city, good)
		city.waiting = []
		city_at[Vector2i(int(c.cell[0]), int(c.cell[1]))] = cities.size()
		cities.append(city)
	var start: Dictionary = rules.start
	cash = float(start.cash)
	engine = 0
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
	opportunities = []
	perks = {"land_grant": false, "engineers": false, "hotels": []}
	goods_delivered = {}
	majors_done = []
	perk_quarter = -1
	_next_card_id = 1
	event = CALM.duplicate()
	next_event = CALM.duplicate()   # the first event comes in the third quarter
	# The first row: deliver every good, a bounty, an order, and a perk.
	_add_card(_make_card("variety"))
	_draw_card(["connect"])
	_draw_card(["deliver"])
	_draw_card(PERKS)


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


# --- goods ------------------------------------------------------------------------------

func good_info(id: String) -> Dictionary:
	for g: Dictionary in rules.goods:
		if g.id == id:
			return g
	return {}


func wants(city: int, good: String) -> bool:
	return good in cities[city].wants


## How many crates of a good a city holds when full, and how many it makes a quarter.
func stock_cap(city: Dictionary, good: String) -> float:
	if good == city.get("industry", ""):
		return float(rules.industry.stock)
	return float(rules.city.stock[int(city.size)])


func refill(city: Dictionary, good: String) -> float:
	var per_quarter := float(rules.industry.refill) if good == city.get("industry", "") else float(rules.city.refill[int(city.size)])
	return per_quarter * effect("refill", good)


## What a crate made in `origin` earns delivered to `to` after riding `lines` lines.
func crate_value(origin: int, to: int, lines_ridden: int) -> float:
	return float(rules.crates.base) * lines_ridden + float(rules.crates.per_tile) * distance(origin, to)


## What a crate earns riding one line from end to end (for estimates).
func crate_pay(line: Dictionary) -> float:
	return crate_value(int(line.a), int(line.b), 1)


## How many lines a crate may ride with today's engines.
func engine_range() -> int:
	return int(rules.engines[engine].range)


## The next engine upgrade ({range, cost}), or {} at the best.
func next_engine() -> Dictionary:
	return rules.engines[engine + 1] if engine + 1 < rules.engines.size() else {}


func upgrade_engines() -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	var next := next_engine()
	if next.is_empty():
		return "These are the best engines"
	if cash < float(next.cost):
		return "Not enough money"
	cash -= float(next.cost)
	assets += float(next.cost)
	engine += 1
	version += 1
	events.append({"kind": "engines", "range": engine_range(), "cost": float(next.cost)})
	return "upgraded"


## The goods a new industry in this city could make: ones it doesn't already make or
## want. Empty once it has had one (one per city), or while its region is closed.
func industry_options(city: int) -> Array:
	var c: Dictionary = cities[city]
	if c.industry != "" or not city_open(city):
		return []
	var out := []
	for g: Dictionary in rules.goods:
		if not g.id in c.makes and not g.id in c.wants:
			out.append(g.id)
	return out


## Starts a new industry: the city makes `good` from now on, with a full stock.
func build_industry(city: int, good: String, free := false) -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	if not good in industry_options(city):
		return "%s can't take that industry" % cities[city].name
	var cost := 0.0 if free else float(rules.industry.cost)
	if cash < cost:
		return "Not enough money"
	cash -= cost
	assets += cost
	var c: Dictionary = cities[city]
	c.industry = good
	c.makes.append(good)
	c.stock[good] = stock_cap(c, good)
	version += 1
	events.append({"kind": "industry", "city": city, "good": good, "cost": cost})
	return "built"


## The best way on for a crate of `good` now at `from`: {lines, to, value} (value: what
## it would pay on arrival, counting `hops_done` lines already ridden), or {} when no city
## it may reach wants it. The best is the city that wants it farthest (as the crow flies)
## from where it was made (`seen[0]`, else `from`), by the fewest lines: a breadth-first
## search over lines that have trains, never into a city in `seen`, not through a city
## that wants it (it must stop at the first), at most `hops_left` lines. Answers are kept
## until `network_version` changes; treat them as read-only.
func best_route(from: int, good: String, seen: Array, hops_left: int, hops_done := 0) -> Dictionary:
	_refresh_network()
	var origin: int = int(seen[0]) if not seen.is_empty() else from
	var visited := {}
	for city: Variant in seen:
		visited[int(city)] = true
	visited[from] = true
	var names := PackedStringArray()
	for city: int in visited:
		names.append(str(city))
	names.sort()
	var key := "%d|%d|%s|%s|%d|%d" % [from, origin, good, ",".join(names), hops_left, hops_done]
	if _best_routes.has(key):
		return _best_routes[key]
	var best := {}
	var came := {}          # city -> [previous city, line] on the fewest-lines way there
	var frontier := [from]
	var hops := 0
	while not frontier.is_empty() and hops < hops_left:
		hops += 1
		var next_frontier := []
		for at: int in frontier:
			for index: int in _lines_at.get(at, []):
				if not _running.has(index):
					continue
				var line: Dictionary = lines[index]
				var other := int(line.b) if int(line.a) == at else int(line.a)
				if visited.has(other):
					continue
				visited[other] = true
				came[other] = [at, index]
				if wants(other, good):
					var far := distance(origin, other)
					if best.is_empty() or far > float(best.far) + 0.001:
						best = {"to": other, "far": far, "hops": hops}
				else:
					next_frontier.append(other)
		frontier = next_frontier
	if not best.is_empty():
		var route := []
		var at: int = best.to
		while at != from:
			route.push_front(came[at][1])
			at = came[at][0]
		best.lines = route
		best.value = crate_value(origin, best.to, hops_done + int(best.hops))
	_best_routes[key] = best
	return best


## Which lines meet at each city, and which have trains: rebuilt when anything changes.
func _refresh_network() -> void:
	if _network_version == network_version:
		return
	_network_version = network_version
	_lines_at.clear()
	_running.clear()
	_best_routes.clear()
	for i in lines.size():
		for end: int in [int(lines[i].a), int(lines[i].b)]:
			if not _lines_at.has(end):
				_lines_at[end] = []
			_lines_at[end].append(i)
	for train: Dictionary in trains:
		if not washed_out(int(train.line)):
			_running[int(train.line)] = true


## Crates on hand to ship from a city (whole crates of every good it makes).
func crates_at(city: int) -> int:
	var total := 0
	for good: String in cities[city].stock:
		total += int(cities[city].stock[good])
	return total


# --- opportunities ------------------------------------------------------------------------

const GOALS := ["connect", "deliver"]
const PERKS := ["land_grant", "engineers", "boom", "works", "hotel"]


func is_perk(card: Dictionary) -> bool:
	return card.kind in PERKS


## True when a perk can be taken now (one a quarter).
func perk_ready() -> bool:
	return state == "playing" and perk_quarter != history.size()


func served(city: int) -> bool:
	_refresh_network()
	return _lines_at.has(city)


## A new card of `kind`, or {} when there's no sensible one (every town already served,
## and so on). Its town and good are chosen now, so a card says exactly what it does.
func _make_card(kind: String) -> Dictionary:
	var o: Dictionary = rules.opportunities
	var open := []
	for i in cities.size():
		if city_open(i):
			open.append(i)
	var taken := {}   # "kind|city|good" already on offer
	for card: Dictionary in opportunities:
		taken["%s|%d|%s" % [card.kind, int(card.city), card.good]] = true
	var options := []
	match kind:
		"variety":
			if goods_delivered.size() < rules.goods.size() and not taken.has("variety|-1|"):
				return {"kind": kind, "city": -1, "good": "", "need": rules.goods.size(), "have": goods_delivered.size(), "reward": float(o.variety)}
			return {}
		"connect":
			for city: int in open:
				if not served(city) and not taken.has("connect|%d|" % city):
					options.append([city, ""])
		"deliver":
			var made := {}
			for city: int in open:
				for good: String in cities[city].makes:
					made[good] = true
			for city: int in open:
				for good: String in cities[city].wants:
					if made.has(good) and not taken.has("deliver|%d|%s" % [city, good]):
						options.append([city, good])
		"land_grant", "engineers":
			if not perks[kind] and not taken.has("%s|-1|" % kind):
				options.append([-1, ""])
		"boom":
			for city: int in open:
				for good: String in cities[city].makes:
					if not taken.has("boom|%d|%s" % [city, good]):
						options.append([city, good])
		"works":
			var towns := {}
			for card: Dictionary in opportunities:
				if card.kind == "works":
					towns[int(card.city)] = true
			for city: int in open:
				if towns.has(city):
					continue
				for good: String in industry_options(city):
					options.append([city, good])
		"hotel":
			for city: int in open:
				if not city in perks.hotels and not taken.has("hotel|%d|" % city):
					options.append([city, ""])
	if options.is_empty():
		return {}
	var pick: Array = options[rng.randi_range(0, options.size() - 1)]
	var card := {"kind": kind, "city": pick[0], "good": pick[1], "need": 0, "have": 0, "reward": 0.0}
	match kind:
		"connect":
			card.reward = float(o.connect)
		"deliver":
			card.need = int(o.deliver.crates)
			card.reward = float(o.deliver.reward)
		"boom":
			card.need = int(o.boom)
	return card


func _add_card(card: Dictionary) -> void:
	if card.is_empty():
		return
	card.id = _next_card_id
	_next_card_id += 1
	opportunities.append(card)
	version += 1
	events.append({"kind": "card", "card": card})


## Adds a card of one of `kinds` (a few tries, as some kinds may have nothing to offer).
func _draw_card(kinds: Array) -> void:
	for attempt in 8:
		var card := _make_card(kinds[rng.randi_range(0, kinds.size() - 1)])
		if not card.is_empty():
			_add_card(card)
			return


func card_by_id(id: int) -> Dictionary:
	for card: Dictionary in opportunities:
		if int(card.id) == id:
			return card
	return {}


## Takes a perk card; returns "taken" or why not.
func take_card(id: int) -> String:
	var card := card_by_id(id)
	if card.is_empty() or not is_perk(card):
		return "That isn't on offer"
	if state != "playing":
		return "The railroad is bankrupt"
	if not perk_ready():
		return "One perk a quarter: the next one after the books close"
	var city := int(card.city)
	match card.kind:
		"land_grant", "engineers":
			perks[card.kind] = true
			_route_key_reset()
		"boom":
			var c: Dictionary = cities[city]
			if not card.good in c.stock:
				return "%s doesn't make that any more" % c.name
			c.stock[card.good] = float(c.stock[card.good]) + int(card.need)
		"works":
			if build_industry(city, card.good, true) != "built":
				opportunities.erase(card)
				version += 1
				return "%s can't take that industry now" % cities[city].name
		"hotel":
			perks.hotels.append(city)
	opportunities.erase(card)
	perk_quarter = history.size()
	version += 1
	events.append({"kind": "perk", "card": card})
	return "taken"


## Pays a goal card and takes it off the row.
func _claim(card: Dictionary) -> void:
	opportunities.erase(card)
	_bonus(float(card.reward))
	version += 1
	events.append({"kind": "claimed", "card": card})


func _bonus(amount: float) -> void:
	cash += amount
	revenue += amount
	bonuses += amount


## Goals that a new line can meet: the first line into a town, and major lines.
func _check_network_goals() -> void:
	for card: Dictionary in opportunities.duplicate():
		if card.kind == "connect" and served(int(card.city)):
			_claim(card)
	var majors: Array = map.get("major_lines", [])
	for i in majors.size():
		if i in majors_done:
			continue
		var a := city_index(str(majors[i].a))
		var b := city_index(str(majors[i].b))
		if a >= 0 and b >= 0 and joined(a, b):
			majors_done.append(i)
			_bonus(float(majors[i].reward))
			version += 1
			events.append({"kind": "major", "major": i, "reward": float(majors[i].reward)})


## Goals that deliveries can meet, and hotels' pay: `goods` were just delivered to `city`.
## Returns the hotel's pay.
func _delivered(city: int, goods: Array) -> float:
	for good: String in goods:
		goods_delivered[good] = true
	for card: Dictionary in opportunities.duplicate():
		if card.kind == "deliver" and int(card.city) == city:
			card.have = mini(int(card.need), int(card.have) + goods.count(card.good))
			if int(card.have) >= int(card.need):
				_claim(card)
		elif card.kind == "variety":
			card.have = goods_delivered.size()
			if int(card.have) >= int(card.need):
				_claim(card)
	if city in perks.hotels:
		return float(rules.opportunities.hotel) * goods.size()
	return 0.0


func city_index(id: String) -> int:
	for i in cities.size():
		if cities[i].id == id:
			return i
	return -1


## True when the railroad's own lines join two cities (through any others).
func joined(a: int, b: int) -> bool:
	_refresh_network()
	var seen := {a: true}
	var frontier := [a]
	while not frontier.is_empty():
		var next := []
		for at: int in frontier:
			for index: int in _lines_at.get(at, []):
				var line: Dictionary = lines[index]
				var other := int(line.b) if int(line.a) == at else int(line.a)
				if other == b:
					return true
				if not seen.has(other):
					seen[other] = true
					next.append(other)
		frontier = next
	return false


func _route_key_reset() -> void:
	_routes_key = ""


# --- building -------------------------------------------------------------------------

## The cheapest route for a line between two cities: {ok, reason, path, cost, length}.
## The cost is the new track, a fee per tile for running over track already laid, and the
## line's station fee: no line is free, and a long one costs more even on shared track.
func plan_line(a: int, b: int) -> Dictionary:
	var result := {"ok": false, "reason": "", "path": [], "cost": 0.0, "length": 0.0, "perks": []}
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
	result.perks = []
	if perks.land_grant and float(route[2]) > 0.0:
		cost -= float(route[2])
		result.perks.append("land_grant")
	if perks.engineers and float(route[3]) > 0.0:
		cost -= float(route[3]) / 2.0
		result.perks.append("engineers")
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
		var stations := {}   # every other city's cell: a line never runs through a third city
		for i in cities.size():
			if i != a and i != b:
				stations[city_cell(i).y * width + city_cell(i).x] = true
		var shared := float(rules.track_cost.shared)
		var path := Routing.find(city_cell(a), city_cell(b), _costs, links, width, height, stations, shared)
		var cost := float(rules.line_fee)
		var flat := 0.0    # new track on open land (a land grant pays it)
		var water := 0.0   # bridges (engineers halve them)
		for i in range(1, path.size()):
			var d: Vector2i = path[i] - path[i - 1]
			var length := 1.41421356 if d.x != 0 and d.y != 0 else 1.0
			if has_link(path[i - 1], path[i]):
				cost += shared * length
			else:
				var tile := tile_cost(path[i]) * length
				cost += tile
				match ground(path[i]):
					".":
						flat += tile
					"~":
						water += tile
		_routes[pair] = [path, cost, flat, water]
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
	lines.append({"a": a, "b": b, "path": path, "length": plan.length, "distance": distance(a, b), "washed": 0.0})
	version += 1
	network_version += 1
	for perk: String in plan.perks:
		perks[perk] = false   # used up by this line
	events.append({"kind": "built", "line": lines.size() - 1, "cost": plan.cost})
	_check_network_goals()   # after "built", so a bounty's news follows the track's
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
		"state": "loading", "timer": float(rules.load_seconds), "passengers": 0.0, "crates": [], "broken": 0.0, "earned": 0.0})
	_next_train_id += 1
	version += 1
	network_version += 1
	events.append({"kind": "train", "line": line_index, "loco": loco_id})
	return "added"


## A click on a train: fixes it if it's broken down, for the repair bill drawn when it
## broke. Returns "fixed" or "".
func click_train(index: int) -> String:
	var train: Dictionary = trains[index]
	if train.broken <= 0.0 or state != "playing":
		return ""
	var cost := repair_bill(train)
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


## A quarter's profit from running the railroad: its profit less one-off bonuses (goal
## cards, major lines), which don't show a steady business.
static func running_profit(report: Dictionary) -> float:
	return float(report.profit) - float(report.get("bonuses", 0.0))


## Running profit (less bonuses) over the last four quarters.
func annual_running_profit() -> float:
	var total := 0.0
	for report: Dictionary in history.slice(maxi(0, history.size() - 4)):
		total += running_profit(report)
	return total


## Quarters in a row (to the latest) whose running profit was more than `at_least`.
func profit_streak(since := 0, at_least := 0.0) -> int:
	var streak := 0
	for i in range(history.size() - 1, since - 1, -1):
		if running_profit(history[i]) <= at_least:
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
	return running * effect("running") + track.size() * float(rules.track_upkeep)


func _interest_per_quarter() -> float:
	return float(rules.bonds.size) * float(rules.bonds.interest) / 4.0 * effect("interest")


## The goal for opening the next region, and how close the railroad is:
## {has_next, name, need_profit, streak, need_streak, last_profit, met}: a profit of at
## least need_profit a quarter, need_streak quarters in a row (since the region opened),
## so a one-off windfall (a town's first stock of crates) can't open it alone. Bonuses
## don't count (running_profit()).
func goal() -> Dictionary:
	if unlocked >= map.regions.size():
		return {"has_next": false}
	var g: Dictionary = map.regions[unlocked - 1].goal
	var need := float(g.quarter_profit)
	var streak := profit_streak(goal_from, need - 0.001)
	var last := running_profit(history[-1]) if history.size() > goal_from else 0.0
	return {"has_next": true, "name": map.regions[unlocked].name, "need_profit": need, "streak": streak,
		"need_streak": int(g.quarters), "last_profit": last, "met": streak >= int(g.quarters)}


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
	for i in cities.size():
		var city: Dictionary = cities[i]
		if int(city.region) >= unlocked:
			continue
		city.passengers = minf(float(c.passenger_cap[city.size]), city.passengers + float(c.passengers[city.size]) * effect("passengers", "", i) * dt)
		for good: String in city.stock:
			var have := float(city.stock[good])
			if have < stock_cap(city, good):   # a boom can leave more than full; refilling waits
				city.stock[good] = minf(stock_cap(city, good), have + refill(city, good) * dt / float(rules.quarter_seconds))
	for i in trains.size():
		_move(i, dt)
	if _elapsed >= _next_breakdown:
		_next_breakdown = _elapsed + (float(rules.breakdowns.every) / effect("breakdowns") if _break_down() else 1.0)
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
	if float(line.get("washed", 0.0)) > 0.0:
		return   # the bridge is out: it waits where it is until it's rebuilt
	if train.state == "loading":
		train.timer -= dt
		if train.timer <= 0.0:
			_load(train, line)
			train.state = "moving"
		return
	var speed := float(locomotive(train.loco).speed) * effect("speed")
	train.pos += speed * dt * train.dir
	if train.pos >= line.length or train.pos <= 0.0:
		train.pos = clampf(train.pos, 0.0, line.length)
		train.at = int(line.b) if train.dir > 0 else int(line.a)
		_unload(index, train, line)
		train.dir = -train.dir
		train.state = "loading"
		train.timer = float(rules.load_seconds)


## At a station: take on passengers (for the other end), then crates whose best way on is
## this line: first crates changing trains here, then fresh ones, the best-paying first.
func _load(train: Dictionary, line: Dictionary) -> void:
	var here: Dictionary = cities[train.at]
	var loco := locomotive(train.loco)
	var riders := minf(float(here.passengers), float(loco.passengers))
	here.passengers -= riders
	train.passengers = riders
	train.crates = []
	var room := int(loco.crates)
	var reach := engine_range()
	var staying := []
	for crate: Dictionary in here.waiting:
		if train.crates.size() < room:
			var on := best_route(train.at, crate.good, crate.seen, reach - int(crate.hops), int(crate.hops))
			if not on.is_empty() and int(on.lines[0]) == int(train.line):
				train.crates.append(crate)
				continue
		staying.append(crate)
	here.waiting = staying
	var fresh := []
	for good: String in here.stock:
		if float(here.stock[good]) >= 1.0:
			var route := best_route(train.at, good, [train.at], reach)
			if not route.is_empty() and int(route.lines[0]) == int(train.line):
				fresh.append([float(route.value), good])
	fresh.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for option: Array in fresh:
		var good: String = option[1]
		while train.crates.size() < room and float(here.stock[good]) >= 1.0:
			here.stock[good] = float(here.stock[good]) - 1.0
			train.crates.append({"good": good, "seen": [int(train.at)], "hops": 0})


## At the end of the line: passengers pay by distance; each crate is delivered if this
## city wants it (paid by crate_value()), or waits here to change trains.
func _unload(index: int, train: Dictionary, line: Dictionary) -> void:
	var paid: float = train.passengers * float(rules.rates.passengers) * float(line.distance)
	var delivered := []
	var by_crate := 0.0
	var here: Dictionary = cities[train.at]
	for crate: Dictionary in train.crates:
		crate.hops = int(crate.hops) + 1
		crate.seen.append(int(train.at))
		if wants(train.at, crate.good):
			by_crate += crate_value(int(crate.seen[0]), int(train.at), int(crate.hops)) * effect("pay", crate.good)
			delivered.append(crate.good)
		else:
			here.waiting.append(crate)
	var hotel := 0.0
	if not delivered.is_empty():
		hotel = _delivered(int(train.at), delivered)
		if hotel > 0.0:
			_bonus(hotel)   # a bonus: in revenue and cash, not toward the region's goal
	paid += by_crate
	freight += by_crate
	crates_delivered += delivered.size()
	if paid > 0.0:
		cash += paid
		revenue += paid
		train.earned += paid
		events.append({"kind": "delivered", "train": index, "city": train.at, "paid": paid + hotel, "goods": delivered})
	train.passengers = 0.0
	train.crates = []


## What fixing a broken train costs: the bill drawn when it broke, within the rules' range.
func repair_bill(train: Dictionary) -> float:
	var bill: Array = rules.breakdowns.fix_cost
	return clampf(float(train.get("fix_cost", bill[0])) if typeof(train.get("fix_cost")) in [TYPE_INT, TYPE_FLOAT] else float(bill[0]), float(bill[0]), float(bill[1]))


## Breaks a random moving train down; false when there's none.
func _break_down() -> bool:
	var candidates := []
	for i in trains.size():
		if trains[i].broken <= 0.0 and trains[i].state == "moving" and not washed_out(int(trains[i].line)):
			candidates.append(i)   # not one standing at a washed-out bridge
	if candidates.is_empty():
		return false
	var index: int = candidates[rng.randi_range(0, candidates.size() - 1)]
	trains[index].broken = 0.001
	# The repair bill, whole thousands between the rules' least and most.
	var bill: Array = rules.breakdowns.fix_cost
	trains[index].fix_cost = float(rng.randi_range(int(bill[0]), int(bill[1])))
	version += 1
	events.append({"kind": "breakdown", "train": index, "cost": trains[index].fix_cost})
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
	var report := {"year": year, "quarter": quarter, "revenue": revenue, "freight": freight, "bonuses": bonuses, "crates": crates_delivered, "costs": costs, "profit": profit, "price_before": price}
	revenue = 0.0
	freight = 0.0
	bonuses = 0.0
	crates_delivered = 0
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
	_turn_event()
	var g := goal()
	if g.get("has_next", false) and g.met:
		_open_region()
	# A new card each quarter while there's room on the row.
	if opportunities.size() < int(rules.opportunities.max):
		_draw_card(GOALS + PERKS)


## Moves the price part of the way toward what the company is worth, with a little noise.
func _move_price() -> void:
	var m: Dictionary = rules.market
	# Bonuses count only as the cash they brought: earnings are valued on running profit.
	var worth := cash - bonds * float(rules.bonds.size) + assets * float(m.asset_factor) + annual_running_profit() * float(m.profit_multiple)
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
	network_version += 1
	_route_key_reset()
	events.append({"kind": "region", "region": unlocked - 1, "investment": float(region.get("investment", 0))})


# --- events -------------------------------------------------------------------------------

const CALM := {"kind": "calm", "good": "", "city": -1}


## An event kind's numbers from the rules ({} for calm or an unknown kind).
func event_info(kind: String) -> Dictionary:
	for info: Dictionary in rules.events.kinds:
		if info.id == kind:
			return info
	return {}


## How much this quarter's event multiplies `key` (speed, breakdowns, price, interest,
## running, pay, refill, passengers): 1 when it doesn't touch it, or names another good
## or town.
func effect(key: String, good := "", city := -1) -> float:
	var info := event_info(str(event.kind))
	if not info.has(key):
		return 1.0
	if str(event.good) != "" and good != str(event.good):
		return 1.0
	if int(event.city) >= 0 and city != int(event.city):
		return 1.0
	return float(info[key])


## The next quarter starts: last quarter's forecast comes true and the one after is drawn.
func _turn_event() -> void:
	var was := effect("breakdowns")
	event = next_event
	next_event = _draw_event()
	# The time to the next breakdown was set at the old event's rate: rescale what's left,
	# so a winter's extra breakdowns fall in the winter, all of them.
	if is_finite(_next_breakdown) and _next_breakdown > _elapsed:
		_next_breakdown = _elapsed + (_next_breakdown - _elapsed) * was / effect("breakdowns")
	if event.kind == "panic":
		price = maxf(float(rules.market.min_price), price * float(event_info("panic").price))
	if event.kind == "flood":
		_wash_out()
	version += 1
	if event.kind != "calm":
		events.append({"kind": "event", "event": event.duplicate()})


## A quarter's event: calm, or a kind by its weight (never the same kind twice running),
## with its good or town chosen now so the forecast says exactly what's coming.
func _draw_event() -> Dictionary:
	var options := [[float(rules.events.calm), "calm"]]
	var total := float(rules.events.calm)
	for info: Dictionary in rules.events.kinds:
		if info.id != event.kind:
			options.append([float(info.weight), str(info.id)])
			total += float(info.weight)
	var roll := rng.randf() * total
	var kind := "calm"
	for option: Array in options:
		roll -= float(option[0])
		kind = option[1]
		if roll < 0.0:
			break
	var made := {}
	var wanted := {}
	var crowds := []
	for i in cities.size():
		if not city_open(i):
			continue
		for good: String in cities[i].makes:
			made[good] = true
		for good: String in cities[i].wants:
			wanted[good] = true
		if int(cities[i].size) >= 2:
			crowds.append(i)
	var picks := []
	match kind:
		"boom":
			picks = made.keys().filter(func(g: String) -> bool: return wanted.has(g))
		"harvest":
			picks = made.keys()
		"fair":
			picks = crowds
		_:
			return {"kind": kind, "good": "", "city": -1}
	if picks.is_empty():
		return CALM.duplicate()
	picks.sort()   # the same draw from the same seed, whatever order the keys came in
	var pick: Variant = picks[rng.randi_range(0, picks.size() - 1)]
	if kind == "fair":
		return {"kind": kind, "good": "", "city": int(pick)}
	return {"kind": kind, "good": str(pick), "city": -1}


## The cells of a line where it crosses water (its bridges).
func bridges(index: int) -> Array:
	return lines[index].path.filter(func(c: Vector2i) -> bool: return ground(c) == "~")


## What rebuilding a line's washed-out bridges costs (or would, were they washed out).
func rebuild_cost(index: int) -> float:
	var info := event_info("flood")
	if info.is_empty():
		return 0.0
	return maxf(float(info.get("rebuild_min", 8)), float(info.get("rebuild_per_bridge", 3)) * bridges(index).size())


func washed_out(index: int) -> bool:
	return index >= 0 and index < lines.size() and float(lines[index].get("washed", 0.0)) > 0.0


## A flood: the busiest line with a bridge (most trains; a tie drawn at random) washes out.
## Its trains stand until it's rebuilt (rebuild_line()). Nothing happens if no line
## crosses water.
func _wash_out() -> void:
	var best := []
	var most := -1
	for i in lines.size():
		if washed_out(i) or bridges(i).is_empty():
			continue
		var count := 0
		for train: Dictionary in trains:
			if int(train.line) == i:
				count += 1
		if count > most:
			most = count
			best = [i]
		elif count == most:
			best.append(i)
	if best.is_empty():
		return
	var index: int = best[rng.randi_range(0, best.size() - 1)]
	lines[index].washed = rebuild_cost(index)
	version += 1
	network_version += 1
	events.append({"kind": "washout", "line": index, "cost": lines[index].washed})


## Rebuilds a washed-out line's bridges, for rebuild_cost(). Returns "rebuilt" or a reason.
func rebuild_line(index: int) -> String:
	if state != "playing":
		return "The railroad is bankrupt"
	if not washed_out(index):
		return "Nothing to rebuild"
	var cost := float(lines[index].washed)
	cash -= cost
	repairs += cost
	lines[index].washed = 0.0
	version += 1
	network_version += 1
	events.append({"kind": "rebuilt", "line": index, "cost": cost})
	return "rebuilt"


## A saved event, or calm if it's missing or names something this version doesn't have.
func _event(saved: Variant) -> Dictionary:
	if not saved is Dictionary:
		return CALM.duplicate()
	var kind := str(saved.get("kind", ""))
	var good := str(saved.get("good", ""))
	var city := int(_number(saved, "city", -1))
	if event_info(kind).is_empty():
		return CALM.duplicate()
	var needs_good := kind in ["boom", "harvest"]
	if needs_good != (good != "") or (good != "" and good_info(good).is_empty()):
		return CALM.duplicate()
	if (kind == "fair") != (city >= 0) or city >= cities.size():
		return CALM.duplicate()
	return {"kind": kind, "good": good, "city": city}


# --- saving -----------------------------------------------------------------------------

## Everything needed to carry on later (the map and rules come from data, by id).
func to_dict() -> Dictionary:
	var city_cargo := []
	for city: Dictionary in cities:
		city_cargo.append({"passengers": city.passengers, "industry": city.industry, "stock": city.stock.duplicate(), "waiting": city.waiting.duplicate(true)})
	var saved_lines := []
	for line: Dictionary in lines:
		saved_lines.append({"a": line.a, "b": line.b, "path": line.path.map(func(c: Vector2i) -> Array: return [c.x, c.y]), "washed": float(line.get("washed", 0.0))})
	return {"version": 2, "layout": int(map.get("layout", 1)), "unlocked": unlocked, "engine": engine, "cash": cash, "bonds": bonds, "shares": shares,
		"player_shares": player_shares, "price": price, "assets": assets, "year": year, "quarter": quarter,
		"quarter_time": quarter_time, "revenue": revenue, "freight": freight, "crates_delivered": crates_delivered, "history": history.duplicate(true), "state": state,
		"cities": city_cargo, "lines": saved_lines, "trains": trains.duplicate(true), "elapsed": _elapsed,
		"next_breakdown": _next_breakdown, "next_train_id": _next_train_id, "peak_fortune": peak_fortune,
		"peak_year": peak_year, "run_id": run_id, "interest_owed": interest_owed, "repairs": repairs, "goal_from": goal_from,
		"bonuses": bonuses, "opportunities": opportunities.duplicate(true), "perks": perks.duplicate(true), "goods_delivered": goods_delivered.keys(),
		"majors_done": majors_done.duplicate(), "perk_quarter": perk_quarter, "next_card_id": _next_card_id,
		"event": event.duplicate(), "next_event": next_event.duplicate(),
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
		# Version 1 (0.1): [passengers, goods]. Version 2: {passengers, industry, stock, waiting}.
		if cargo is Array:
			if not (cargo.size() == 2 and typeof(cargo[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(cargo[1]) in [TYPE_INT, TYPE_FLOAT]):
				return false
			continue
		if not (cargo is Dictionary and typeof(cargo.get("passengers")) in [TYPE_INT, TYPE_FLOAT] and cargo.get("industry", "") is String and cargo.get("stock") is Dictionary and cargo.get("waiting") is Array):
			return false
		for good: Variant in cargo.stock:
			if not (good is String and typeof(cargo.stock[good]) in [TYPE_INT, TYPE_FLOAT]):
				return false
		for crate: Variant in cargo.waiting:
			if not _crate_ok(crate):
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
		if not train.get("crates", []) is Array:
			return false
		for crate: Variant in train.get("crates", []):
			if not _crate_ok(crate):
				return false
		for key: String in ["id", "line", "pos", "dir", "at", "timer", "passengers", "broken", "earned"]:
			if not typeof(train.get(key)) in [TYPE_INT, TYPE_FLOAT]:
				return false
		if int(train.line) < 0 or int(train.line) >= saved.lines.size():
			return false
	return true


## A saved crate: {good, seen: [city indices, at least where it was made], hops}.
static func _crate_ok(crate: Variant) -> bool:
	if not (crate is Dictionary and crate.get("good") is String and crate.get("seen") is Array and not crate.seen.is_empty() and typeof(crate.get("hops")) in [TYPE_INT, TYPE_FLOAT]):
		return false
	for city: Variant in crate.seen:
		if not typeof(city) in [TYPE_INT, TYPE_FLOAT]:
			return false
	return true


## A loaded crate, or null if it names a good or city this version doesn't have.
func _crate(saved: Dictionary) -> Variant:
	if good_info(str(saved.good)).is_empty():
		return null
	var seen := []
	for city: Variant in saved.seen:
		if int(city) < 0 or int(city) >= cities.size():
			return null
		seen.append(int(city))
	# Never more lines ridden than the best engines allow, or it could never move again.
	var most := int(rules.engines[rules.engines.size() - 1].range) - 1
	return {"good": str(saved.good), "seen": seen, "hops": clampi(int(saved.hops), 0, most)}


## A saved line's path: on the map, each step to a neighbouring cell, from city a to b.
func _path_ok(path: Array, a: int, b: int) -> bool:
	if path.size() < 2 or path[0] != city_cell(a) or path[-1] != city_cell(b):
		return false
	for i in path.size():
		if not in_bounds(path[i]) or (i > 0 and (absi(path[i].x - path[i - 1].x) > 1 or absi(path[i].y - path[i - 1].y) > 1 or path[i] == path[i - 1])):
			return false
	return true


## Cards, perks and goals from a save (0.2 saves have none: they keep the fresh row
## setup() dealt). Anything malformed or naming an unknown town or good is dropped.
func _load_opportunities(saved: Dictionary) -> void:
	if not saved.get("opportunities") is Array:
		# A 0.2 save: setup() dealt a row against an empty map. A bounty for a town already
		# served would pay for nothing, and majors already joined were joined before they
		# paid: drop the one, count the other as done.
		opportunities = opportunities.filter(func(c: Dictionary) -> bool: return not (c.kind == "connect" and served(int(c.city))))
		var majors: Array = map.get("major_lines", [])
		for i in majors.size():
			var a := city_index(str(majors[i].a))
			var b := city_index(str(majors[i].b))
			if a >= 0 and b >= 0 and joined(a, b) and not i in majors_done:
				majors_done.append(i)
		return
	opportunities = []
	for card: Variant in saved.opportunities:
		if not (card is Dictionary and str(card.get("kind", "")) in GOALS + PERKS + ["variety"]):
			continue
		var city := int(_number(card, "city", -1))
		var good := str(card.get("good", ""))
		if city < -1 or city >= cities.size() or (good != "" and good_info(good).is_empty()):
			continue
		if city < 0 and not str(card.kind) in ["variety", "land_grant", "engineers"]:
			continue   # every other card names a town
		opportunities.append({"id": int(_number(card, "id", 0)), "kind": str(card.kind), "city": city, "good": good,
			"need": maxi(0, int(_number(card, "need", 0))), "have": maxi(0, int(_number(card, "have", 0))), "reward": maxf(0.0, _number(card, "reward", 0.0))})
	var held: Variant = saved.get("perks", {})
	if held is Dictionary:
		perks.land_grant = held.get("land_grant", false) == true
		perks.engineers = held.get("engineers", false) == true
		perks.hotels = []
		for city: Variant in held.get("hotels", []):
			if typeof(city) in [TYPE_INT, TYPE_FLOAT] and int(city) >= 0 and int(city) < cities.size() and not int(city) in perks.hotels:
				perks.hotels.append(int(city))
	goods_delivered = {}
	for good: Variant in saved.get("goods_delivered", []):
		if good is String and not good_info(good).is_empty():
			goods_delivered[good] = true
	majors_done = []
	for i: Variant in saved.get("majors_done", []):
		if typeof(i) in [TYPE_INT, TYPE_FLOAT] and int(i) >= 0 and int(i) < map.get("major_lines", []).size() and not int(i) in majors_done:
			majors_done.append(int(i))
	perk_quarter = int(_number(saved, "perk_quarter", -1))
	_next_card_id = maxi(1, int(_number(saved, "next_card_id", 1)))
	for card: Dictionary in opportunities:
		_next_card_id = maxi(_next_card_id, int(card.id) + 1)
	bonuses = clampf(_number(saved, "bonuses", 0.0), 0.0, revenue)


## How far track saved on map layout `from` must move to sit on this map (the map grew
## to the west or north since): the sum of map.layout_shifts from that layout on.
func layout_shift(from: int) -> Vector2i:
	var shift := Vector2i.ZERO
	var shifts: Array = map.get("layout_shifts", [])
	for k in range(maxi(1, from), int(map.get("layout", 1))):
		if k - 1 < shifts.size():
			shift += Vector2i(int(shifts[k - 1][0]), int(shifts[k - 1][1]))
	return shift


## An optional number from a save, or the default.
static func _number(saved: Dictionary, key: String, default: float) -> float:
	return float(saved[key]) if typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT] else default


func from_dict(saved: Dictionary, map_data: Dictionary, rules_data: Dictionary) -> void:
	setup(map_data, rules_data, int(str(saved.seed)))
	rng.state = int(str(saved.rng_state))
	unlocked = int(saved.unlocked)
	engine = clampi(int(_number(saved, "engine", 0)), 0, rules.engines.size() - 1)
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
	freight = clampf(_number(saved, "freight", 0.0), 0.0, revenue)
	crates_delivered = maxi(0, int(_number(saved, "crates_delivered", 0)))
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
		var cargo: Variant = saved.cities[i]
		if cargo is Array:
			cities[i].passengers = float(cargo[0])   # a 0.1 save: its goods don't carry over
			continue
		var city: Dictionary = cities[i]
		city.passengers = float(cargo.passengers)
		if str(cargo.get("industry", "")) in industry_options(i):
			city.industry = str(cargo.industry)
			city.makes.append(city.industry)
		for good: String in city.makes:
			# A boom can leave a stock past full; keep that, within reason.
			var most := stock_cap(city, good) + float(rules.opportunities.boom) * 4.0
			city.stock[good] = clampf(_number(cargo.stock, good, stock_cap(city, good)), 0.0, most)
		for saved_crate: Variant in cargo.waiting:
			var crate: Variant = _crate(saved_crate)
			if crate != null:
				city.waiting.append(crate)
	var shift := layout_shift(int(_number(saved, "layout", 1)))
	var line_index := {}   # saved line -> loaded line (a dropped line shifts the rest)
	for saved_index in saved.lines.size():
		var line: Dictionary = saved.lines[saved_index]
		if int(line.a) < 0 or int(line.b) < 0 or int(line.a) >= cities.size() or int(line.b) >= cities.size():
			continue   # a city this version doesn't have: drop the line (and its trains, below)
		var path: Array = line.path.map(func(p: Array) -> Vector2i: return Vector2i(int(p[0]), int(p[1])) + shift)
		if not _path_ok(path, int(line.a), int(line.b)):
			continue   # damaged, or the map changed under it
		for i in path.size():
			track[path[i]] = true
			if i > 0:
				links[link_key(path[i - 1], path[i])] = true
		line_index[saved_index] = lines.size()
		lines.append({"a": int(line.a), "b": int(line.b), "path": path, "length": Routing.length_of(path), "distance": distance(int(line.a), int(line.b))})
		# A washed-out bridge (from 0.9): what rebuilding it costs, never more than now.
		var washed := maxf(0.0, _number(line, "washed", 0.0))
		if washed > 0.0:
			lines[-1].washed = minf(washed, rebuild_cost(lines.size() - 1))
	for t: Dictionary in saved.trains:
		if locomotive(str(t.loco)).is_empty() or not line_index.has(int(t.line)):
			continue
		var train := t.duplicate(true)
		for key in ["id", "line", "dir", "at"]:
			train[key] = int(train[key])
		train.line = line_index[train.line]
		var line: Dictionary = lines[train.line]
		var reset: bool = not train.at in [int(line.a), int(line.b)] or not train.dir in [-1, 1]
		if reset:
			train.merge({"at": int(line.a), "pos": 0.0, "dir": 1, "state": "loading"}, true)
		train.pos = clampf(float(train.pos), 0.0, float(line.length))
		train.erase("goods")   # a 0.1 train's load
		var crates := []
		for saved_crate: Variant in t.get("crates", []):
			var crate: Variant = _crate(saved_crate)
			if crate != null:
				crates.append(crate)
		if reset:
			cities[int(line.a)].waiting.append_array(crates)   # set down at the station, not lost
			crates = []
		train.crates = crates
		trains.append(train)
	version += 1
	network_version += 1
	_load_opportunities(saved)   # after the lines: an old save's row is checked against them
	event = _event(saved.get("event"))   # a 0.3 save: calm, and calm ahead
	next_event = _event(saved.get("next_event"))
