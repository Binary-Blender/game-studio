extends RefCounted
## Boomtown's rules, one at a time, on small hand-built cities: what each zone needs,
## roads reaching the highway, smoke, coins, bulldozing, previews, combos, fires, the
## clock and stars. Numbers come from data/buildings.json, so tuning doesn't break these.

const DB := preload("res://scripts/db.gd")
const City := preload("res://scripts/city/city.gd")


## A 10x10 field, highway at (0, 5), every tool, plenty of coins, no fires.
func _city(extra: Dictionary = {}) -> City:
	var level := {"id": "test", "size": [10, 10], "entries": [[0, 5]], "time": 180, "target": 100000, "coins": 100000,
		"tools": ["road", "home", "shop", "factory", "power", "park", "bulldoze"], "stars": [1000, 2000], "fires": null}
	level.merge(extra, true)
	var city := City.new()
	city.setup(level, DB.buildings(), 3)
	return city


func _road(city: City, from_x: int, to_x: int, y: int) -> void:
	for x in range(from_x, to_x + 1):
		city.click(Vector2i(x, y), "road")


## Runs the clock until the cell reaches a stage, or gives up after `seconds`.
func _grow_until(city: City, cell: Vector2i, stage: int, seconds: float = 60.0) -> void:
	var t := 0.0
	while city.tile(cell).level < stage and t < seconds:
		city.update(0.25)
		t += 0.25


func _until_fire(city: City, cell: Vector2i) -> void:
	var t := 0.0
	while city.tile(cell).fire <= 0.0 and t < 10.0:
		city.update(0.25)
		t += 0.25


func run(t) -> void:
	_placing(t)
	_roads(t)
	_homes(t)
	_smoke(t)
	_shops_and_factories(t)
	_preview(t)
	_combo(t)
	_fires(t)
	_clock_and_stars(t)
	_no_farming(t)
	_preview_zones(t)
	_water(t)
	_power(t)
	_parks(t)
	_hills(t)
	_blackouts(t)
	_jams(t)
	_endless(t)
	_undo(t)


func _placing(t) -> void:
	var city := _city({"coins": 100})
	var cost: int = DB.buildings().tools.home.cost
	t.check(city.click(Vector2i(3, 3), "home") == "placed", "a home lot can be placed on grass")
	t.check(is_equal_approx(city.coins, 100.0 - cost), "placing costs the tool's price")
	t.check(city.click(Vector2i(3, 3), "shop") == "Already built", "you can't build on a built tile")
	t.check(city.click(Vector2i(0, 5), "bulldoze") == "The highway stays", "the highway can't be bulldozed")
	t.check(city.click(Vector2i(20, 20), "road") == "Off the map", "clicks off the map do nothing")
	city.coins = 5.0
	t.check(city.click(Vector2i(4, 4), "home") == "Not enough coins", "you can't build without the coins")
	t.check(city.click(Vector2i(3, 3), "bulldoze") == "placed" and city.tile(Vector2i(3, 3)).type == "grass", "bulldozing clears a lot back to grass")
	t.check(city.click(Vector2i(3, 3), "bulldoze") == "Nothing to clear", "bulldozing grass does nothing")
	var no_factories := _city({"tools": ["road", "home"]})
	t.check(no_factories.click(Vector2i(2, 2), "factory") == "Not in this level", "a tool the level doesn't have can't be used")


func _roads(t) -> void:
	var city := _city()
	city.click(Vector2i(5, 2), "home")
	t.check(city.missing(Vector2i(5, 2)) == "road", "a lot with no road needs a road")
	city.click(Vector2i(5, 3), "road")
	t.check(city.missing(Vector2i(5, 2)) == "road", "a road that doesn't reach the highway doesn't count")
	_road(city, 1, 5, 5)
	city.click(Vector2i(5, 4), "road")
	t.check(city.missing(Vector2i(5, 2)) == "", "a road joined to the highway lets the lot grow")
	city.click(Vector2i(3, 5), "bulldoze")
	t.check(city.missing(Vector2i(5, 2)) == "road", "cutting the road cuts the lot off again")


