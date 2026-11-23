extends RefCounted
## Iron East's rules (scripts/rail/world.gd and routing.gd), on a small test map and the
## real one: routing and its costs, sharing track, building refusals, trains carrying and
## being paid, the quarter's books, bonds and shares, the share price, breakdowns,
## bankruptcy, opening a region, and saving and loading.

const World := preload("res://scripts/rail/world.gd")
const Routing := preload("res://scripts/rail/routing.gd")
const DB := preload("res://scripts/db.gd")

## A 10 x 6 test map: a river down column 5, hills in column 7, a closed region on the right.
const TEST_MAP := {
	"size": [10, 6],
	"terrain": ["....~..^..", "....~..^..", "....~..^..", "....~..^..", "....~..^..", "....~..^.."],
	"cities": [
		{"id": "a", "name": "Ayton", "cell": [0, 2], "size": 3, "mill": true, "market": true, "region": 0},
		{"id": "b", "name": "Beeville", "cell": [3, 2], "size": 2, "mill": false, "market": true, "region": 0},
		{"id": "c", "name": "Ceeburg", "cell": [6, 2], "size": 1, "mill": true, "market": false, "region": 0},
		{"id": "d", "name": "Deeport", "cell": [9, 2], "size": 1, "mill": false, "market": true, "region": 1},
	],
	"regions": [
		{"id": "west", "name": "West", "rect": [0, 0, 9, 6], "goal": {"annual_profit": 10, "profitable_quarters": 1}, "investment": 0, "intro": ""},
		{"id": "east", "name": "East", "rect": [9, 0, 1, 6], "goal": {"annual_profit": 999, "profitable_quarters": 9}, "investment": 25, "intro": ""},
	],
}


func make(seed_value := 1) -> World:
	var w := World.new()
	w.setup(TEST_MAP, DB.rules(), seed_value)
	return w


