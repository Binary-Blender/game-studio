extends RefCounted
## Skirmish maps from a seed (docs/skirmish.md): `Mapgen.generate(seed, size, style)`
## returns a map shaped like data/maps/*.json (tiles, heights, buildings, units,
## commanders, id "skirmish", name) plus its seed, size and style.
##
## Deterministic: one RandomNumberGenerator seeded from the seed (no global randomness),
## so a saved skirmish regenerates its map. Fair: every cell is painted together with its
## 180-degree mirror (x, y) -> (w-1-x, h-1-y), owners swapped; the player is side 0, bottom
## left. How a map is made:
## 1. The two bases: an HQ near the corner, a factory beside it, flat ground around.
## 2. The style's landmark: a river with bridges (and maybe a rubble ford), ridge lines with
##    passes, ramps and crags, a ruined town of blocks and streets, or some of each.
## 3. Scenery between: low hills (no cliffs), small ruins for cover, rubble.
## 4. Buildings: a neutral factory pair near the middle (medium, large), salvage yards
##    spread over each half (one near home).
## 5. Roads: from each base to the other through the middle, over every bridge, to the
##    middle factories.
## 6. The armies: a commander by the HQ, scavengers, a scout and a brawler in front.
## 7. Half the maps are turned over the anti-diagonal (river and ridges then run the other
##    way; the bases stay in their corners).
## Then it checks the map (every move class walks from its HQ to the enemy's and to every
## building, every bit of land can be walked to, cliffs only at ridges and crags, nothing on
## water) and, if it fails, makes another from a seed derived from this one.

const DB := preload("res://scripts/db.gd")

const SIZES := {"small": 12, "medium": 16, "large": 20}
const STYLES: Array[String] = ["river", "ridges", "ruins", "mixed"]
## Neutral salvage yards on the whole map.
const YARDS := {"small": 6, "medium": 8, "large": 10}
## Each side's starting units besides its commander.
const ARMY := {
	"small": ["scavenger", "scout", "brawler"],
	"medium": ["scavenger", "scavenger", "scout", "brawler"],
	"large": ["scavenger", "scavenger", "scout", "brawler", "scavenger"],
}
const TRIES := 40

const NAME_FIRST: Array[String] = ["Rust", "Ash", "Cinder", "Slag", "Bolt", "Gear", "Dust", "Iron", "Copper", "Scrap", "Ochre", "Tin", "Soot", "Brass", "Gravel", "Clinker"]
const NAME_SECOND := {
	"river": ["water Crossing", "ford Bend", "brook Bridges", "wash Fork", "mere Banks"],
	"ridges": ["back Ridges", "spine Heights", "fall Bluffs", "comb Crags", "tooth Ridge"],
	"ruins": ["holt Ruins", "gate Town", "market Ruins", "works Streets", "ton Ruins"],
	"mixed": ["moor Reach", "field Flats", "hollow Junction", "wick Barrens", "stead Frontier"],
}


## The map for this seed, size ("small", "medium", "large") and style ("river", "ridges",
## "ruins", "mixed"); an unknown size is medium, an unknown style mixed.
static func generate(seed: int, size: String, style: String) -> Dictionary:
	if not SIZES.has(size):
		size = "medium"
	if not style in STYLES:
		style = "mixed"
	var rules := DB.rules()
	var gen: Gen = null
	for attempt in TRIES:
		# Attempt 0 is the seed itself; later ones are derived from it.
		gen = Gen.new(rules, size, style, seed + attempt * 2654435761)
		gen.make()
		if gen.problem == "":
			break
	if gen.problem != "":
		gen = Gen.new(rules, size, style, seed)
		gen.make_plain()
	var map := gen.to_map()
	map["name"] = _name(seed, style)
	map["seed"] = seed
	map["size"] = size
	map["style"] = style
	return map


