extends RefCounted
## Makes the endless mode's map from a seed: a river meandering from the west edge to the
## east, two or three hills, and a highway on each bank (west on the north side, east on
## the south), so the whole map is always reachable. The same seed gives the same map.
## Everything else comes from "endless" in data/levels.json.

const SIZE := 16


static func endless_level(seed_value: int, base: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := []
	for y in SIZE:
		var row := []
		row.resize(SIZE)
		row.fill(".")
		rows.append(row)

	# The river: two tiles wide, drifting a row up or down as it crosses.
	var y := rng.randi_range(6, 9)
	var river_rows := []
	for x in SIZE:
		rows[y][x] = "~"
		rows[y + 1][x] = "~"
		river_rows.append(y)
		if rng.randf() < 0.45:
			y = clampi(y + (1 if rng.randf() < 0.5 else -1), 4, SIZE - 6)

	# Hills: round-ish blobs on dry land.
	for blob in rng.randi_range(2, 3):
		var cx := rng.randi_range(2, SIZE - 3)
		var cy := rng.randi_range(1, SIZE - 2)
		var r := rng.randi_range(2, 3)
		for hy in range(maxi(0, cy - r), mini(SIZE, cy + r + 1)):
			for hx in range(maxi(0, cx - r), mini(SIZE, cx + r + 1)):
				if absi(hx - cx) + absi(hy - cy) <= r and rows[hy][hx] == ".":
					rows[hy][hx] = "^"

	# Highways: west edge north of the river, east edge south of it, on flat land.
	var west := Vector2i(0, rng.randi_range(1, int(river_rows[0]) - 2))
	var east := Vector2i(SIZE - 1, rng.randi_range(int(river_rows[SIZE - 1]) + 3, SIZE - 2))
	for entry: Vector2i in [west, east]:
		rows[entry.y][entry.x] = "."

	var level: Dictionary = base.duplicate(true)
	level.merge({
		"id": "endless",
		"endless": true,
		"size": [SIZE, SIZE],
		"entries": [[west.x, west.y], [east.x, east.y]],
		"terrain": rows.map(func(row: Array) -> String: return "".join(row)),
		"target": 999999999,
		"stars": [999999998, 999999999],
		"seed": seed_value,
	}, true)
	return level