func _homes(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	var home := Vector2i(4, 4)
	city.click(home, "home")
	_grow_until(city, home, 1)
	t.check(city.tile(home).level == 1, "a home with a road grows to stage 1")
	t.check(city.population() == int(DB.buildings().zones.home.population[1]), "a stage-1 home adds its people")
	_grow_until(city, home, 2, 20.0)
	t.check(city.tile(home).level == 1 and city.missing(home) == "shop", "a home needs a shop nearby to reach stage 2")
	city.click(Vector2i(6, 4), "shop")
	_grow_until(city, home, 2)
	t.check(city.tile(home).level == 2, "with a shop nearby it reaches stage 2")
	_grow_until(city, home, 3, 20.0)
	t.check(city.missing(home) == "jobs" or city.tile(home).level == 3, "stage 3 needs jobs (a factory or a big shop)")


func _smoke(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	var home := Vector2i(3, 4)
	city.click(home, "home")
	city.click(Vector2i(2, 4), "shop")
	city.click(Vector2i(4, 6), "factory")
	_grow_until(city, Vector2i(4, 6), 1)
	_grow_until(city, home, 2, 30.0)
	t.check(city.tile(home).level == 1 and city.missing(home) == "smoke", "factory smoke stops a home growing past stage 1")
	city.click(Vector2i(4, 6), "bulldoze")
	_grow_until(city, home, 2)
	t.check(city.tile(home).level == 2, "with the factory gone, it grows")


func _shops_and_factories(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	var shop := Vector2i(5, 4)
	city.click(shop, "shop")
	_grow_until(city, shop, 1, 20.0)
	t.check(city.tile(shop).level == 0 and city.missing(shop) == "people", "a shop with nobody nearby doesn't open")
	city.click(Vector2i(4, 4), "home")
	_grow_until(city, shop, 1)
	t.check(city.tile(shop).level == 1, "people nearby open the shop")
	var factory := Vector2i(8, 6)
	city.click(factory, "factory")
	_grow_until(city, factory, 1)
	t.check(city.tile(factory).level == 1, "a factory with a road opens")
	_grow_until(city, factory, 2, 20.0)
	t.check(city.missing(factory) == "workers", "a factory needs workers nearby to grow")
	var before := city.coins
	city.update(1.0)
	t.check(city.coins > before, "grown buildings earn coins every second")


func _preview(t) -> void:
	var city := _city()
	city.click(Vector2i(3, 3), "home")
	var p := city.preview(Vector2i(3, 4), "road")
	t.check(p.ok and p.helps == 0, "a road that doesn't reach the highway helps nobody yet")
	_road(city, 1, 2, 5)
	p = city.preview(Vector2i(3, 5), "road")
	t.check(p.ok and p.cost == int(DB.buildings().tools.road.cost), "a preview shows the cost")
	city.click(Vector2i(3, 5), "road")
	p = city.preview(Vector2i(3, 4), "road")
	t.check(p.helps == 1, "joining a lot to the highway counts as helping it (got %d)" % p.helps)
	t.check(city.preview(Vector2i(2, 4), "home").ready, "a new lot beside a connected road is ready to grow")
	t.check(not city.preview(Vector2i(8, 1), "home").ready, "a lot far from roads isn't")
	t.check(not city.preview(Vector2i(0, 5), "road").ok, "a preview says no where a click would fail")
	var version := city.version
	var held: Dictionary = city.tile(Vector2i(3, 4))
	var type: String = held.type
	city.preview(Vector2i(3, 4), "factory")
	t.check(city.tile(Vector2i(3, 4)).type == type and city.version == version, "a preview changes nothing")
	t.check(held.type == type and is_same(held, city.tile(Vector2i(3, 4))), "a preview leaves the very same tile object, unchanged")


func _combo(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	for x in range(1, 9):
		city.click(Vector2i(x, 4), "home")
		city.click(Vector2i(x, 6), "home")
	_grow_until(city, Vector2i(8, 6), 1)
	t.check(city.chain >= 4 and city.multiplier >= 2, "growth that keeps coming raises the multiplier (chain %d, x%d)" % [city.chain, city.multiplier])
	city.events.clear()
	for i in int(float(DB.buildings().rules.combo_window) / 0.25) + 2:
		city.update(0.25)
	t.check(city.chain == 0 and city.multiplier == 1, "a gap longer than the combo window resets it")
	t.check(city.events.any(func(e: Dictionary) -> bool: return e.kind == "combo_lost"), "losing the combo is announced")


func _fires(t) -> void:
	var city := _city({"fires": {"first": 2, "every": 100, "burn": 5}})
	_road(city, 1, 8, 5)
	var home := Vector2i(4, 4)
	city.click(home, "home")
	_grow_until(city, home, 1)
	_until_fire(city, home)
	t.check(city.tile(home).fire > 0.0, "a fire breaks out on a grown building (it waited for one to grow)")
	var score := city.score
	t.check(city.click(home, "bulldoze") == "fire" and city.tile(home).fire == 0.0, "clicking a fire puts it out, whatever the tool")
	t.check(city.score == score + int(DB.buildings().rules.fire_points) and city.tile(home).type == "home", "putting it out scores and keeps the building")

	var burning := _city({"fires": {"first": 2, "every": 100, "burn": 2}})
	_road(burning, 1, 8, 5)
	burning.click(home, "home")
	_grow_until(burning, home, 1)
	_until_fire(burning, home)
	var income := burning.income_per_second()
	t.check(income == 0.0, "a burning building earns nothing")
	burning.update(3.0)
	t.check(burning.tile(home).level == 0 and burning.tile(home).type == "home", "a fire left alone burns the building back to an empty lot")

	var a := _city({"fires": {"first": 1, "every": 1, "burn": 50}})
	var b := _city({"fires": {"first": 1, "every": 1, "burn": 50}})
	for city2: City in [a, b]:
		_road(city2, 1, 8, 5)
		for x in range(1, 9):
			city2.click(Vector2i(x, 4), "home")
		_grow_until(city2, Vector2i(8, 4), 1)
		city2.update(5.0)
	var same := true
	for c: Vector2i in a.cells():
		same = same and a.tile(c).fire == b.tile(c).fire
	t.check(same, "fires are seeded: the same city and seed burn the same buildings")


## Regrowth never pays twice: not after a fire, not after bulldozing and rebuilding.
func _no_farming(t) -> void:
	var city := _city({"fires": {"first": 1, "every": 1000, "burn": 1}})
	_road(city, 1, 8, 5)
	var home := Vector2i(4, 4)
	city.click(home, "home")
	_grow_until(city, home, 1)
	var after_first := city.score
	t.check(after_first > 0, "a first growth scores")
	_until_fire(city, home)
	city.update(2.0)
	t.check(city.tile(home).level == 0, "the fire burned it down")
	_grow_until(city, home, 1)
	t.check(city.tile(home).level == 1 and city.score == after_first, "growing back after a fire scores nothing")
	city.click(home, "bulldoze")
	city.click(home, "shop")
	city.click(Vector2i(4, 6), "home")
	_grow_until(city, Vector2i(4, 6), 1)
	var before_rebuild := city.score
	_grow_until(city, home, 1)
	t.check(city.tile(home).level == 1 and city.score == before_rebuild, "bulldozing and rebuilding a lot scores nothing for stages it already paid")


func _preview_zones(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	var home := Vector2i(3, 4)
	city.click(home, "home")
	_grow_until(city, home, 1)
	t.check(city.missing(home) == "shop", "(set-up) the home wants a shop")
	t.check(city.preview(Vector2i(4, 4), "shop").helps == 1, "previewing a shop beside it counts it as helped")
	city.click(Vector2i(4, 4), "shop")
	_grow_until(city, home, 2)
	t.check(city.tile(home).level == 2, "(set-up) the home reached stage 2")
	t.check(city.preview(Vector2i(3, 6), "factory").hurts == 1, "previewing a factory next to a growing home warns it will be blocked by smoke")
	var far := _city()
	_road(far, 1, 3, 5)
	far.click(Vector2i(9, 4), "home")
	far.click(Vector2i(9, 5), "road")
	t.check(far.preview(Vector2i(8, 5), "road").helps == 0 and far.preview(Vector2i(4, 5), "road").helps == 0, "(set-up) the far lot isn't joined yet")
	for x in range(4, 8):
		far.click(Vector2i(x, 5), "road")
	t.check(far.preview(Vector2i(8, 5), "road").helps == 1, "a road that joins a far-away lot to the highway counts, wherever the lot is")


## Water can't be built on, roads over it are bridges that cost more, and bulldozing a
## bridge leaves water. Highway over water ("=") counts as highway.
func _water(t) -> void:
	var rows := []
	for y in 10:
		rows.append("....~~...." if y != 5 else "....~~....")
	var city := _city({"terrain": rows})
	t.check(city.tile(Vector2i(4, 2)).type == "water", "terrain '~' is water")
	t.check(city.click(Vector2i(4, 2), "home") == "Can't build on water", "lots can't go on water")
	t.check(city.click(Vector2i(4, 2), "park") == "Can't build on water", "nor parks")
	var coins := city.coins
	t.check(city.click(Vector2i(4, 5), "road") == "placed", "a road can cross water")
	t.check(is_equal_approx(coins - city.coins, float(DB.buildings().rules.bridge_cost)), "a bridge costs the bridge price, not a road's")
	t.check(city.preview(Vector2i(5, 5), "road").cost == int(DB.buildings().rules.bridge_cost), "and the preview says so")
	city.click(Vector2i(4, 5), "bulldoze")
	t.check(city.tile(Vector2i(4, 5)).type == "water", "bulldozing a bridge leaves water")
	t.check(city.click(Vector2i(4, 2), "bulldoze") == "Nothing to clear", "water can't be bulldozed")
	_road(city, 1, 9, 5)
	city.click(Vector2i(8, 4), "home")
	_grow_until(city, Vector2i(8, 4), 1)
	t.check(city.tile(Vector2i(8, 4)).level == 1, "a lot across a bridge reaches the highway and grows")
	var island := _city({"terrain": ["~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~", "===......~", "~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~"]})
	island.click(Vector2i(3, 4), "road")
	t.check(island.road_connected(Vector2i(2, 5)) and island.tile(Vector2i(1, 5)).water, "'=' is highway over water")
	island.click(Vector2i(4, 5), "road")
	island.click(Vector2i(4, 4), "home")
	t.check(island.missing(Vector2i(4, 4)) == "", "a lot on the island joined to the '=' highway can grow")


## In power levels a lot needs a power plant within reach, joined to the highway by road.
func _power(t) -> void:
	var city := _city({"power": true})
	_road(city, 1, 8, 5)
	var home := Vector2i(2, 4)
	city.click(home, "home")
	t.check(city.missing(home) == "power", "with power on, a lot needs power to grow")
	var reach := int(DB.buildings().rules.power_radius)
	city.click(Vector2i(2 + reach + 1, 6), "power")
	t.check(city.missing(home) == "power", "a plant out of reach doesn't help")
	t.check(city.preview(Vector2i(2 + reach, 6), "power").helps >= 1, "previewing a plant in reach counts the lots it powers")
	city.click(Vector2i(2 + reach, 7), "power")
	t.check(city.missing(home) == "power", "a plant with no road doesn't help either")
	city.click(Vector2i(2 + reach, 6), "power")
	t.check(city.missing(home) == "", "a plant in reach beside the road powers the lot")
	t.check(city.tile(Vector2i(2 + reach, 6)).level == 1, "a power plant is built whole")
	var plant_score := city.score
	city.update(10.0)
	t.check(city.tile(Vector2i(2 + reach, 6)).level == 1, "a power plant doesn't grow")
	t.check(city.score > plant_score and city.tile(home).level >= 1, "the powered home grows and scores")
	var no_power := _city()
	_road(no_power, 1, 8, 5)
	no_power.click(home, "home")
	t.check(no_power.missing(home) == "", "levels without power don't need it")
	var granted := _city({"power": true, "grant": 3})
	t.check(is_equal_approx(granted.income_per_second(), 3.0), "a power level's grant pays even an empty town")


## A power plant is smoky like a factory; a park touching a home clears the smoke for it.
func _parks(t) -> void:
	var city := _city()
	_road(city, 1, 8, 5)
	var home := Vector2i(3, 4)
	city.click(home, "home")
	city.click(Vector2i(2, 4), "shop")
	city.click(Vector2i(4, 2), "power")
	_grow_until(city, home, 2, 25.0)
	t.check(city.tile(home).level == 1 and city.missing(home) == "smoke", "a power plant's smoke stops a home at stage 1")
	t.check(city.preview(Vector2i(3, 3), "park").helps == 1, "previewing a park beside it counts the home as helped")
	city.click(Vector2i(3, 3), "park")
	_grow_until(city, home, 2)
	t.check(city.tile(home).level == 2, "with a park touching it, the home grows through the smoke")
	var income := city.income_per_second()
	city.click(Vector2i(6, 6), "park")
	t.check(is_equal_approx(city.income_per_second(), income), "parks earn nothing")
	t.check(city.click(Vector2i(6, 6), "bulldoze") == "placed" and city.tile(Vector2i(6, 6)).type == "grass", "a park can be bulldozed")


## Hills cost hill_cost_factor times as much to build on and pay hill_points_factor
## times the points; bulldozing leaves the hill.
func _hills(t) -> void:
	var rows := []
	for y in 10:
		rows.append("....^^^...")
	var city := _city({"terrain": rows})
	var rules: Dictionary = DB.buildings().rules
	t.check(city.tile(Vector2i(4, 2)).hill, "terrain '^' is a hill")
	t.check(city.cost_of(Vector2i(4, 2), "home") == int(DB.buildings().tools.home.cost) * int(rules.hill_cost_factor), "a lot on a hill costs more")
	t.check(city.cost_of(Vector2i(4, 5), "road") == int(DB.buildings().tools.road.cost) * int(rules.hill_cost_factor), "so does a road")
	t.check(city.cost_of(Vector2i(1, 2), "home") == int(DB.buildings().tools.home.cost), "flat land costs the usual")
	_road(city, 1, 8, 5)
	city.click(Vector2i(2, 4), "home")
	city.click(Vector2i(5, 4), "home")
	city.events.clear()
	_grow_until(city, Vector2i(5, 4), 1)
	_grow_until(city, Vector2i(2, 4), 1)
	var paid := {}
	for e: Dictionary in city.events:
		if e.kind == "grew":
			paid[e.cell] = int(e.points) / int(e.multiplier)
	t.check(paid.get(Vector2i(5, 4), 0) == paid.get(Vector2i(2, 4), -1) * int(rules.hill_points_factor), "a building on a hill scores hill_points_factor times as much (%s)" % [paid])
	city.click(Vector2i(5, 4), "bulldoze")
	t.check(city.tile(Vector2i(5, 4)).hill and city.tile(Vector2i(5, 4)).type == "grass", "bulldozing leaves the hill")


## A blackout breaks a power plant: its lots lose power until the plant is clicked
## (any tool), which scores. Blackouts are seeded like fires.
func _blackouts(t) -> void:
	var city := _city({"power": true, "blackouts": {"first": 1, "every": 1000}})
	_road(city, 1, 8, 5)
	var home := Vector2i(3, 4)
	city.click(home, "home")
	var plant := Vector2i(4, 6)
	city.click(plant, "power")
	t.check(city.missing(home) == "", "(set-up) the home is powered")
	city.update(1.5)
	t.check(city.tile(plant).broken > 0.0, "a blackout breaks the power plant")
	t.check(city.missing(home) == "power", "its lots lose power")
	var score := city.score
	t.check(city.click(plant, "bulldoze") == "repaired", "clicking the broken plant repairs it, whatever the tool")
	t.check(city.tile(plant).type == "power" and city.tile(plant).broken == 0.0, "the plant is still there, working")
	t.check(city.score == score + int(DB.buildings().rules.fix_points), "a repair scores")
	t.check(city.missing(home) == "", "power is back")
	# Left broken a long while, then repaired: the next blackout still waits a full gap.
	var slow := _city({"power": true, "blackouts": {"first": 1, "every": 10}})
	_road(slow, 1, 8, 5)
	slow.click(plant, "power")
	slow.update(1.5)
	slow.update(15.0)
	slow.click(plant, "road")
	slow.update(2.0)
	t.check(slow.tile(plant).broken == 0.0, "a plant repaired late doesn't break again a second later")
	var none := _city({"power": true, "blackouts": {"first": 1, "every": 1}})
	none.update(3.0)
	t.check(none.events.all(func(e: Dictionary) -> bool: return e.kind != "blackout"), "with no plants, a blackout has nothing to break (it waits)")


## A traffic jam stalls lots within jam_radius until clicked (scores) or until it
## clears by itself after `last` seconds (doesn't score).
func _jams(t) -> void:
	var city := _city({"jams": {"first": 1, "every": 1000, "last": 4}})
	_road(city, 1, 8, 5)
	var home := Vector2i(3, 4)
	city.click(home, "home")
	_grow_until(city, home, 1)
	var jammed := Vector2i(-1, -1)
	for i in 20:
		city.update(0.25)
		for c: Vector2i in city.cells():
			if city.tile(c).jam > 0.0:
				jammed = c
		if jammed != Vector2i(-1, -1):
			break
	t.check(jammed != Vector2i(-1, -1) and city.tile(jammed).type == "road", "a jam forms on a road beside a building")
	t.check(city.missing(home) == "traffic", "lots near the jam stall")
	var score := city.score
	t.check(city.click(jammed, "home") == "unjammed", "clicking the jam clears it, whatever the tool")
	t.check(city.score == score + int(DB.buildings().rules.jam_points) and city.tile(jammed).type == "road", "clearing it scores and leaves the road")
	t.check(city.missing(home) != "traffic", "the lots get moving again")
	var waits := _city({"jams": {"first": 1, "every": 1000, "last": 2}})
	_road(waits, 1, 8, 5)
	waits.click(home, "home")
	_grow_until(waits, home, 1)
	waits.update(5.0)
	var any_jam := false
	for c: Vector2i in waits.cells():
		any_jam = any_jam or waits.tile(c).jam > 0.0
	t.check(not any_jam and waits.events.any(func(e: Dictionary) -> bool: return e.kind == "jam_cleared"), "a jam nobody clicks clears by itself")
	t.check(waits.events.all(func(e: Dictionary) -> bool: return e.kind != "unjammed"), "clearing by itself isn't a click, so it pays nothing")


## Endless: each milestone of people adds time; the run ends rather than being won;
## trouble comes faster the longer it lasts.
func _endless(t) -> void:
	var city := _city({"endless": true, "milestone": 20, "extra_time": 60, "escalate_seconds": 100, "min_gap_factor": 0.5, "time": 30, "target": 10})
	_road(city, 1, 8, 5)
	city.click(Vector2i(2, 4), "home")
	city.click(Vector2i(3, 4), "home")
	var before := city.time_left
	_grow_until(city, Vector2i(3, 4), 1)
	t.check(city.state == "playing", "endless can't be won by reaching a target")
	t.check(city.time_left > before, "reaching a milestone adds time")
	t.check(city.next_milestone() == 40, "and sets the next milestone")
	t.check(is_equal_approx(city._gap(10), 10.0 * (1.0 - city.elapsed / 100.0)) or city._gap(10) >= 5.0, "trouble gaps shrink as the run goes on")
	city.elapsed = 1000.0
	t.check(is_equal_approx(city._gap(10), 5.0), "but never below min_gap_factor")
	var short := _city({"endless": true, "milestone": 100000, "extra_time": 60, "escalate_seconds": 100, "min_gap_factor": 0.5, "time": 1})
	short.update(2.0)
	t.check(short.state == "ended" and short.stars() == 0, "when time runs out the run ends, with no stars")


## Undo takes back the last stroke within undo_seconds, refunding it, but only while the
## tiles are as the stroke left them; it never pays points.
func _undo(t) -> void:
	var city := _city({"coins": 1000})
	city.begin_stroke()
	for x in range(1, 5):
		city.click(Vector2i(x, 5), "road")
	t.check(city.can_undo() and is_equal_approx(city.coins, 1000.0 - 4 * int(DB.buildings().tools.road.cost)), "(set-up) a four-road drag, undoable")
	t.check(city.undo(), "undo works")
	t.check(is_equal_approx(city.coins, 1000.0) and city.tile(Vector2i(2, 5)).type == "grass", "the whole stroke is taken back and refunded")
	t.check(not city.undo(), "and only once")
	city.begin_stroke()
	city.click(Vector2i(1, 5), "road")
	city.begin_stroke()
	city.click(Vector2i(2, 5), "road")
	city.undo()
	t.check(city.tile(Vector2i(1, 5)).type == "road" and city.tile(Vector2i(2, 5)).type == "grass", "undo takes back only the last stroke")
	city.begin_stroke()
	city.click(Vector2i(3, 5), "road")
	city.update(float(DB.buildings().rules.undo_seconds) + 1.0)
	t.check(not city.can_undo(), "not after undo_seconds")
	var grown := _city({"coins": 1000})
	_road(grown, 1, 4, 5)
	grown.begin_stroke()
	grown.click(Vector2i(2, 4), "home")
	grown.rules["growth_seconds"] = 1.0   # this city's own copy: it grows inside the undo window
	_grow_until(grown, Vector2i(2, 4), 1, 3.0)
	t.check(grown.tile(Vector2i(2, 4)).level == 1 and not grown.can_undo(), "not once the lot has grown (no taking back what scored)")
	var misclick := _city({"coins": 1000})
	misclick.begin_stroke()
	misclick.click(Vector2i(2, 5), "road")
	misclick.begin_stroke()
	misclick.click(Vector2i(2, 5), "home")   # "Already built": nothing changes
	misclick.begin_stroke()
	misclick.click(Vector2i(7, 7), "bulldoze")   # "Nothing to clear"
	t.check(misclick.can_undo() and misclick.undo() and misclick.tile(Vector2i(2, 5)).type == "grass", "a click that changes nothing doesn't cost you the undo")
	# A park that let a smoky home grow can't be refunded while the home keeps its stage.
	var farm := _city({"coins": 1000})
	_road(farm, 1, 8, 5)
	var home := Vector2i(3, 4)
	farm.click(home, "home")
	farm.click(Vector2i(2, 4), "shop")
	farm.click(Vector2i(4, 2), "power")
	_grow_until(farm, home, 2, 25.0)
	t.check(farm.missing(home) == "smoke", "(set-up) the home is held back by smoke")
	farm.tile(home).progress = 0.95
	farm.begin_stroke()
	farm.click(Vector2i(3, 3), "park")
	farm.update(0.5)
	t.check(farm.tile(home).level == 2, "(set-up) the park let it grow")
	t.check(not farm.can_undo(), "undo is refused: the park's refund can't be kept along with the growth it bought")
	var unrelated := _city({"coins": 1000})
	_road(unrelated, 1, 8, 5)
	unrelated.click(Vector2i(2, 4), "home")
	unrelated.tile(Vector2i(2, 4)).progress = 0.95
	unrelated.begin_stroke()
	unrelated.click(Vector2i(8, 8), "road")
	unrelated.update(0.5)
	t.check(unrelated.tile(Vector2i(2, 4)).level == 1 and unrelated.can_undo(), "growth the stroke had nothing to do with doesn't block undo")
	var bot_city := _city({"coins": 1000})
	for x in range(1, 9):
		bot_city.click(Vector2i(x, 5), "road")
	t.check(bot_city._stroke.is_empty(), "clicks outside a stroke (the bot's) aren't recorded")
	var bulldozed := _city({"coins": 1000})
	_road(bulldozed, 1, 4, 5)
	bulldozed.click(Vector2i(2, 4), "home")
	bulldozed.tile(Vector2i(2, 4)).level = 2
	var score := bulldozed.score
	bulldozed.begin_stroke()
	bulldozed.click(Vector2i(2, 4), "bulldoze")
	t.check(bulldozed.undo() and bulldozed.tile(Vector2i(2, 4)).level == 2 and bulldozed.score == score, "an accidental bulldoze comes back as it was, with no points")


func _clock_and_stars(t) -> void:
	var city := _city({"target": 10, "time": 60})
	_road(city, 1, 3, 5)
	city.click(Vector2i(2, 4), "home")
	_grow_until(city, Vector2i(2, 4), 1)
	t.check(city.state == "won", "reaching the target wins at once")
	t.check(city.time_bonus == int(ceil(city.time_left)) * int(DB.buildings().rules.time_bonus_per_second), "the time bonus pays for every second left")
	t.check(city.stars() >= 1, "winning earns at least a star")
	t.check(city.click(Vector2i(5, 5), "road") == "The level is over", "nothing can be built after the level ends")
	city.score = 1500
	t.check(city.stars() == 2, "a score over the first threshold is two stars")
	city.score = 2000
	t.check(city.stars() == 3, "over the second is three")
	var late := _city({"time": 1})
	late.update(2.0)
	t.check(late.state == "lost" and late.stars() == 0 and late.time_left == 0.0, "time running out loses, with no stars")
