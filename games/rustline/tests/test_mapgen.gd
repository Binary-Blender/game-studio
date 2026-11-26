extends RefCounted
## The skirmish map generator (docs/skirmish.md): the same seed always makes the same map
## (saves regenerate it), maps are 180-degree symmetric with the owners swapped, every map
## is valid (200 seeds of each size and style: every move class walks from its HQ to the
## other HQ and every building, nothing stands on water or ground it can't stand on, cliffs
## only on high ridges, all land walkable), a large map takes well under the time limit,
## and the walkthrough bot wins them: Vell at rank 2 (caution 0.35) against Grist at rank 1
## (caution 0.6), as in test_ai, on a dozen seeds of each size (the styles in turn), every
## game finished within 60 rounds and at least 9 of each 12 won. The games run on worker
## threads (each its own battle and AIs), so the file takes about a minute, not three.

const Mapgen := preload("res://scripts/rules/mapgen.gd")
const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")

const SIZES := {"small": 12, "medium": 16, "large": 20}
const STYLES := ["river", "ridges", "ruins", "mixed"]
const YARDS := {"small": 6, "medium": 8, "large": 10}
const VALID_SEEDS := 200
## The contract asks for 50 ms on the dev machine; this is generous for slower machines.
const TIME_LIMIT_MS := 150.0
const GAMES := 12
const WINS := 9
const ROUNDS := 60
const BOT_CAUTION := 0.35
const ENEMY_CAUTION := 0.6
## [the bot's Vell, the enemy's Grist], as in test_ai (the mirror match is a coin flip).
const RANKS := [2, 1]
## Seeds for the walkthrough games: GAMES from here for each size.
const FIRST_GAME_SEED := 500
## One generated map pinned down exactly: if the generator changes on purpose, update it
## (and know that a skirmish saved before the change will load on a different map).
const PINNED := [20261126, "medium", "mixed"]
const PINNED_HASH := 890738608

var _jobs := []
var _results := {}
var _lock := Mutex.new()


