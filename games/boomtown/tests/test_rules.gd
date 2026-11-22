extends RefCounted
## Boomtown's rules, one at a time, on small hand-built cities: what each zone needs,
## roads reaching the highway, smoke, coins, bulldozing, previews, combos, fires, the
## clock and stars. Numbers come from data/buildings.json, so tuning doesn't break these.

const DB := preload("res://scripts/db.gd")
const City := preload("res://scripts/city/city.gd")


## A 10x10 field, highway at (0, 5), every tool, plenty of coins, no fires.
func _city(extra: Dictionary = {}) -> City:
	var level := {"id": "test", "size": [10, 10], "entries": [[0, 5]], "time": 180, "target": 100000, "coins": 100000,
		"tools": ["road", "home", "shop", "factory", "bulldoze"], "stars": [1000, 2000], "fires": null}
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
	var type: String = city.tile(Vector2i(3, 4)).type
	city.preview(Vector2i(3, 4), "factory")
	t.check(city.tile(Vector2i(3, 4)).type == type and city.version == version, "a preview changes nothing")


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
