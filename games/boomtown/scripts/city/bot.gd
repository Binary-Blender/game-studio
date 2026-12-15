extends RefCounted
## A plain, unhurried player: it proves every level can be won (tests/test_walkthrough.gd),
## sets the bar the star thresholds are tuned against, and builds the cities shown by
## --demo-play and on the title screen.
##
## Its plan: a main street from each highway tile straight across the map, cross streets
## every four tiles (bridging water only between land), no bridges to nowhere, and lots on
## every free land tile beside a street: factories at the far end when the level has
## them, a shop on every third lot, homes elsewhere. With power, plants go in until every
## lot is in reach; with parks, a park goes beside each home that would sit in smoke.
## It builds nearest-the-highway first, as coins allow, and puts out fires after a
## human-ish delay.

const City := preload("res://scripts/city/city.gd")


## The ordered build list: [{"cell": Vector2i, "tool": String}, ...].
static func plan(city: City) -> Array:
	var first := Vector2i(int(city.level.entries[0][0]), int(city.level.entries[0][1]))
	var roads := {}
	for entry: Array in city.level.entries:
		_main_street(city, Vector2i(int(entry[0]), int(entry[1])), roads)
	# Cross streets run across the first highway's main street, every four tiles.
	var along_x := first.x == 0 or first.x == city.width - 1
	var length := city.width if along_x else city.height
	var span := city.height if along_x else city.width
	var flip := (first.x == city.width - 1) if along_x else (first.y == city.height - 1)
	for u in range(3, length, 4):
		var street := []
		for v in span:
			var uu := length - 1 - u if flip else u
			street.append(Vector2i(uu, v) if along_x else Vector2i(v, uu))
		# Bridge water only between land on both sides (no bridges to nowhere).
		var land := []
		for i in street.size():
			if city.tile(street[i]).type in ["grass", "road", "highway"]:
				land.append(i)
		if land.is_empty():
			continue
		for i in range(land.min(), land.max() + 1):
			if city.tile(street[i]).type in ["grass", "water"]:
				roads[street[i]] = true

	var items := []
	for cell: Vector2i in roads:
		if city.tile(cell).type in ["grass", "water"]:
			items.append({"cell": cell, "tool": "road", "order": _distance(cell, first) * 2})
	var has_factory: bool = city.level.tools.has("factory")
	var lots := {}
	for cell: Vector2i in city.cells():
		if roads.has(cell) or city.tile(cell).type != "grass" or not _beside(cell, roads):
			continue
		var u: int = cell.x if along_x else cell.y
		if flip:
			u = length - 1 - u
		var tool_id := "home"
		if has_factory and u >= length - 2:
			tool_id = "factory"
		elif (cell.x + cell.y) % 3 == 0:
			tool_id = "shop"
		lots[cell] = tool_id
	if city.level.tools.has("power"):
		_place_power(city, lots, first)
	if city.level.tools.has("park"):
		_place_parks(city, lots)
	for cell: Vector2i in lots:
		var order := _distance(cell, first) * 2 + 1
		if lots[cell] == "power":
			# A plant goes in early (its lots can't grow without it), but never before the
			# road that joins it to the highway: an unjoined plant powers nothing.
			order = maxi(0, _distance(cell, first) - int(city.rules.power_radius)) * 2
			var joining := 1 << 30
			for d: Vector2i in City.NEIGHBOURS:
				if roads.has(cell + d):
					joining = mini(joining, _distance(cell + d, first) * 2)
			if joining < (1 << 30):
				order = maxi(order, joining + 1)
		items.append({"cell": cell, "tool": lots[cell], "order": order})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order)
	return items


## A street from a highway tile straight across the map. Water is bridged only where
## there's land further on (no bridges to nowhere).
static func _main_street(city: City, entry: Vector2i, roads: Dictionary) -> void:
	var step := Vector2i(1, 0) if entry.x == 0 else Vector2i(-1, 0) if entry.x == city.width - 1 else Vector2i(0, 1) if entry.y == 0 else Vector2i(0, -1)
	var line := []
	var at := entry + step
	while city.in_bounds(at):
		line.append(at)
		at += step
	var last_land := -1
	for i in line.size():
		if city.tile(line[i]).type == "grass":
			last_land = i
	for i in last_land + 1:
		if city.tile(line[i]).type in ["grass", "water"]:
			roads[line[i]] = true


