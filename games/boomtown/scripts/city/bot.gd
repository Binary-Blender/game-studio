extends RefCounted
## A plain, unhurried player: it proves every level can be won (tests/test_walkthrough.gd),
## sets the bar the star thresholds are tuned against, and builds the cities shown by
## --demo-play and on the title screen.
##
## Its plan: a main street from the first highway tile straight across the map, cross
## streets every four tiles, and lots on every free tile beside a street (factories at the
## far end when the level has them, a shop on every third lot, homes elsewhere). It builds
## nearest-the-highway first, as coins allow, and puts out fires after a human-ish delay.

const City := preload("res://scripts/city/city.gd")


## The ordered build list: [{"cell": Vector2i, "tool": String}, ...].
static func plan(city: City) -> Array:
	var entry := Vector2i(int(city.level.entries[0][0]), int(city.level.entries[0][1]))
	# Work in (u, v): u runs away from the entry along the main street, v across it.
	var along_x := entry.x == 0 or entry.x == city.width - 1
	var length := city.width if along_x else city.height
	var span := city.height if along_x else city.width
	var flip := (entry.x == city.width - 1) if along_x else (entry.y == city.height - 1)
	var v0 := entry.y if along_x else entry.x
	var to_cell := func(u: int, v: int) -> Vector2i:
		var uu := length - 1 - u if flip else u
		return Vector2i(uu, v) if along_x else Vector2i(v, uu)

	var roads := {}
	for u in range(1, length):
		roads[to_cell.call(u, v0)] = true
	for u in range(3, length, 4):
		for v in span:
			roads[to_cell.call(u, v)] = true

	var items := []
	for cell: Vector2i in roads:
		if city.tile(cell).type == "grass":
			items.append({"cell": cell, "tool": "road", "order": _distance(cell, entry) * 2})
	var has_factory: bool = city.level.tools.has("factory")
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
		items.append({"cell": cell, "tool": tool_id, "order": _distance(cell, entry) * 2 + 1})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order)
	return items


## Plays for up to `seconds` of game time in steps of `dt`, or until the level ends.
static func play(city: City, seconds: float, dt: float = 0.25, reaction: float = 1.5) -> void:
	var todo := plan(city)
	var t := 0.0
	while t < seconds and city.state == "playing":
		act(city, todo, reaction)
		city.update(dt)
		t += dt


## One moment of play, without moving the clock: put out fires that have burned for
## `reaction` seconds, then build as much of `todo` (from plan()) as coins allow.
static func act(city: City, todo: Array, reaction: float = 1.5) -> void:
	var burn := float(city.level.fires.burn) if city.level.get("fires") is Dictionary else 0.0
	for cell: Vector2i in city.cells():
		var fire: float = city.tile(cell).fire
		if fire > 0.0 and fire <= burn - reaction:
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