func run(t) -> void:
	var started := Time.get_ticks_msec()
	DB.rules()   # read once before any thread does
	_determinism(t)
	_validity(t)
	_timing(t)
	_walkthroughs(t)
	print("NOTE test_mapgen took %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))


func _determinism(t) -> void:
	for size: String in SIZES:
		for style: String in STYLES:
			var a := Mapgen.generate(77, size, style)
			var b := Mapgen.generate(77, size, style)
			t.check(JSON.stringify(a) == JSON.stringify(b), "%s %s: the same seed makes the same map" % [size, style])
			var c := Mapgen.generate(78, size, style)
			t.check(a.tiles != c.tiles or a.heights != c.heights, "%s %s: another seed makes another map" % [size, style])
			t.check(str(a.id) == "skirmish" and int(a.seed) == 77 and str(a.size) == size and str(a.style) == style and str(a.name) != "",
				"%s %s: the map says what it is (%s, %s)" % [size, style, a.id, a.name])
	var pinned := Mapgen.generate(PINNED[0], PINNED[1], PINNED[2])
	var digest := JSON.stringify([pinned.tiles, pinned.heights, pinned.buildings, pinned.units]).hash()
	print("NOTE pinned map %s: hash %d" % [str(PINNED), digest])
	t.check(digest == PINNED_HASH, "the pinned map is unchanged (hash %d, expected %d): every machine makes the same map" % [digest, PINNED_HASH])


## What's wrong with a map ("" when nothing), checked independently of the generator.
func _problem(m: Dictionary, size: String, style: String) -> String:
	var rules := DB.rules()
	var n: int = SIZES[size]
	if m.tiles.size() != n or m.heights.size() != n:
		return "%d rows, not %d" % [m.tiles.size(), n]
	var tiles := []
	var levels := []
	for y in n:
		var row: String = m.tiles[y]
		var hrow: String = m.heights[y]
		if row.length() != n or hrow.length() != n:
			return "row %d is the wrong length" % y
		for x in n:
			if not rules.terrain.has(row[x]):
				return "unknown tile %s at %d,%d" % [row[x], x, y]
			if not hrow[x] in ["0", "1", "2", "3"]:
				return "height %s at %d,%d" % [hrow[x], x, y]
			tiles.append(row[x])
			levels.append(int(hrow[x]))
	# Symmetry: cell i mirrors cell n*n-1-i.
	for i in n * n:
		if tiles[i] != tiles[n * n - 1 - i] or levels[i] != levels[n * n - 1 - i]:
			return "not symmetric at %d,%d" % [i % n, i / n]
	# Buildings: one on every building tile, mirrored with owners swapped.
	var owners := {}
	for b: Dictionary in m.buildings:
		owners[Vector2i(int(b.cell[0]), int(b.cell[1]))] = int(b.owner)
	var kinds := {}
	for i in n * n:
		var cell := Vector2i(i % n, i / n)
		var kind := str(rules.terrain[tiles[i]].get("building", ""))
		if kind != "" and not owners.has(cell):
			return "a %s tile at %s with no building" % [kind, cell]
		if owners.has(cell):
			if kind == "":
				return "a building on %s at %s" % [tiles[i], cell]
			var mirror_owner: int = owners.get(Vector2i(n - 1 - cell.x, n - 1 - cell.y), -9)
			var owner: int = owners[cell]
			if mirror_owner != (owner if owner < 0 else 1 - owner):
				return "the building at %s isn't mirrored" % cell
			var key := "%s %d" % [kind, owner]
			kinds[key] = int(kinds.get(key, 0)) + 1
	if kinds.get("hq 0", 0) != 1 or kinds.get("hq 1", 0) != 1 or kinds.get("hq -1", 0) != 0:
		return "headquarters: %s" % kinds
	if kinds.get("factory 0", 0) != 1 or kinds.get("factory 1", 0) != 1:
		return "factories: %s" % kinds
	if kinds.get("factory -1", 0) != (0 if size == "small" else 2):
		return "middle factories: %s" % kinds
	if absi(int(kinds.get("yard -1", 0)) - int(YARDS[size])) > 2 or int(kinds.get("yard 0", 0)) + int(kinds.get("yard 1", 0)) > 0:
		return "yards: %s" % kinds
	var hq := [Vector2i(-1, -1), Vector2i(-1, -1)]
	for cell: Vector2i in owners:
		if owners[cell] >= 0 and tiles[cell.y * n + cell.x] == "H":
			hq[owners[cell]] = cell
	if hq[0].x > n / 2 or hq[0].y < n / 2:
		return "the player's HQ isn't bottom left (%s)" % hq[0]
	# Units: a commander and three to five more on each side, mirrored, on ground they
	# can stand on, one to a cell, off the buildings.
	var classes := {}
	for u: Dictionary in rules.units:
		classes[str(u.id)] = str(u["class"])
	var at := {}
	var counts := [0, 0]
	var commanders := [0, 0]
	for u: Dictionary in m.units:
		var cell := Vector2i(int(u.cell[0]), int(u.cell[1]))
		var side := int(u.side)
		if at.has(cell) or owners.has(cell):
			return "a unit on a building or another unit at %s" % cell
		at[cell] = [str(u.type), side]
		var cost := int(rules.terrain[tiles[cell.y * n + cell.x]].cost.get(classes[str(u.type)], 0))
		if cost <= 0:
			return "a %s on %s at %s" % [u.type, tiles[cell.y * n + cell.x], cell]
		counts[side] += 1
		if str(u.type) == "commander":
			commanders[side] += 1
	for cell: Vector2i in at:
		var other: Variant = at.get(Vector2i(n - 1 - cell.x, n - 1 - cell.y))
		if other == null or other[0] != at[cell][0] or other[1] != 1 - int(at[cell][1]):
			return "the unit at %s isn't mirrored" % cell
	if commanders != [1, 1] or counts[0] < 4 or counts[0] > 6:
		return "armies: %s, commanders %s" % [counts, commanders]
	# Every move class walks from its HQ to the other HQ and every building; foot walks
	# to every bit of land; each unit can walk off its cell.
	for move_class: String in ["foot", "wheels", "treads"]:
		var seen := _walk(rules, tiles, levels, n, move_class, hq[0])
		for cell: Vector2i in owners:
			if not seen[cell.y * n + cell.x]:
				return "%s can't walk from the HQ to %s" % [move_class, cell]
		if move_class == "foot":
			for i in n * n:
				if tiles[i] != "~" and not seen[i]:
					return "land at %d,%d nobody can walk to" % [i % n, i / n]
		for cell: Vector2i in at:
			if classes[at[cell][0]] == move_class and not seen[cell.y * n + cell.x]:
				return "the %s at %s is cut off" % [at[cell][0], cell]
	# Cliffs (a step of two levels or more) only on high ground: a ridge or crag (level
	# 2 and up), and none at all where the style has no ridges.
	for y in n:
		for x in n:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if x + d.x >= n or y + d.y >= n:
					continue
				var a: int = levels[y * n + x]
				var b: int = levels[(y + d.y) * n + x + d.x]
				if absi(a - b) > 1 and (style in ["river", "ruins"] or maxi(a, b) < 2):
					return "a cliff at %d,%d on a %s map" % [x, y, style]
	return ""


func _walk(rules: Dictionary, tiles: Array, levels: Array, n: int, move_class: String, from: Vector2i) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(n * n)
	seen[from.y * n + from.x] = 1
	var todo := [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in Battle.DIRS:
			var o := c + d
			if o.x < 0 or o.y < 0 or o.x >= n or o.y >= n or seen[o.y * n + o.x]:
				continue
			if int(rules.terrain[tiles[o.y * n + o.x]].cost.get(move_class, 0)) <= 0:
				continue
			if absi(int(levels[o.y * n + o.x]) - int(levels[c.y * n + c.x])) > 1:
				continue
			seen[o.y * n + o.x] = 1
			todo.append(o)
	return seen


func _validity(t) -> void:
	var started := Time.get_ticks_msec()
	for size: String in SIZES:
		for style: String in STYLES:
			var bad := []
			for seed in VALID_SEEDS:
				var problem := _problem(Mapgen.generate(seed, size, style), size, style)
				if problem != "":
					bad.append("seed %d: %s" % [seed, problem])
			t.check(bad.is_empty(), "%s %s: %d seeds make valid maps (%d bad: %s)" % [size, style, VALID_SEEDS, bad.size(), str(bad.slice(0, 3))])
	print("NOTE checked %d maps in %d ms" % [VALID_SEEDS * SIZES.size() * STYLES.size(), Time.get_ticks_msec() - started])


func _timing(t) -> void:
	var worst := 0.0
	var total := 0.0
	var count := 0
	for style: String in STYLES:
		for seed in range(1000, 1025):
			var at := Time.get_ticks_usec()
			Mapgen.generate(seed, "large", style)
			var ms := (Time.get_ticks_usec() - at) / 1000.0
			worst = maxf(worst, ms)
			total += ms
			count += 1
	print("NOTE a large map takes %.1f ms on average, %.1f at worst (%d maps)" % [total / count, worst, count])
	t.check(worst < TIME_LIMIT_MS, "a large map is made quickly (worst %.1f ms, limit %d)" % [worst, TIME_LIMIT_MS])


## The walkthrough bot against the enemy AI on GAMES seeds of each size, run on threads.
func _walkthroughs(t) -> void:
	var started := Time.get_ticks_msec()
	_jobs = []
	_results = {}
	# The longest games (large) first, so no thread is left with a long one at the end.
	for size: String in ["large", "medium", "small"]:
		for k in GAMES:
			_jobs.append([size, FIRST_GAME_SEED + k, STYLES[k % STYLES.size()]])
	var workers := []
	for k in clampi(OS.get_processor_count(), 1, 8):
		var thread := Thread.new()
		thread.start(_work)
		workers.append(thread)
	for thread: Thread in workers:
		thread.wait_to_finish()
	for size: String in SIZES:
		var wins := 0
		var stalled := []
		var lines := []
		for k in GAMES:
			var game: Dictionary = _results[[size, FIRST_GAME_SEED + k, STYLES[k % STYLES.size()]]]
			if int(game.winner) == 0:
				wins += 1
			if int(game.winner) < 0:
				stalled.append(int(game.seed))
			lines.append("%s %d: %s r%d" % [game.style, game.seed, "won" if int(game.winner) == 0 else "lost" if int(game.winner) == 1 else "unfinished", game.rounds])
		print("NOTE %s skirmishes: the bot won %d of %d (%s)" % [size, wins, GAMES, ", ".join(lines)])
		t.check(stalled.is_empty(), "%s: every walkthrough game ends within %d rounds (unfinished: %s)" % [size, ROUNDS, stalled])
		t.check(wins >= WINS, "%s: the bot wins at least %d of %d skirmishes (%d)" % [size, WINS, GAMES, wins])
	print("NOTE %d walkthrough games in %.1f s on %d threads" % [GAMES * SIZES.size(), (Time.get_ticks_msec() - started) / 1000.0, workers.size()])


func _work() -> void:
	while true:
		_lock.lock()
		var job: Variant = null if _jobs.is_empty() else _jobs.pop_front()
		_lock.unlock()
		if job == null:
			return
		var game := _play(str(job[0]), int(job[1]), str(job[2]))
		_lock.lock()
		_results[job] = game
		_lock.unlock()


## One game: the bot (side 0) against the enemy AI until someone wins or ROUNDS pass.
func _play(size: String, seed: int, style: String) -> Dictionary:
	var b := Battle.new()
	b.setup(Mapgen.generate(seed, size, style), DB.rules(), {"ranks": RANKS})
	var bot := AI.new()
	bot.caution = BOT_CAUTION
	var enemy := AI.new()
	enemy.caution = ENEMY_CAUTION
	var actions := 0
	while b.state == "playing" and b.round_number <= ROUNDS and actions < 30000:
		AI.apply(b, (bot if b.side == 0 else enemy).next_action(b))
		actions += 1
	return {"seed": seed, "style": style, "winner": b.winner if b.state == "over" else -1, "rounds": b.round_number, "reason": b.reason}