func run(t) -> void:
	var rules := DB.rules()
	var costs: Dictionary = rules.track_cost

	# --- routing and building ---
	var w := make()
	var plan := w.plan_line(0, 1)
	t.check(plan.ok and plan.path.size() == 4 and is_equal_approx(plan.cost, float(costs["."]) * 3.0), "a straight line over land costs 3 land tiles")
	t.check(is_equal_approx(w.distance(0, 1), 3.0), "distance is as the crow flies")
	var across := w.plan_line(1, 2)
	t.check(across.ok and across.cost >= float(costs["~"]), "crossing the river pays for a bridge")
	t.check(w.plan_line(0, 0).reason != "" and not w.plan_line(0, 0).ok, "a line to the same city is refused")
	t.check(w.plan_line(2, 3).reason == "That region isn't open yet", "a line into a closed region is refused")
	var start_cash := w.cash
	t.check(w.build_line(0, 1) == "built" and is_equal_approx(w.cash, start_cash - plan.cost), "building pays the planned cost")
	t.check(w.build_line(1, 0) == "Already connected", "the same pair can't be joined twice")
	var shared := w.plan_line(0, 2)
	t.check(shared.ok and shared.cost <= w.plan_line(1, 2).cost + 0.01, "a new line rides existing track for free")
	var fresh := 0
	for cell: Vector2i in shared.path:
		if not w.track.has(cell):
			fresh += 1
	t.check(fresh < shared.path.size() and is_equal_approx(w.plan_spend(shared), shared.cost + fresh * float(rules.track_upkeep)), "what a plan adds to the quarter: its cost plus upkeep on its new tiles only")
	var poor := make()
	poor.cash = 1.0
	t.check(poor.build_line(0, 1) == "Not enough money" and poor.lines.is_empty(), "no money, no track")
	var flat := PackedFloat32Array()
	flat.resize(60)
	flat.fill(1.0)
	var path := Routing.find(Vector2i(0, 0), Vector2i(3, 3), flat, {}, 10, 6)
	t.check(path.size() == 4 and path[0] == Vector2i(0, 0) and path[3] == Vector2i(3, 3), "routing goes diagonally when it's cheapest")
	var wall := flat.duplicate()
	for y in 6:
		wall[y * 10 + 2] = INF
	t.check(Routing.find(Vector2i(0, 0), Vector2i(3, 0), wall, {}, 10, 6).is_empty(), "no route through an impassable wall")
	var bridge := {Routing.link(1, 2, 60): true, Routing.link(2, 3, 60): true}
	var along := Routing.find(Vector2i(0, 0), Vector2i(4, 0), wall, bridge, 10, 6)
	t.check(along.size() == 5 and along[2] == Vector2i(2, 0), "existing track crosses even ground that's impassable for new track")

	# --- trains ---
	t.check(w.add_train(0, "pioneer") == "Not built yet", "a locomotive can't be bought before its year")
	t.check(w.add_train(5, "grasshopper") == "Pick a line first", "a train needs a real line")
	var before := w.cash
	t.check(w.add_train(0, "grasshopper") == "added" and is_equal_approx(w.cash, before - float(w.locomotive("grasshopper").cost)), "buying a train pays its cost")
	var paid := 0.0
	var deliveries := 0
	for i in 300:
		w.update(World.TICK)
	for e: Dictionary in w.events:
		if e.kind == "delivered":
			paid += float(e.paid)
			deliveries += 1
	t.check(deliveries >= 2 and paid > 0.0 and w.revenue > 0.0, "the train shuttles and delivers for pay (%d deliveries)" % deliveries)
	t.check(is_equal_approx(paid, w.revenue + _quarters_revenue(w)), "every delivery is counted as revenue")
	var train: Dictionary = w.trains[0]
	t.check(train.pos >= 0.0 and train.pos <= w.lines[0].length, "the train stays on its line")

	# Goods go only from a mill to a market: Ceeburg (a mill) to Beeville (a market) yes;
	# Beeville (no mill) sends none back.
	var goods := make()
	goods.cash = 999.0
	goods.build_line(2, 1)
	goods.cities[2].goods = 30.0
	goods.cities[1].goods = 30.0
	goods.add_train(0, "grasshopper")
	goods.trains[0].at = 2
	goods._load(goods.trains[0], goods.lines[0])
	t.check(goods.trains[0].goods > 0.0, "a train loads goods at a mill bound for a market")
	goods.trains[0].at = 1
	goods._load(goods.trains[0], goods.lines[0])
	t.check(goods.trains[0].goods == 0.0, "no goods from a town without a mill")

	# --- the quarter's books ---
	var books := make()
	books.build_line(0, 1)
	books.add_train(0, "grasshopper")
	var expected := float(books.locomotive("grasshopper").running) + books.track.size() * float(rules.track_upkeep)
	t.check(is_equal_approx(books.quarter_costs(), expected), "a quarter costs running the trains plus track upkeep")
	books.sell_bond()
	t.check(is_equal_approx(books.quarter_costs(), expected + float(rules.bonds.size) * float(rules.bonds.interest) / 4.0), "a bond held all quarter adds a quarter of its yearly interest")
	var cash_before := books.cash
	books.revenue = 0.0
	books.quarter_time = float(rules.quarter_seconds) - 0.05
	books.update(World.TICK)
	t.check(books.history.size() == 1 and books.quarter == 2, "the books close after a quarter")
	t.check(absf(books.cash - (cash_before + float(books.history[0].revenue) - float(books.history[0].costs))) < 0.001, "closing the books pays the costs")
	t.check(books.history[0].profit < 0.0 and books.profit_streak() == 0, "a quarter with no deliveries is a loss")

	# Interest is charged for the time a bond is held: borrowing just after the books close
	# and repaying just before they close again isn't free.
	var dodge := make()
	dodge.update(World.TICK)
	dodge.sell_bond()
	for i in int(float(rules.quarter_seconds) / World.TICK) - 5:
		dodge.update(World.TICK)
	dodge.repay_bond()
	dodge.quarter_time = float(rules.quarter_seconds) - 0.01
	dodge.update(World.TICK)
	t.check(float(dodge.history[0].costs) > float(rules.bonds.size) * float(rules.bonds.interest) / 4.0 * 0.9, "a bond repaid before the quarter closes still paid its interest")
	# Repairs go on the books.
	var fixer := make()
	fixer.build_line(0, 1)
	fixer.add_train(0, "grasshopper")
	fixer.trains[0].broken = 1.0
	var running := fixer.quarter_costs()
	var fix_cash := fixer.cash
	fixer.click_train(0)
	t.check(is_equal_approx(fixer.quarter_costs(), running + float(rules.breakdowns.fix_cost)), "a repair is a cost of the quarter")
	fixer.trains[0].broken = 1.0   # standing still, so nothing is delivered while the books close
	fixer.quarter_time = float(rules.quarter_seconds) - 0.01
	var before_close := fixer.cash
	fixer.update(World.TICK)
	t.check(is_equal_approx(before_close - fixer.cash, float(fixer.history[0].costs) - float(rules.breakdowns.fix_cost)) and fixer.cash < fix_cash, "and it's paid once, when it's made")

	# --- bonds and shares ---
	var money := make()
	var limit := money.bond_limit()
	for i in limit:
		t.check(money.sell_bond() == "sold", "bond %d sells" % (i + 1))
	t.check(money.sell_bond() == "No more credit", "the bank stops at the limit")
	t.check(money.repay_bond() == "repaid" and money.bonds == limit - 1, "a bond can be repaid")
	money.cash = 1.0
	t.check(money.repay_bond() == "Not enough money", "repaying needs the cash")
	var stake := money.stake()
	var raised_before := money.cash
	t.check(money.issue_share() == "issued" and money.cash > raised_before and money.stake() < stake, "issuing a share raises cash and dilutes your stake")
	money.shares = int(rules.shares.limit)
	t.check(money.issue_share() == "No more shares to issue", "shares stop at the limit")

	# The share price follows the company's worth.
	var rich := make()
	var poor_co := make()
	rich.history = [{"profit": 50.0}, {"profit": 50.0}]
	poor_co.history = [{"profit": -30.0}, {"profit": -30.0}]
	poor_co.bonds = 2
	for i in 6:
		rich._move_price()
		poor_co._move_price()
	t.check(rich.price > float(rules.start.price) and poor_co.price < float(rules.start.price), "profit lifts the price; losses and debt sink it")
	t.check(poor_co.price >= float(rules.market.min_price), "the price never falls below its floor")
	t.check(is_equal_approx(rich.fortune(), rich.player_shares * rich.price), "your fortune is your shares at the market price")

	# --- breakdowns ---
	var broke := make()
	broke.build_line(0, 1)
	broke.add_train(0, "grasshopper")
	broke.trains[0].state = "moving"
	t.check(broke._break_down() and broke.trains[0].broken > 0.0, "a moving train can break down")
	var pos: float = broke.trains[0].pos
	broke.update(1.0)
	t.check(broke.trains[0].pos == pos, "a broken-down train doesn't move")
	t.check(broke.click_train(0) == "fixed" and broke.trains[0].broken == 0.0, "a click fixes it, for a fee")
	t.check(broke.click_train(0) == "", "clicking a working train fixes nothing")

	# --- bankruptcy, emergency bonds ---
	var sinking := make()
	sinking.cash = -1.0
	sinking.quarter_time = float(rules.quarter_seconds) - 0.05
	sinking.update(World.TICK)
	t.check(sinking.state == "playing" and sinking.bonds == 1 and sinking.cash > 0.0, "short of cash at the quarter: the bank lends a bond if it can")
	var sunk := make()
	sunk.bonds = sunk.bond_limit()
	sunk.cash = -1.0
	sunk.quarter_time = float(rules.quarter_seconds) - 0.05
	sunk.update(World.TICK)
	t.check(sunk.state == "bankrupt", "no cash and no credit at the quarter: bankrupt")
	t.check(sunk.fortune() == 0.0 and sunk.peak_fortune > 0.0, "bankruptcy makes the shares worthless; the peak fortune is kept")

	# --- the outlook: the cash left once the quarter's bills are paid ---
	var outlook := make()
	outlook.build_line(0, 1)
	outlook.add_train(0, "grasshopper")
	outlook.history.append({"year": 1830, "quarter": 1, "revenue": 40.0, "costs": 0.0, "profit": 0.0, "price": 10.0, "price_before": 10.0})
	outlook.quarter_time = float(rules.quarter_seconds) / 2.0
	outlook.repairs = 3.0
	var bills: float = outlook.quarter_costs() - 3.0
	t.check(is_equal_approx(outlook.cash_at_close(), outlook.cash + 20.0 - bills), "cash at the close: cash, plus half a quarter's fares at last quarter's pace, minus the bills still due (not repairs already paid)")
	t.check(outlook.outlook() == "ok", "with cash to spare, the outlook is fine")
	var short_by: float = outlook.cash_at_close() + 1.0
	t.check(outlook.outlook(short_by) == "borrow", "spending past it while the bank would lend: borrow")
	outlook.bonds = outlook.bond_limit()
	t.check(outlook.outlook(short_by) == "danger", "and with no credit left: danger")
	t.check(sunk.build_line(0, 1) != "built" and sunk.add_train(0, "grasshopper") != "added", "a bankrupt railroad can't build")
	var time_before := sunk.quarter_time
	sunk.update(5.0)
	t.check(sunk.quarter_time == time_before, "time stops for a bankrupt railroad")

	# --- opening a region ---
	var growing := make()
	t.check(not growing.goal().met and growing.goal().name == "East", "the goal names the next region")
	growing.history = [{"profit": 20.0}]
	t.check(growing.goal().met, "enough profit and a streak meets the goal")
	var invest_before := growing.cash
	growing._open_region()
	t.check(growing.unlocked == 2 and growing.city_open(3) and is_equal_approx(growing.cash, invest_before + 25.0), "opening a region opens its cities and brings the investment")
	t.check(growing.bond_limit() == int(rules.bonds.limit) + int(rules.bonds.limit_per_region), "each region raises the credit limit")
	t.check(not growing.goal().get("has_next", true), "with every region open there's no next goal")
	var three := TEST_MAP.duplicate(true)
	three.regions.append({"id": "far", "name": "Far", "rect": [9, 5, 1, 1], "goal": {"annual_profit": 1, "profitable_quarters": 1}, "investment": 0, "intro": ""})
	three.regions[1].rect = [9, 0, 1, 5]
	three.regions[1].goal = {"annual_profit": 30, "profitable_quarters": 2}
	var chain := World.new()
	chain.setup(three, rules, 1)
	chain.history = [{"profit": 20.0}, {"profit": 20.0}, {"profit": 20.0}]
	chain._open_region()
	t.check(chain.goal().name == "Far" and chain.goal().streak == 0 and chain.goal().annual == 0.0 and not chain.goal().met, "a new region's goal counts only quarters after it opened")

	# --- saving and loading ---
	var saved_world := make(5)
	saved_world.build_line(0, 1)
	saved_world.add_train(0, "grasshopper")
	for i in 200:
		saved_world.update(World.TICK)
	var saved := saved_world.to_dict()
	var text := JSON.stringify(saved)
	var parsed: Dictionary = JSON.parse_string(text)
	t.check(World.valid_save(parsed), "a save survives JSON and is valid")
	var loaded := World.new()
	loaded.from_dict(parsed, TEST_MAP, rules)
	t.check(loaded.lines.size() == 1 and loaded.trains.size() == 1 and is_equal_approx(loaded.cash, saved_world.cash) and loaded.track == saved_world.track, "loading gives back the same railroad")
	for i in 100:
		saved_world.update(World.TICK)
		loaded.update(World.TICK)
	t.check(is_equal_approx(loaded.cash, saved_world.cash) and is_equal_approx(loaded.trains[0].pos, saved_world.trains[0].pos), "a loaded railroad carries on exactly as the original")
	t.check(loaded.rng.state == saved_world.rng.state and loaded.rng.randi() == saved_world.rng.randi(), "its luck (breakdowns, the market) carries on the same too")
	var bent := parsed.duplicate(true)
	bent.lines[0].path.insert(1, [40, 50])
	var mended := World.new()
	mended.from_dict(bent, TEST_MAP, rules)
	t.check(mended.lines.is_empty() and mended.trains.is_empty() and mended.track.is_empty(), "a line whose path leaves the map is dropped, with its trains")
	var no_price := parsed.duplicate(true)
	no_price.history = [{"year": 1830, "quarter": 1, "revenue": 1.0, "costs": 1.0, "profit": 0.0, "price": 10.0}]
	t.check(not World.valid_save(no_price), "a report without its starting price is refused")
	for broken_key: String in ["cash", "lines", "state"]:
		var damaged := parsed.duplicate(true)
		damaged[broken_key] = "oops"
		t.check(not World.valid_save(damaged), "a save with a bad %s is refused" % broken_key)
	var bad_train := parsed.duplicate(true)
	bad_train.trains[0].line = 7
	t.check(not World.valid_save(bad_train), "a train on a line that doesn't exist is refused")
	var lost_loco := parsed.duplicate(true)
	lost_loco.trains[0].loco = "no_such_engine"
	var forgiving := World.new()
	forgiving.from_dict(lost_loco, TEST_MAP, rules)
	t.check(forgiving.trains.is_empty() and forgiving.lines.size() == 1, "a train of an engine this version doesn't have is dropped, not crashed on")

	# --- the real map ---
	var real := World.new()
	real.setup(DB.map(), rules, 1)
	var ids := {}
	for i in real.cities.size():
		var city: Dictionary = real.cities[i]
		ids[city.id] = true
		var cell := real.city_cell(i)
		t.check(real.in_bounds(cell) and real.ground(cell) != "~", "%s stands on land" % city.name)
		t.check(real.region_of(cell) == int(city.region), "%s is inside its region" % city.name)
	t.check(ids.size() == real.cities.size(), "city ids are unique")
	for row: String in real.terrain:
		t.check(row.length() == real.width, "every terrain row is the map's width")
	for i in real.cities.size():
		for j in range(i + 1, real.cities.size()):
			if int(real.cities[i].region) == 0 and int(real.cities[j].region) == 0:
				t.check(not real.plan_line(i, j).path.is_empty(), "%s and %s can be joined" % [real.cities[i].name, real.cities[j].name])


func _quarters_revenue(w: World) -> float:
	var total := 0.0
	for report: Dictionary in w.history:
		total += float(report.revenue)
	return total