static func _name(seed: int, style: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var second: Array = NAME_SECOND[style]
	return NAME_FIRST[rng.randi_range(0, NAME_FIRST.size() - 1)] + str(second[rng.randi_range(0, second.size() - 1)])


## One try at a map. Grids are PackedByteArrays indexed y * n + x; the mirror of cell i is
## cells - 1 - i, and every write goes to both.
class Gen:
	const OPEN := 46     # .
	const ROAD := 61     # =
	const RUBBLE := 58   # :
	const RUINS := 35    # #
	const WATER := 126   # ~
	const BRIDGE := 98   # b
	const HQ := 72       # H
	const FACTORY := 70  # F
	const YARD := 89     # Y
	## Flags: bases (features keep out), a feature is here (scenery keeps out), a cliff is
	## meant here (ridges, crags), no building here, no road here (the river, fords).
	const KEEP := 1
	const USED := 2
	const CLIFF := 4
	const NOBUILD := 8
	const NOROAD := 16
	const FAR := 1 << 20
	const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	var rules := {}
	var size := ""
	var style := ""
	var n := 0
	var cells := 0
	var mid := 0
	var rng := RandomNumberGenerator.new()
	var t := PackedByteArray()
	var h := PackedByteArray()
	var flags := PackedByteArray()
	## A little noise for the road router (symmetric), so roads don't all run straight.
	var noise := PackedByteArray()
	## Entering cost by tile character, for each move class.
	var costs := {}
	var hq := Vector2i()
	var factory := Vector2i()
	## [cell, owner] for side 0's buildings and one of each neutral pair (mirrors added later).
	var sites := []
	## [type, cell] for side 0.
	var army := []
	## Bridge crossings: [near end (side 0's bank), far end].
	var crossings := []
	var problem := "not made"

	func _init(rules_data: Dictionary, size_name: String, style_name: String, seed: int) -> void:
		rules = rules_data
		size = size_name
		style = style_name
		n = int(SIZES[size])
		cells = n * n
		mid = n / 2 - 1
		rng.seed = seed
		for move_class: String in ["foot", "wheels", "treads"]:
			var table := PackedInt32Array()
			table.resize(256)
			for ch: String in rules.terrain:
				table[ch.unicode_at(0)] = int(rules.terrain[ch].cost.get(move_class, 0))
			costs[move_class] = table

	func _reset() -> void:
		t = PackedByteArray()
		t.resize(cells)
		t.fill(OPEN)
		h = PackedByteArray()
		h.resize(cells)
		flags = PackedByteArray()
		flags.resize(cells)
		noise = PackedByteArray()
		noise.resize(cells)
		for i in cells / 2:
			var v := rng.randi_range(0, 1)
			noise[i] = v
			noise[cells - 1 - i] = v
		sites = []
		army = []
		crossings = []

	func make() -> void:
		_reset()
		_bases()
		match style:
			"river":
				_river()
			"ridges":
				_ridges()
			"ruins":
				_ruins()
			_:
				_mixed()
		_scenery()
		_buildings()
		_roads()
		_place_army()
		if rng.randf() < 0.5:
			_turn_over()
		problem = _check()

	## A last resort that is always valid: open ground, a road between the bases.
	func make_plain() -> void:
		_reset()
		_bases()
		_buildings()
		_roads()
		_place_army()
		problem = _check()

	# --- painting (always the cell and its mirror) ------------------------------------

	func inside(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < n and y < n

	func tile(x: int, y: int) -> int:
		return t[y * n + x]

	func put(x: int, y: int, ch: int) -> void:
		var i := y * n + x
		t[i] = ch
		t[cells - 1 - i] = ch

	func lift(x: int, y: int, level: int) -> void:
		var i := y * n + x
		h[i] = level
		h[cells - 1 - i] = level

	func mark(x: int, y: int, flag: int) -> void:
		var i := y * n + x
		flags[i] |= flag
		flags[cells - 1 - i] |= flag

	func unmark(x: int, y: int, flag: int) -> void:
		var i := y * n + x
		flags[i] &= ~flag
		flags[cells - 1 - i] &= ~flag

	func has(x: int, y: int, flag: int) -> bool:
		return flags[y * n + x] & flag != 0

	func mirror(c: Vector2i) -> Vector2i:
		return Vector2i(n - 1 - c.x, n - 1 - c.y)

	# --- bases ----------------------------------------------------------------------------

	func _bases() -> void:
		# A step further in on a large map, so the long march doesn't decide the battle.
		var inset := 1 if size == "large" else 0
		hq = Vector2i(rng.randi_range(1, 2) + inset, n - 2 - inset - rng.randi_range(0, 1))
		var options := [hq + Vector2i(2, 0), hq + Vector2i(0, -2), hq + Vector2i(2, -1), hq + Vector2i(1, -2)]
		factory = options[rng.randi_range(0, options.size() - 1)]
		for y in range(hq.y - 2, hq.y + 3):
			for x in range(hq.x - 2, hq.x + 3):
				if inside(x, y):
					mark(x, y, KEEP)
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c := factory + d
			if inside(c.x, c.y):
				mark(c.x, c.y, KEEP)
		sites.append([hq, 0])
		sites.append([factory, 0])

	# --- river ----------------------------------------------------------------------------

	## A two-wide river across the middle, its course a column at a time: rows c[x], c[x]+1.
	func _course() -> PackedInt32Array:
		var c := PackedInt32Array()
		c.resize(n)
		c[mid] = mid
		for x in range(mid - 1, -1, -1):
			var hi := mid + 1 if x > 4 else mid
			var step := rng.randi_range(-1, 1) if rng.randf() < 0.4 else 0
			c[x] = clampi(c[x + 1] + step, mid - 1, hi)
		for x in range(mid + 1, n):
			c[x] = n - 2 - c[n - 1 - x]
		return c

	func _river() -> void:
		var c := _course()
		for x in range(0, mid + 1):
			for y in [c[x], c[x] + 1]:
				put(x, y, WATER)
				mark(x, y, USED | NOBUILD | NOROAD)
		# Bridges: a pair on the flanks, and sometimes one (two wide) in the middle.
		var bx := rng.randi_range(2, maxi(2, mid - 3))
		_bridge(bx, c)
		var centre := rng.randf() < (0.4 if size == "small" else 0.6)
		if centre:
			_bridge(mid, c)
		# Maybe a rubble ford: in the middle when there's no bridge there, else a flank pair.
		if not centre and rng.randf() < 0.75:
			_ford(mid, c)
		elif rng.randf() < 0.4:
			var fx := 0 if bx > 2 else -1
			if fx >= 0:
				_ford(fx, c)
		# High ground overlooking the flank bridge from the near bank.
		var side := 1 if rng.randf() < 0.5 else -1
		var hx := clampi(bx + side * 2, 1, n - 2)
		var hy := c[bx] + 3 + rng.randi_range(0, 1)
		_hill(Vector2i(hx, hy), 2 if size != "small" else 1)
		_hills(1 if size == "small" else 2, 2)

	func _bridge(x: int, c: PackedInt32Array) -> void:
		for y in [c[x], c[x] + 1]:
			put(x, y, BRIDGE)
		mark(x, c[x] - 1, NOBUILD)
		mark(x, c[x] + 2, NOBUILD)
		crossings.append([Vector2i(x, c[x] + 2), Vector2i(x, c[x] - 1)])

	func _ford(x: int, c: PackedInt32Array) -> void:
		for y in [c[x], c[x] + 1]:
			put(x, y, RUBBLE)

	# --- ridges ---------------------------------------------------------------------------

	func _ridges() -> void:
		if size != "small" and rng.randf() < 0.5:
			# Three, staggered: one across the middle, and one on each side's far flank
			# (bottom right for side 0, top left mirrored), so the lines leave lanes between.
			_ridge_line(mid, mid - n / 4 + 1 + rng.randi_range(-1, 0), mid, true)
			var length := n / 2 - 1 + rng.randi_range(0, 1)
			_ridge_line(mid + 3, n - length, n - 1, false)
		else:
			# Two: a long line across each half, with passes.
			var y0 := mid + 2 + rng.randi_range(0, 1 if size != "small" else 0)
			var span := int(round(n * rng.randf_range(0.55, 0.75)))
			var x0 := rng.randi_range(1, n - 1 - span)
			_ridge_line(y0, x0, x0 + span, false)
		# A crag or two: a level-3 knob on a ridge top, reachable from the ridge.
		_crags(1 if size == "small" else rng.randi_range(1, 2))
		_hills(1 if size == "small" else 2, 1)

	## A ridge two cells thick at about row y0 from column x0 to x1 (inclusive), level 2,
	## with cliff faces, a pass or two cut through it, and ramps up each face. A centre
	## ridge (`centre`) runs to the middle column and is mirrored onto the other half.
	func _ridge_line(y0: int, x0: int, x1: int, centre: bool) -> void:
		var c := PackedInt32Array()
		c.resize(n)
		c.fill(-1)
		if centre:
			c[mid] = mid
			for x in range(mid - 1, x0 - 1, -1):
				c[x] = clampi(c[x + 1] + (rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0), mid - 1, mid + 1)
			x1 = mid
		else:
			c[x0] = y0
			for x in range(x0 + 1, x1 + 1):
				c[x] = clampi(c[x - 1] + (rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0), y0 - 1, mini(y0 + 1, n - 3))
		for x in range(x0, x1 + 1):
			for y in [c[x], c[x] + 1]:
				if not inside(x, y) or has(x, y, KEEP) or has(x, y, USED):
					continue
				lift(x, y, 2)
				put(x, y, OPEN if rng.randf() < 0.85 else RUBBLE)
				mark(x, y, USED | CLIFF)
		# Passes: level-0 gaps through the line (one or two cells wide).
		var length := x1 - x0 + 1
		var passes := []
		var count := 1 if length < 9 else 2
		if centre:
			# The middle pass is the two centre columns (mirrored onto each other).
			if rng.randf() < 0.5:
				passes.append(mid)
				count = 0
			else:
				count = 1
		for k in count:
			var lo := x0 + 2 + k * length / maxi(1, count)
			var hi := mini(x1 - 2, x0 + (k + 1) * length / maxi(1, count) - 2)
			if centre:
				hi = mini(hi, mid - 2)
			if hi < lo:
				continue
			passes.append(rng.randi_range(lo, hi))
		var wide := size != "small"
		var cut := {}
		for p: int in passes:
			for x in ([p, p + 1] if wide and not (centre and p == mid) else [p]):
				if x > x1 and not centre:
					continue
				cut[x] = true
				for y in [c[x], c[x] + 1]:
					if inside(x, y) and has(x, y, CLIFF):
						lift(x, y, 0)
						put(x, y, OPEN)
						unmark(x, y, CLIFF)
		# Ramps: each stretch of ridge between passes gets one up each face.
		var start := x0
		var stretches := []
		for x in range(x0, x1 + 2):
			if x > x1 or cut.has(x):
				if x - 1 >= start:
					stretches.append([start, x - 1])
				start = x + 1
		for s: Array in stretches:
			for face in [-1, 1]:
				var rx := rng.randi_range(int(s[0]), int(s[1]))
				var ry: int = c[rx] - 1 if face < 0 else c[rx] + 2
				if inside(rx, ry) and not has(rx, ry, KEEP) and not has(rx, ry, CLIFF) and tile(rx, ry) != WATER:
					lift(rx, ry, 1)
					put(rx, ry, OPEN)
					mark(rx, ry, USED | NOBUILD)
			# The ends taper down sometimes (a ramp off the end).
			for end: int in [int(s[0]), int(s[1])]:
				if (end == x0 or end == x1) and not (centre and end == mid) and rng.randf() < 0.5:
					for y in [c[end], c[end] + 1]:
						if inside(end, y) and has(end, y, CLIFF):
							lift(end, y, 1)

	func _crags(count: int) -> void:
		var tops := []
		for y in n:
			for x in n:
				if has(x, y, CLIFF) and h[y * n + x] == 2:
					var flat := 0
					for d: Vector2i in DIRS:
						if inside(x + d.x, y + d.y) and h[(y + d.y) * n + x + d.x] == 2:
							flat += 1
					if flat >= 2:
						tops.append(Vector2i(x, y))
		for k in count:
			if tops.is_empty():
				return
			var c: Vector2i = tops[rng.randi_range(0, tops.size() - 1)]
			lift(c.x, c.y, 3)
			put(c.x, c.y, RUINS if rng.randf() < 0.3 else OPEN)
			mark(c.x, c.y, NOBUILD)
			tops = tops.filter(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) > 3 and absi(o.x - (n - 1 - c.x)) + absi(o.y - (n - 1 - c.y)) > 3)

	# --- ruins ----------------------------------------------------------------------------

	## Street lines for a town reaching out to `edge` from the middle: flags per column.
	func _streets(edge: int) -> PackedByteArray:
		var s := PackedByteArray()
		s.resize(n)
		var x := mid
		if rng.randf() < 0.5:
			s[mid] = 1   # a two-wide avenue down the middle
			x = mid - 1
		else:
			x = mid - 1  # a block on the middle; its street to the side
			s[x] = 1
			x -= 1
		while true:
			x -= rng.randi_range(2, 3)
			if x < edge:
				break
			s[x] = 1
			x -= 1
		for k in n / 2:
			s[n - 1 - k] = s[k]
		return s

	## A ruined town of blocks and streets in the square from `edge` to n-1-edge.
	func _town(edge: int) -> void:
		var cols := _streets(edge)
		var rows := _streets(edge)
		var lo := edge
		var top := edge
		var fills := {}
		for i in cells / 2:
			var x := i % n
			var y := i / n
			if x < lo or x > n - 1 - lo or y < top or y > n - 1 - top or has(x, y, KEEP):
				continue
			if cols[x] or rows[y]:
				put(x, y, ROAD if rng.randf() < 0.9 else RUBBLE)
				mark(x, y, USED)
				continue
			# Which block: the street before it in each direction.
			var bx := x
			while bx > lo and not cols[bx]:
				bx -= 1
			var by := y
			while by > top and not rows[by]:
				by -= 1
			var key := Vector2i(bx, by)
			if not fills.has(key):
				var roll := rng.randf()
				fills[key] = "ruin" if roll < 0.3 else "raised" if roll < 0.42 else "rubble" if roll < 0.64 else "plaza" if roll < 0.8 else "half"
			var fill: String = fills[key]
			var ch := OPEN
			match fill:
				"ruin":
					var roll := rng.randf()
					ch = RUINS if roll < 0.55 else RUBBLE if roll < 0.85 else OPEN
				"raised":
					ch = RUINS if rng.randf() < 0.4 else RUBBLE
					lift(x, y, 1)
				"rubble":
					ch = RUBBLE if rng.randf() < 0.6 else OPEN
				"plaza":
					ch = OPEN if rng.randf() < 0.85 else RUBBLE
				_:
					ch = RUINS if (x + y) % 2 == 0 or rng.randf() < 0.3 else OPEN
			put(x, y, ch)
			mark(x, y, USED)

	func _ruins() -> void:
		_town(n / 4)
		_hills(1 if size == "small" else 2, 2)

	# --- mixed ----------------------------------------------------------------------------

	## Some of each: a small ruined town in the middle, a stream from each side's flank
	## (bridged or forded), a short ridge on each flank, a hill.
	func _mixed() -> void:
		_town(mid - (2 if size == "small" else 3))
		# Streams: in from the left edge (and from the right, mirrored) toward the town.
		var c := _course()
		var reach := rng.randi_range(n / 4, n / 3)
		for x in range(0, reach):
			for y in [c[x], c[x] + 1]:
				if not has(x, y, USED) and not has(x, y, KEEP):
					put(x, y, WATER)
					mark(x, y, USED | NOBUILD | NOROAD)
		var bx := rng.randi_range(1, maxi(1, reach - 2))
		if rng.randf() < 0.6:
			_bridge(bx, c)
		else:
			_ford(bx, c)
		# A short ridge on the flank (bottom right, and top left mirrored).
		var length := rng.randi_range(n / 4, n / 3)
		var y0 := n - 4 - rng.randi_range(0, 1)
		var x0 := n - 2 - length
		if rng.randf() < 0.5:
			_ridge_line(y0, x0, x0 + length, false)
			_crags(1)
		else:
			_hill(Vector2i(x0 + length / 2, y0), 2)
		_hills(1, 1)

	# --- scenery --------------------------------------------------------------------------

	## A cone of a hill: `peak` at the centre, one less a step out. Never next to water or
	## on a feature, so it makes no cliffs.
	func _hill(c: Vector2i, peak: int) -> bool:
		for y in range(c.y - peak - 1, c.y + peak + 2):
			for x in range(c.x - peak - 1, c.x + peak + 2):
				if not inside(x, y):
					continue
				var d := absi(x - c.x) + absi(y - c.y)
				if d <= peak and (has(x, y, KEEP) or has(x, y, CLIFF) or tile(x, y) in [WATER, BRIDGE]):
					return false
		# The mirrored hill mustn't overlap this one (it would double up near the middle).
		var m := mirror(c)
		if absi(m.x - c.x) + absi(m.y - c.y) <= peak * 2 + 1:
			return false
		for y in range(c.y - peak, c.y + peak + 1):
			for x in range(c.x - peak, c.x + peak + 1):
				if not inside(x, y):
					continue
				var level := peak - absi(x - c.x) - absi(y - c.y)
				if level > 0 and level > h[y * n + x]:
					lift(x, y, level)
					mark(x, y, USED)
		return true

	## `count` hills for each side, of up to `peak`, on open ground.
	func _hills(count: int, peak: int) -> void:
		var made := 0
		for attempt in 30:
			if made >= count:
				return
			var c := Vector2i(rng.randi_range(1, n - 2), rng.randi_range(1, n - 2))
			if has(c.x, c.y, USED):
				continue
			if _hill(c, rng.randi_range(1, peak)):
				made += 1

	## Cover and rough ground in small clumps: ruins (cover) and rubble patches.
	func _scenery() -> void:
		var clumps: int = {"small": 2, "medium": 3, "large": 5}[size]
		var patches: int = {"small": 2, "medium": 3, "large": 5}[size]
		if style == "ruins":
			clumps -= 1
		for k in clumps:
			_clump(RUINS, rng.randi_range(1, 3))
		for k in patches:
			_clump(RUBBLE, rng.randi_range(2, 4))

	func _clump(ch: int, count: int) -> void:
		for attempt in 12:
			var c := Vector2i(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
			if has(c.x, c.y, USED) or has(c.x, c.y, KEEP) or tile(c.x, c.y) != OPEN:
				continue
			var m := mirror(c)
			if absi(m.x - c.x) + absi(m.y - c.y) < 3:
				continue
			var at := c
			for k in count:
				if inside(at.x, at.y) and not has(at.x, at.y, USED) and not has(at.x, at.y, KEEP) and tile(at.x, at.y) == OPEN:
					put(at.x, at.y, ch)
					mark(at.x, at.y, USED)
				at += DIRS[rng.randi_range(0, 3)]
			return

	# --- buildings ------------------------------------------------------------------------

	func _site_ok(c: Vector2i) -> bool:
		if not inside(c.x, c.y) or has(c.x, c.y, NOBUILD) or has(c.x, c.y, KEEP):
			return false
		var ch := tile(c.x, c.y)
		if not ch in [OPEN, RUBBLE, ROAD]:
			return false
		if h[c.y * n + c.x] > 2:
			return false
		var m := mirror(c)
		return absi(m.x - c.x) + absi(m.y - c.y) >= 3

	## The closest any building (and its mirror) is to `c`.
	func _spacing(c: Vector2i) -> int:
		var best := FAR
		for s: Array in sites:
			for o: Vector2i in [s[0], mirror(s[0])]:
				best = mini(best, absi(o.x - c.x) + absi(o.y - c.y))
		var m := mirror(c)
		return mini(best, absi(m.x - c.x) + absi(m.y - c.y))

	func _buildings() -> void:
		var enemy := mirror(hq)
		# The middle factory pair: near the centre, on side 0's half.
		if size != "small":
			var best := Vector2i(-1, -1)
			var score := -INF
			for y in range(mid - 3, mid + 5):
				for x in range(mid - 3, mid + 5):
					var c := Vector2i(x, y)
					if not _site_ok(c) or _dist(c, hq) >= _dist(c, enemy):
						continue
					var m := mirror(c)
					var apart := absi(m.x - c.x) + absi(m.y - c.y)
					# Each a short way toward its own side of the middle (closer on medium).
					var v := -absf(apart - (6.0 if size == "medium" else 8.0)) - 0.3 * absi((x - mid) - (mid + 1 - y)) + rng.randf() * 1.5
					if tile(x, y) == ROAD:
						v -= 1.0
					for d: Vector2i in DIRS:
						if inside(x + d.x, y + d.y) and tile(x + d.x, y + d.y) in [WATER, BRIDGE]:
							v -= 2.0
					if v > score:
						score = v
						best = c
			if best.x >= 0:
				sites.append([best, -1])
				put(best.x, best.y, FACTORY)
		# Yards: half of each side's in its own back country (one close to home), the rest
		# spread over the half: the best spaced of a few picks.
		var yards: int = YARDS[size] / 2
		var reach := [5, n / 2 - 1, n / 2 + 1]
		for k in yards:
			var limit: int = reach[mini(k, 2)] if k < (yards + 1) / 2 else n * 2
			var best := Vector2i(-1, -1)
			var score := -INF
			for pick in 60:
				if pick >= 40 and best.x >= 0:
					break
				var c := Vector2i(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
				if not _site_ok(c) or _dist(c, hq) >= _dist(c, enemy):
					continue
				var home := _dist(c, hq)
				if pick < 40 and (home < 3 or home > limit):
					continue
				var v := float(mini(_spacing(c), 6)) + rng.randf()
				if tile(c.x, c.y) == ROAD:
					v -= 1.5
				if v > score:
					score = v
					best = c
			if best.x >= 0:
				sites.append([best, -1])
				put(best.x, best.y, YARD)
		put(hq.x, hq.y, HQ)
		put(factory.x, factory.y, FACTORY)

	func _dist(a: Vector2i, b: Vector2i) -> int:
		return absi(a.x - b.x) + absi(a.y - b.y)

	# --- roads ----------------------------------------------------------------------------

	func _road_cost(i: int, j: int) -> int:
		var ch := t[j]
		var climb := absi(int(h[j]) - int(h[i]))
		if climb > 1 or ch == WATER:
			return 0
		var c := 4
		match ch:
			ROAD, BRIDGE:
				c = 1
			RUBBLE:
				c = 6
			RUINS:
				c = 10
			HQ, FACTORY, YARD:
				c = 6
		return c + climb * 3 + noise[j]

	## The cheapest way for a road from a cell to any of the goals (cell indices), as a list
	## of cell indices from the start (Dial's buckets: step costs are small).
	func _route(from: Vector2i, goals: Dictionary) -> PackedInt32Array:
		var dist := PackedInt32Array()
		dist.resize(cells)
		dist.fill(FAR)
		var prev := PackedInt32Array()
		prev.resize(cells)
		prev.fill(-1)
		var buckets := []
		for k in 16:
			buckets.append([])
		var s := from.y * n + from.x
		dist[s] = 0
		buckets[0].append(s)
		var waiting := 1
		var now := 0
		var found := -1
		while waiting > 0:
			var bucket: Array = buckets[now & 15]
			if bucket.is_empty():
				now += 1
				continue
			var i: int = bucket.pop_back()
			waiting -= 1
			if dist[i] != now:
				continue
			if goals.has(i) and i != s:
				found = i
				break
			var x := i % n
			var y := i / n
			for d: Vector2i in DIRS:
				var nx := x + d.x
				var ny := y + d.y
				if nx < 0 or ny < 0 or nx >= n or ny >= n:
					continue
				var j := ny * n + nx
				var c := _road_cost(i, j)
				if c > 0 and now + c < dist[j]:
					dist[j] = now + c
					prev[j] = i
					buckets[(now + c) & 15].append(j)
					waiting += 1
		var path := PackedInt32Array()
		var at := found
		while at >= 0:
			path.append(at)
			at = prev[at]
		path.reverse()
		return path

	func _pave(path: PackedInt32Array) -> void:
		for i in path:
			if t[i] in [OPEN, RUBBLE, RUINS] and not flags[i] & NOROAD:
				put(i % n, i / n, ROAD)

	func _road(from: Vector2i, to: Vector2i) -> void:
		_pave(_route(from, {to.y * n + to.x: true}))

	func _roads() -> void:
		var enemy := mirror(hq)
		_road(hq, factory)
		# The bridges first (each joins both banks to the bases), then the bases through the
		# middle, then the middle factories to the nearest road.
		for cross: Array in crossings:
			_road(hq, cross[0])
			_road(cross[1], enemy)
		var centre := {}
		for c: Vector2i in [Vector2i(mid, mid), Vector2i(mid + 1, mid), Vector2i(mid, mid + 1), Vector2i(mid + 1, mid + 1)]:
			centre[c.y * n + c.x] = true
		if style != "river":
			var path := _route(hq, centre)
			_pave(path)
			if not path.is_empty():
				# Join the two halves across the centre.
				var end := Vector2i(path[-1] % n, path[-1] / n)
				_road(end, mirror(end))
		for s: Array in sites:
			if int(s[1]) == -1 and tile(s[0].x, s[0].y) == FACTORY:
				var roads := {}
				for i in cells:
					if t[i] == ROAD:
						roads[i] = true
				_pave(_route(s[0], roads))

	# --- the armies -----------------------------------------------------------------------

	func _place_army() -> void:
		var enemy := mirror(hq)
		var taken := {hq: true, factory: true}
		for s: Array in sites:
			taken[s[0]] = true
		var types: Array = ["commander"] + ARMY[size]
		for type: String in types:
			var move_class := "foot"
			for u: Dictionary in rules.units:
				if str(u.id) == type:
					move_class = str(u["class"])
			var best := Vector2i(-1, -1)
			var score := -INF
			for y in range(hq.y - 4, hq.y + 3):
				for x in range(hq.x - 2, hq.x + 5):
					var c := Vector2i(x, y)
					if not inside(x, y) or taken.has(c) or _dist(c, hq) > 4:
						continue
					if costs[move_class][tile(x, y)] <= 0:
						continue
					var v := 0.0
					if type == "commander":
						v = -absf(_dist(c, hq) - 1.0) * 3.0 - _dist(c, factory) * 0.3
					else:
						v = -float(_dist(c, enemy)) - absf(_dist(c, hq) - 3.0)
					v += rng.randf() * 0.8
					if v > score:
						score = v
						best = c
			if best.x >= 0:
				taken[best] = true
				army.append([type, best])

	# --- turning over ---------------------------------------------------------------------

	## Reflects everything over the anti-diagonal: (x, y) -> (n-1-y, n-1-x). The bases stay
	## in their corners; what ran across now runs up and down.
	func _turn_over() -> void:
		var nt := PackedByteArray()
		nt.resize(cells)
		var nh := PackedByteArray()
		nh.resize(cells)
		var nf := PackedByteArray()
		nf.resize(cells)
		for y in n:
			for x in n:
				var j := (n - 1 - x) * n + (n - 1 - y)
				nt[j] = t[y * n + x]
				nh[j] = h[y * n + x]
				nf[j] = flags[y * n + x]
		t = nt
		h = nh
		flags = nf
		hq = _flip(hq)
		factory = _flip(factory)
		for s: Array in sites:
			s[0] = _flip(s[0])
		for u: Array in army:
			u[1] = _flip(u[1])

	func _flip(c: Vector2i) -> Vector2i:
		return Vector2i(n - 1 - c.y, n - 1 - c.x)

	# --- checking -------------------------------------------------------------------------

	## Every cell a move class can walk to from `from` (1 where it can).
	func _walk(move_class: String, from: Vector2i) -> PackedByteArray:
		var table: PackedInt32Array = costs[move_class]
		var seen := PackedByteArray()
		seen.resize(cells)
		var s := from.y * n + from.x
		seen[s] = 1
		var todo := PackedInt32Array([s])
		var k := 0
		while k < todo.size():
			var i := todo[k]
			k += 1
			var x := i % n
			var y := i / n
			for d: Vector2i in DIRS:
				var nx := x + d.x
				var ny := y + d.y
				if nx < 0 or ny < 0 or nx >= n or ny >= n:
					continue
				var j := ny * n + nx
				if seen[j] or table[t[j]] <= 0 or absi(int(h[j]) - int(h[i])) > 1:
					continue
				seen[j] = 1
				todo.append(j)
		return seen

	## What's wrong with the map ("" when nothing).
	func _check() -> String:
		for i in cells:
			if t[i] != t[cells - 1 - i] or h[i] != h[cells - 1 - i]:
				return "not symmetric"
			if h[i] > 3:
				return "too high"
		# Cliffs only where meant: a step of two levels or more touches a ridge or crag.
		for y in n:
			for x in n:
				var i := y * n + x
				for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					if x + d.x >= n or y + d.y >= n:
						continue
					var j := (y + d.y) * n + x + d.x
					if absi(int(h[i]) - int(h[j])) > 1 and not (flags[i] & CLIFF or flags[j] & CLIFF):
						return "a stray cliff at %d,%d" % [x, y]
		var buildings := []
		for s: Array in sites:
			buildings.append(s[0])
			buildings.append(mirror(s[0]))
		var enemy := mirror(hq)
		for move_class: String in ["foot", "wheels", "treads"]:
			var seen := _walk(move_class, hq)
			for b: Vector2i in buildings:
				if not seen[b.y * n + b.x]:
					return "%s can't reach %s" % [move_class, b]
			if move_class == "foot":
				for i in cells:
					if t[i] != WATER and not seen[i]:
						return "land nobody can walk to at %d,%d" % [i % n, i / n]
			for u: Array in army:
				var c: Vector2i = u[1]
				var unit_class := "foot"
				for info: Dictionary in rules.units:
					if str(info.id) == str(u[0]):
						unit_class = str(info["class"])
				if unit_class == move_class and not seen[c.y * n + c.x]:
					return "%s stands where it can't move from" % u[0]
		if not _walk("treads", hq)[enemy.y * n + enemy.x]:
			return "treads can't reach the enemy"
		if army.size() < 1 + ARMY[size].size():
			return "no room for the army"
		return ""

	# --- the map --------------------------------------------------------------------------

	func to_map() -> Dictionary:
		var tile_rows := []
		var height_rows := []
		for y in n:
			tile_rows.append(t.slice(y * n, y * n + n).get_string_from_ascii())
			var levels := ""
			for x in n:
				levels += str(h[y * n + x])
			height_rows.append(levels)
		var list := []
		for s: Array in sites:
			var c: Vector2i = s[0]
			var owner := int(s[1])
			list.append({"cell": [c.x, c.y], "owner": owner})
			var m := mirror(c)
			list.append({"cell": [m.x, m.y], "owner": owner if owner < 0 else 1 - owner})
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cell[1] < b.cell[1] or (a.cell[1] == b.cell[1] and a.cell[0] < b.cell[0]))
		var people := []
		for side in 2:
			for u: Array in army:
				var c: Vector2i = u[1] if side == 0 else mirror(u[1])
				people.append({"type": u[0], "side": side, "cell": [c.x, c.y]})
		return {
			"id": "skirmish",
			"commanders": ["vell", "grist"],
			"tiles": tile_rows,
			"heights": height_rows,
			"buildings": list,
			"units": people,
		}
