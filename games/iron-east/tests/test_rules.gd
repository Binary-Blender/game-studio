extends RefCounted
## Iron East's rules (scripts/rail/world.gd and routing.gd), on a small test map and the
## real one: routing and its costs, sharing track, building refusals, trains carrying and
## being paid, goods (crates only where they're wanted, changing trains, engine range,
## stopping at the first buyer, stocks running down and refilling, new industries), the
## quarter's books, bonds and shares, the share price, breakdowns, bankruptcy, opening a
## region, and saving and loading.

const World := preload("res://scripts/rail/world.gd")
const Routing := preload("res://scripts/rail/routing.gd")
const DB := preload("res://scripts/db.gd")

## A 10 x 6 test map: a river down column 5, hills in column 7, a closed region on the right.
const TEST_MAP := {
	"size": [10, 6],
	"terrain": ["....~..^..", "....~..^..", "....~..^..", "....~..^..", "....~..^..", "....~..^.."],
	"cities": [
		{"id": "a", "name": "Ayton", "cell": [0, 2], "size": 3, "makes": ["coal"], "wants": ["grain"], "region": 0},
		{"id": "b", "name": "Beeville", "cell": [3, 2], "size": 2, "makes": ["grain"], "wants": ["iron"], "region": 0},
		{"id": "c", "name": "Ceeburg", "cell": [6, 2], "size": 1, "makes": ["iron"], "wants": ["coal"], "region": 0},
		{"id": "d", "name": "Deeport", "cell": [9, 2], "size": 1, "makes": ["fish"], "wants": ["coal"], "region": 1},
	],
	"regions": [
		{"id": "west", "name": "West", "rect": [0, 0, 9, 6], "goal": {"quarter_profit": 10, "quarters": 1}, "investment": 0, "intro": ""},
		{"id": "east", "name": "East", "rect": [9, 0, 1, 6], "goal": {"quarter_profit": 999, "quarters": 9}, "investment": 25, "intro": ""},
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
	t.check(plan.ok and plan.path.size() == 4 and is_equal_approx(plan.cost, float(rules.line_fee) + float(costs["."]) * 3.0), "a straight line over land costs 3 land tiles and the station fee")
	var a_to_c := w.plan_line(0, 2)
	t.check(a_to_c.ok and not w.city_cell(1) in a_to_c.path, "a line never runs through a third city's station")
	t.check(is_equal_approx(w.distance(0, 1), 3.0), "distance is as the crow flies")
	var across := w.plan_line(1, 2)
	t.check(across.ok and across.cost >= float(costs["~"]), "crossing the river pays for a bridge")
	t.check(w.plan_line(0, 0).reason != "" and not w.plan_line(0, 0).ok, "a line to the same city is refused")
	t.check(w.plan_line(2, 3).reason == "That region isn't open yet", "a line into a closed region is refused")
	var start_cash := w.cash
	t.check(w.build_line(0, 1) == "built" and is_equal_approx(w.cash, start_cash - plan.cost), "building pays the planned cost")
	t.check(w.build_line(1, 0) == "Already connected", "the same pair can't be joined twice")
	var shared := w.plan_line(0, 2)
	t.check(shared.ok and shared.cost < a_to_c.cost and shared.cost > float(rules.line_fee), "running over track already laid is cheaper than new track, but not free")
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
	t.check(Routing.find(Vector2i(0, 0), Vector2i(4, 0), wall, bridge, 10, 6, {2: true}).is_empty(), "but never through a blocked cell (another city's station)")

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

	# --- goods: crates go only where they're wanted, across the network ---
	var trade := make()
	trade.cash = 999.0
	t.check(is_equal_approx(trade.cities[1].stock.grain, float(rules.city.stock[2])) and trade.crates_at(1) == int(rules.city.stock[2]), "a town starts with a full stock of what it makes")
	trade.build_line(0, 1)   # Ayton (coal; wants grain) - Beeville (grain; wants iron)
	t.check(trade.best_route(1, "grain", [1], 1).is_empty(), "a line with no train carries nothing")
	trade.add_train(0, "grasshopper")
	var grain_route := trade.best_route(1, "grain", [1], 1)
	t.check(int(grain_route.get("to", -1)) == 0 and is_equal_approx(grain_route.value, trade.crate_pay(trade.lines[0])), "Beeville's grain is wanted in Ayton: one line, paid by its length")
	t.check(trade.best_route(0, "coal", [0], 1).is_empty(), "Ayton's coal isn't wanted in Beeville, so it has nowhere to go")
	var shuttle: Dictionary = trade.trains[0]
	shuttle.at = 0
	trade._load(shuttle, trade.lines[0])
	t.check(shuttle.crates.is_empty(), "so no coal is loaded")
	shuttle.at = 1
	var grain_before: float = trade.cities[1].stock.grain
	trade._load(shuttle, trade.lines[0])
	var load_size: int = shuttle.crates.size()
	t.check(load_size == int(trade.locomotive("grasshopper").crates) and is_equal_approx(trade.cities[1].stock.grain, grain_before - load_size), "a train fills up with crates from the stock")
	shuttle.at = 0
	var trade_cash := trade.cash
	trade._unload(0, shuttle, trade.lines[0])
	t.check(is_equal_approx(trade.cash - trade_cash, load_size * trade.crate_pay(trade.lines[0])) and trade.crates_delivered == load_size and is_equal_approx(trade.freight, trade.cash - trade_cash), "delivered where they're wanted, they're paid (and counted as freight)")
	trade.build_line(1, 2)   # Beeville - Ceeburg (iron; wants coal)
	trade.add_train(1, "grasshopper")
	t.check(trade.best_route(0, "coal", [0], trade.engine_range()).is_empty(), "with the first engines, coal can't reach Ceeburg two lines away")
	t.check(trade.upgrade_engines() == "upgraded" and trade.engine_range() == 2, "better engines reach farther")
	var coal_route := trade.best_route(0, "coal", [0], trade.engine_range())
	t.check(int(coal_route.get("to", -1)) == 2 and coal_route.lines == [0, 1], "now Ayton's coal can change trains at Beeville for Ceeburg")
	shuttle.at = 0
	trade._load(shuttle, trade.lines[0])
	var coal: int = shuttle.crates.size()
	t.check(coal > 0 and shuttle.crates[0].good == "coal", "the coal leaves Ayton")
	shuttle.at = 1
	trade._unload(0, shuttle, trade.lines[0])
	t.check(trade.cities[1].waiting.size() == coal, "it waits at Beeville to change trains")
	var onward: Dictionary = trade.trains[1]
	onward.at = 1
	trade._load(onward, trade.lines[1])
	t.check(trade.cities[1].waiting.is_empty() and onward.crates.size() == coal, "and boards the train on to Ceeburg")
	onward.at = 2
	trade_cash = trade.cash
	trade._unload(1, onward, trade.lines[1])
	var expected_pay: float = float(rules.crates.base) * 2.0 + float(rules.crates.per_tile) * trade.distance(0, 2)
	t.check(is_equal_approx(trade.cash - trade_cash, coal * expected_pay) and is_equal_approx(trade.crate_value(0, 2, 2), expected_pay), "delivered, each crate pays a base for every line it rode plus the distance from where it was made")
	trade.cities[1].wants.append("coal")
	trade.network_version += 1   # the wants changed: routes are worked out afresh
	t.check(int(trade.best_route(0, "coal", [0], 2).get("to", -1)) == 1, "a crate stops at the first city on its way that wants it")
	trade.cities[1].wants.erase("coal")
	trade.network_version += 1
	t.check(trade.best_route(2, "coal", [2, 1], 2).is_empty(), "and never goes back to a city it has been through")
	# A direct line beats a detour: the crate takes the fewest lines to the same buyer, so
	# extra lines can't be used to make it loop for pay.
	trade.build_line(0, 2)
	trade.add_train(2, "grasshopper")
	var direct := trade.best_route(0, "coal", [0], trade.engine_range())
	t.check(direct.lines == [2] and is_equal_approx(direct.value, trade.crate_value(0, 2, 1)), "with a direct line, the crate takes it, not the way round")
	while trade.upgrade_engines() == "upgraded":
		pass
	t.check(trade.next_engine().is_empty() and trade.upgrade_engines() == "These are the best engines", "engines stop at the best")
	var poor_engines := make()
	poor_engines.cash = 1.0
	t.check(poor_engines.upgrade_engines() == "Not enough money" and poor_engines.engine == 0, "engines cost money")

	# Stocks run down and refill slowly, never past full.
	var dry := make()
	dry.cities[2].stock.iron = 0.0
	for i in int(float(rules.quarter_seconds) / World.TICK):
		dry.update(World.TICK)
	t.check(absf(dry.cities[2].stock.iron - dry.refill(dry.cities[2], "iron")) < 0.05, "an empty stock refills by its rate in a quarter")
	for i in 2000:
		dry.update(World.TICK)
	t.check(dry.cities[2].stock.iron <= dry.stock_cap(dry.cities[2], "iron"), "and stops when full")

	# A new industry: something the town doesn't make or want, once per town.
	var works := make()
	works.cash = 999.0
	var choices := works.industry_options(0)
	t.check(not "coal" in choices and not "grain" in choices and "iron" in choices and "fish" in choices, "a new industry makes something the town doesn't already make or want")
	t.check(works.build_industry(0, "iron") == "built" and "iron" in works.cities[0].makes and is_equal_approx(works.cities[0].stock.iron, float(rules.industry.stock)), "it's built with a stock to ship")
	t.check(works.industry_options(0).is_empty() and works.build_industry(0, "fish") != "built", "one new industry per town")
	t.check(works.industry_options(3).is_empty(), "none in a closed region")
	var broke_works := make()
	broke_works.cash = 1.0
	t.check(broke_works.build_industry(0, "iron") == "Not enough money", "an industry costs money")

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
	t.check(books.history[0].has("freight") and books.history[0].has("crates"), "the report says what freight earned and how many crates")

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
	fixer.trains[0].fix_cost = 3.0
	var running := fixer.quarter_costs()
	var fix_cash := fixer.cash
	fixer.click_train(0)
	t.check(is_equal_approx(fixer.quarter_costs(), running + 3.0) and is_equal_approx(fix_cash - fixer.cash, 3.0), "a repair costs the bill drawn when it broke, and is a cost of the quarter")
	fixer.trains[0].broken = 1.0   # standing still, so nothing is delivered while the books close
	fixer.quarter_time = float(rules.quarter_seconds) - 0.01
	var before_close := fixer.cash
	fixer.update(World.TICK)
	t.check(is_equal_approx(before_close - fixer.cash, float(fixer.history[0].costs) - 3.0) and fixer.cash < fix_cash, "and it's paid once, when it's made")
	var drawn := {}
	var unlucky := make()
	unlucky.build_line(0, 1)
	unlucky.add_train(0, "grasshopper")
	for i in 60:
		unlucky.trains[0].broken = 0.0
		unlucky.trains[0].state = "moving"
		unlucky._break_down()
		drawn[unlucky.trains[0].fix_cost] = true
	var least := float(rules.breakdowns.fix_cost[0])
	var most := float(rules.breakdowns.fix_cost[1])
	t.check(drawn.keys().all(func(b: float) -> bool: return b >= least and b <= most and b == roundf(b)) and drawn.size() >= 3, "repair bills are whole thousands from $%d,000 to $%d,000, and they vary" % [int(least), int(most)])
	unlucky.trains[0].fix_cost = 99.0
	t.check(unlucky.repair_bill(unlucky.trains[0]) == most, "a bill from a hand-edited save is kept within the range")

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
	growing.history = [{"profit": 5.0}]
	t.check(not growing.goal().met and growing.goal().streak == 0 and is_equal_approx(growing.goal().last_profit, 5.0), "a quarter below the goal's profit doesn't count")
	growing.history = [{"profit": 20.0}]
	t.check(growing.goal().met, "enough profit, enough quarters in a row, meets the goal")
	var invest_before := growing.cash
	growing._open_region()
	t.check(growing.unlocked == 2 and growing.city_open(3) and is_equal_approx(growing.cash, invest_before + 25.0), "opening a region opens its cities and brings the investment")
	t.check(growing.bond_limit() == int(rules.bonds.limit) + int(rules.bonds.limit_per_region), "each region raises the credit limit")
	t.check(not growing.goal().get("has_next", true), "with every region open there's no next goal")
	var three := TEST_MAP.duplicate(true)
	three.regions.append({"id": "far", "name": "Far", "rect": [9, 5, 1, 1], "goal": {"quarter_profit": 1, "quarters": 1}, "investment": 0, "intro": ""})
	three.regions[1].rect = [9, 0, 1, 5]
	three.regions[1].goal = {"quarter_profit": 15, "quarters": 2}
	var chain := World.new()
	chain.setup(three, rules, 1)
	chain.history = [{"profit": 20.0}, {"profit": 20.0}, {"profit": 20.0}]
	chain._open_region()
	t.check(chain.goal().name == "Far" and chain.goal().streak == 0 and chain.goal().last_profit == 0.0 and not chain.goal().met, "a new region's goal counts only quarters after it opened")

	# --- saving and loading ---
	var saved_world := make(5)
	saved_world.cash = 500.0
	saved_world.build_line(0, 1)
	saved_world.add_train(0, "grasshopper")
	saved_world.build_line(1, 2)
	saved_world.add_train(1, "grasshopper")
	saved_world.upgrade_engines()
	saved_world.build_industry(2, "grain")
	for i in 200:
		saved_world.update(World.TICK)
	saved_world.cities[1].waiting.append({"good": "coal", "seen": [0, 1], "hops": 1})
	var saved := saved_world.to_dict()
	var text := JSON.stringify(saved, "", false, true)   # as autoload/saves.gd writes it
	var parsed: Dictionary = JSON.parse_string(text)
	t.check(World.valid_save(parsed), "a save survives JSON and is valid")
	var loaded := World.new()
	loaded.from_dict(parsed, TEST_MAP, rules)
	t.check(loaded.lines.size() == 2 and loaded.trains.size() == 2 and is_equal_approx(loaded.cash, saved_world.cash) and loaded.track == saved_world.track, "loading gives back the same railroad")
	t.check(loaded.engine == 1 and loaded.cities[2].industry == "grain" and "grain" in loaded.cities[2].makes and loaded.cities[1].waiting == saved_world.cities[1].waiting, "with its engines, industries and crates waiting to change trains")
	var all_stock := true
	for i in loaded.cities.size():
		all_stock = all_stock and loaded.cities[i].stock == saved_world.cities[i].stock
	t.check(all_stock and loaded.trains[0].crates == saved_world.trains[0].crates, "and every stock and train load as it was")
	for i in 100:
		saved_world.update(World.TICK)
		loaded.update(World.TICK)
	t.check(is_equal_approx(loaded.cash, saved_world.cash) and is_equal_approx(loaded.trains[0].pos, saved_world.trains[0].pos), "a loaded railroad carries on exactly as the original")
	t.check(loaded.rng.state == saved_world.rng.state and loaded.rng.randi() == saved_world.rng.randi(), "its luck (breakdowns, the market) carries on the same too")
	var bent := parsed.duplicate(true)
	bent.lines[0].path.insert(1, [40, 50])
	var mended := World.new()
	mended.from_dict(bent, TEST_MAP, rules)
	t.check(mended.lines.size() == 1 and mended.trains.size() == 1 and int(mended.trains[0].line) == 0 and int(mended.lines[0].a) == 1, "a line whose path leaves the map is dropped, with its trains (the others move up)")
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
	t.check(forgiving.trains.size() == 1 and forgiving.lines.size() == 2, "a train of an engine this version doesn't have is dropped, not crashed on")
	var odd_crate := parsed.duplicate(true)
	odd_crate.cities[1].waiting = [{"good": "gold", "seen": [0], "hops": 1, "value": 2.0}, {"good": "coal", "seen": [77], "hops": 1, "value": 2.0}]
	var careful := World.new()
	careful.from_dict(odd_crate, TEST_MAP, rules)
	t.check(World.valid_save(odd_crate) and careful.cities[1].waiting.is_empty(), "crates of unknown goods, or from unknown cities, are dropped")
	var derailed := parsed.duplicate(true)
	derailed.trains[0].at = 99
	derailed.trains[0].crates = [{"good": "grain", "seen": [1], "hops": 0}]
	var set_down := World.new()
	set_down.from_dict(derailed, TEST_MAP, rules)
	var line_start: int = int(set_down.lines[int(set_down.trains[0].line)].a)
	t.check(set_down.trains[0].crates.is_empty() and set_down.cities[line_start].waiting.any(func(c: Dictionary) -> bool: return c.good == "grain" and c.seen == [1]), "a damaged train put back at its line's start sets its crates down there, not lost")
	var far_gone := parsed.duplicate(true)
	far_gone.cities[1].waiting = [{"good": "coal", "seen": [0], "hops": 40}]
	var clamped := World.new()
	clamped.from_dict(far_gone, TEST_MAP, rules)
	t.check(int(clamped.cities[1].waiting[0].hops) < int(rules.engines[rules.engines.size() - 1].range), "a crate can't load having ridden more lines than any engine allows")
	var bad_crate := parsed.duplicate(true)
	bad_crate.cities[1].waiting = [{"good": "coal"}]
	t.check(not World.valid_save(bad_crate), "a malformed crate is refused")
	# A railroad saved by 0.1 (before goods): cities as [passengers, goods], trains with
	# goods. It loads, with full stocks and empty trains.
	var old := parsed.duplicate(true)
	old.version = 1
	old.erase("engine")
	for i in old.cities.size():
		old.cities[i] = [3.0, 10.0]
	for train_data: Dictionary in old.trains:
		train_data.erase("crates")
		train_data.goods = 5.0
	t.check(World.valid_save(old), "a 0.1 save is still valid")
	var upgraded := World.new()
	upgraded.from_dict(old, TEST_MAP, rules)
	t.check(upgraded.trains.size() == 2 and upgraded.trains[0].crates.is_empty() and not upgraded.trains[0].has("goods") and is_equal_approx(upgraded.cities[0].stock.coal, upgraded.stock_cap(upgraded.cities[0], "coal")) and upgraded.engine == 0, "and loads with full stocks, empty trains and the first engines")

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
	# The trade: every city makes and wants something, never what it makes, and in each
	# region every good made there has a buyer there (and every good wanted, a maker).
	for i in real.cities.size():
		var city: Dictionary = real.cities[i]
		t.check(not city.makes.is_empty() and not city.wants.is_empty(), "%s makes and wants something" % city.name)
		for good: String in city.makes + city.wants:
			t.check(not real.good_info(good).is_empty(), "%s's %s is a real good" % [city.name, good])
		for good: String in city.makes:
			t.check(not good in city.wants, "%s doesn't want what it makes (%s)" % [city.name, good])
	for region in real.map.regions.size():
		var made := {}
		var wanted := {}
		for city: Dictionary in real.cities:
			if int(city.region) <= region:
				for good: String in city.makes:
					made[good] = true
				for good: String in city.wants:
					wanted[good] = true
		t.check(made.keys().all(func(g: String) -> bool: return wanted.has(g)) and wanted.keys().all(func(g: String) -> bool: return made.has(g)), "%s: every good made has a buyer, and every good wanted a maker" % real.map.regions[region].name)
	t.check(rules.goods.size() == 5, "five goods")


func _quarters_revenue(w: World) -> float:
	var total := 0.0
	for report: Dictionary in w.history:
		total += float(report.revenue)
	return total