## Turns planned lots into power plants until every lot is within reach of one, siting
## each where it covers the most and smokes the fewest homes.
static func _place_power(city: City, lots: Dictionary, first: Vector2i) -> void:
	var reach := int(city.rules.power_radius)
	var smog := int(city.rules.smog_radius)
	var uncovered := {}
	for cell: Vector2i in lots:
		uncovered[cell] = true
	# On generated maps (endless, 500 Towns) the first plant goes near the highway, where
	# building starts: they can put the greedy first choice far away, so the first lots
	# wait for power, earn nothing, and the town never gets going (endless seeds 10, 28,
	# 54, 63 did). The campaign levels are tuned against the greedy choice, so they keep it.
	var nearest := Vector2i(-1, -1)
	for cell: Vector2i in (lots if city.level.get("generated", false) else {}):
		var d := _distance(cell, first)
		if d >= 2 and (nearest == Vector2i(-1, -1) or d < _distance(nearest, first)):
			nearest = cell
	if nearest != Vector2i(-1, -1):
		lots[nearest] = "power"
		for other: Vector2i in uncovered.keys():
			if absi(other.x - nearest.x) <= reach and absi(other.y - nearest.y) <= reach:
				uncovered.erase(other)
	while not uncovered.is_empty():
		var best := Vector2i(-1, -1)
		var best_count := 0
		for cell: Vector2i in lots:
			if lots[cell] == "power":
				continue
			var count := 0
			for other: Vector2i in uncovered:
				if absi(other.x - cell.x) <= reach and absi(other.y - cell.y) <= reach:
					count += 1
			if count == 0:
				continue
			var smoked := 0
			for other: Vector2i in lots:
				if lots[other] == "home" and absi(other.x - cell.x) <= smog and absi(other.y - cell.y) <= smog:
					smoked += 1
			var value := count * 2 - smoked * 3
			if best == Vector2i(-1, -1) or value > best_count:
				best = cell
				best_count = value
		if best == Vector2i(-1, -1):
			return
		lots[best] = "power"
		for other: Vector2i in uncovered.keys():
			if absi(other.x - best.x) <= reach and absi(other.y - best.y) <= reach:
				uncovered.erase(other)


## Puts a park beside each planned home that would sit in smoke (or makes it the park).
static func _place_parks(city: City, lots: Dictionary) -> void:
	var smog := int(city.rules.smog_radius)
	var smoky := func(cell: Vector2i) -> bool:
		for other: Vector2i in lots:
			if lots[other] in City.SMOKY and absi(other.x - cell.x) <= smog and absi(other.y - cell.y) <= smog:
				return true
		return false
	var cells: Array = lots.keys()
	cells.sort()
	for cell: Vector2i in cells:
		if lots[cell] != "home" or not smoky.call(cell):
			continue
		var shielded := false
		for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			if lots.get(cell + d, "") == "park":
				shielded = true
		if shielded:
			continue
		var spot := cell
		for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			if lots.get(cell + d, "") == "home":
				spot = cell + d
				break
		lots[spot] = "park"


## Plays for up to `seconds` of game time in steps of `dt`, or until the level ends.
static func play(city: City, seconds: float, dt: float = 0.25, reaction: float = 1.5) -> void:
	var todo := plan(city)
	var t := 0.0
	while t < seconds and city.state == "playing":
		act(city, todo, reaction)
		city.update(dt)
		t += dt


## One moment of play, without moving the clock: fix trouble (fires, blackouts, jams)
## that has lasted `reaction` seconds, then build as much of `todo` (from plan()) as
## coins allow.
static func act(city: City, todo: Array, reaction: float = 1.5) -> void:
	var burn := float(city.level.fires.burn) if city.level.get("fires") is Dictionary else 0.0
	var jam_time := float(city.level.jams.last) if city.level.get("jams") is Dictionary else 0.0
	for cell: Vector2i in city.cells():
		var t := city.tile(cell)
		var fire: float = t.fire
		if fire > 0.0 and fire <= burn - reaction:
			city.click(cell, "road")
		elif t.broken > 0.0 and t.broken >= reaction:
			city.click(cell, "road")
		elif t.jam > 0.0 and t.jam <= jam_time - reaction:
			city.click(cell, "road")
	while not todo.is_empty():
		var next: Dictionary = todo[0]
		var reason := city.click(next.cell, next.tool)
		if reason == "Not enough coins":
			break
		todo.pop_front()


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func _beside(cell: Vector2i, roads: Dictionary) -> bool:
	for d: Vector2i in City.NEIGHBOURS:
		if roads.has(cell + d):
			return true
	return false
