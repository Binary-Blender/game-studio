extends RefCounted
## Makes generated maps from a seed; the same seed always gives the same map.
##
## The endless mode's map: a river meandering from the west edge to the east, two or
## three hills, and a highway on each bank (west on the north side, east on the south),
## so the whole map is always reachable. Everything else comes from "endless" in
## data/levels.json.
##
## 500 Towns' maps (scripts/city/towns.gd): one of five kinds of land (a river, two
## rivers, a lake, a coast, or dry land), more hills the further up the ladder, and a
## highway on the west and east edges, on different banks wherever the water makes banks.

const SIZE := 16
## The kinds of land a town can have, and the words each can add to the town's name.
const KINDS := {
	"river": ["Crossing", "Bend", "Ford"],
	"twin": ["Forks", "Rivers", "Meet"],
	"lake": ["Lakes", "Mere", "Water"],
	"coast": ["Bay", "Harbour", "Sands"],
	"dry": ["Flats", "Fields", "Plain"],
}


static func endless_level(seed_value: int, base: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := _blank()
	var river_rows := _river(rows, rng, rng.randi_range(6, 9), 4, SIZE - 6)
	_hills(rows, rng, rng.randi_range(2, 3))

	# Highways: west edge north of the river, east edge south of it, on flat land.
	var west := Vector2i(0, rng.randi_range(1, int(river_rows[0]) - 2))
	var east := Vector2i(SIZE - 1, rng.randi_range(int(river_rows[SIZE - 1]) + 3, SIZE - 2))
	for entry: Vector2i in [west, east]:
		rows[entry.y][entry.x] = "."

	var level: Dictionary = base.duplicate(true)
	level.merge({
		"id": "endless",
		"endless": true,
		"generated": true,
		"size": [SIZE, SIZE],
		"entries": [[west.x, west.y], [east.x, east.y]],
		"terrain": _strings(rows),
		"target": 999999999,
		"stars": [999999998, 999999999],
		"seed": seed_value,
	}, true)
	return level


## A town's land: {"terrain": [String, ...], "entries": [[x, y], [x, y]], "kind": String}.
## hills: how many hill blobs (the fraction is the chance of one more).
static func town_land(seed_value: int, kind: String, hills: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := _blank()
	match kind:
		"river":
			_river(rows, rng, rng.randi_range(6, 9), 4, SIZE - 6)
		"twin":
			_river(rows, rng, rng.randi_range(3, 4), 2, 5)
			_river(rows, rng, rng.randi_range(10, 11), 9, SIZE - 3)
		"lake":
			for blob in rng.randi_range(1, 2):
				_blob(rows, rng.randi_range(4, SIZE - 5), rng.randi_range(4, SIZE - 5), rng.randi_range(2, 3), "~")
		"coast":
			_coast(rows, rng)
	var count := int(hills) + (1 if rng.randf() < hills - int(hills) else 0)
	_hills(rows, rng, count)

	# Highways on the west and east edges, on land, on different banks when there are any.
	var west_rows := _land_rows(rows, 0)
	var west := Vector2i(0, west_rows[rng.randi_range(0, west_rows.size() - 1)])
	rows[west.y][west.x] = "."
	var bank := _reach(rows, west)
	var east_rows := _land_rows(rows, SIZE - 1)
	var other := east_rows.filter(func(y: int) -> bool: return not bank.has(Vector2i(SIZE - 1, y)))
	var choices: Array = other if not other.is_empty() else east_rows
	var east := Vector2i(SIZE - 1, choices[rng.randi_range(0, choices.size() - 1)])
	rows[east.y][east.x] = "."
	return {"terrain": _strings(rows), "entries": [[west.x, west.y], [east.x, east.y]], "kind": kind}


static func _blank() -> Array:
	var rows := []
	for y in SIZE:
		var row := []
		row.resize(SIZE)
		row.fill(".")
		rows.append(row)
	return rows


static func _strings(rows: Array) -> Array:
	return rows.map(func(row: Array) -> String: return "".join(row))


## A river two tiles wide from the west edge to the east, drifting a row up or down as it
## crosses but staying between rows lo and hi. Returns its top row at each column.
static func _river(rows: Array, rng: RandomNumberGenerator, start: int, lo: int, hi: int) -> Array:
	var y := start
	var river_rows := []
	for x in SIZE:
		rows[y][x] = "~"
		rows[y + 1][x] = "~"
		river_rows.append(y)
		if rng.randf() < 0.45:
			y = clampi(y + (1 if rng.randf() < 0.5 else -1), lo, hi)
	return river_rows


## The sea along the north or south edge, two to four rows deep, its shore wandering.
static func _coast(rows: Array, rng: RandomNumberGenerator) -> void:
	var north := rng.randf() < 0.5
	var depth := rng.randi_range(2, 3)
	for x in SIZE:
		for i in depth:
			rows[i if north else SIZE - 1 - i][x] = "~"
		if rng.randf() < 0.4:
			depth = clampi(depth + (1 if rng.randf() < 0.5 else -1), 2, 4)


## Round-ish hill blobs on dry land.
static func _hills(rows: Array, rng: RandomNumberGenerator, count: int) -> void:
	for blob in count:
		_blob(rows, rng.randi_range(2, SIZE - 3), rng.randi_range(1, SIZE - 2), rng.randi_range(2, 3), "^")


static func _blob(rows: Array, cx: int, cy: int, r: int, what: String) -> void:
	for hy in range(maxi(0, cy - r), mini(SIZE, cy + r + 1)):
		for hx in range(maxi(0, cx - r), mini(SIZE, cx + r + 1)):
			if absi(hx - cx) + absi(hy - cy) <= r and rows[hy][hx] == ".":
				rows[hy][hx] = what


## The rows of column x that are land with land beside them, so a highway there leads
## straight onto buildable ground (any land row, if no row has that).
static func _land_rows(rows: Array, x: int) -> Array:
	var inward := 1 if x == 0 else -1
	var out := []
	for y in range(1, SIZE - 1):
		if rows[y][x] != "~" and rows[y][x + inward] != "~":
			out.append(y)
	if out.is_empty():
		for y in SIZE:
			if rows[y][x] != "~":
				out.append(y)
	return out


## Every land tile joined to `from` without crossing water (one bank).
static func _reach(rows: Array, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo := [from]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = at + d
			if next.x < 0 or next.y < 0 or next.x >= SIZE or next.y >= SIZE or seen.has(next):
				continue
			if rows[next.y][next.x] != "~":
				seen[next] = true
				todo.append(next)
	return seen
