extends RefCounted
## One level's city, and every rule of Boomtown: the grid, coins, score, the clock,
## growth, combos and fires. No drawing and no input here: the board (scripts/board.gd)
## draws it and calls click(); tests and the walkthrough bot drive it the same way.
##
## Tiles are Dictionaries: {"type", "level", "progress", "fire", "scored", "water", "hill",
## "broken", "jam"}. hill: building there costs double and pays double points. broken > 0:
## seconds a power plant has been out in a blackout (no power until it's clicked). jam > 0: seconds left on a
## traffic jam on a road (lots near it stall until it's clicked or clears). type is
## "grass", "water", "road" (a bridge when on water), "highway" (pre-placed, can't be
## bulldozed), a zone ("home", "shop", "factory") or a structure ("power", "park").
## water says the tile is water underneath, so bulldozing a bridge leaves water.
## level is a zone's stage, 0 (empty lot) to 3; structures are always 1 (built whole).
## progress (0..1) is how far it is to the next stage; fire > 0 is seconds left
## before a burning building is lost. scored is the highest stage this tile has ever
## been paid for: it survives bulldozing and burning, so regrowth never pays twice
## (otherwise letting buildings burn, or bulldozing and rebuilding, farms points).

const ZONES := ["home", "shop", "factory"]
## Built whole and never grow, earn or score: power plants and parks.
const STRUCTURES := ["power", "park"]
## What blows smoke that stops homes growing past stage 1.
const SMOKY := ["factory", "power"]
const MAX_LEVEL := 3
## Rules are evaluated on this fixed step, so results don't depend on frame rate.
const TICK := 0.25
const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var level: Dictionary = {}
var tools: Dictionary = {}
var zones: Dictionary = {}
var rules: Dictionary = {}
var width := 0
var height := 0
var tiles: Array = []
var coins := 0.0
var score := 0
var time_left := 0.0
var elapsed := 0.0
## "playing", "won", "lost", or (endless mode, which can't be won) "ended"
var state := "playing"
var time_bonus := 0
## Growths in a row with no gap longer than the combo window, and what they're worth.
var chain := 0
var multiplier := 1
## Bumped by anything that changes the map, so the board can cache previews and layers.
var version := 0
## Bumped only when a tile's type changes (building, bulldozing): all the ground drawing
## depends on, so growth and fires never make the board redraw its ground.
var layout_version := 0
## What happened since the board last looked: {"kind", "cell", "points", ...}.
var events: Array = []
var rng := RandomNumberGenerator.new()

var _tick := 0.0
var _since_growth := INF
var _next_fire := INF
var _next_blackout := INF
var _next_jam := INF
var _next_milestone := INF
## Undo: what the last stroke (one press, and any drag) changed, when it began, and what
## has grown since. A stroke starts with its first change (a failed click doesn't wipe
## the undo); clicks outside strokes (the bot's) aren't recorded at all.
var _stroke: Array = []
var _stroke_at := -INF
var _stroke_pending := false
var _recording := false
var _grown_since_stroke: Array = []
var _enabled_checked_at := -1
var _enabled_answer := false
var _connected := {}
var _roads_dirty := true
## Per-version caches (stack/05: the finale's 16 x 16 town dropped frames without
## them): each lot's need, and which cells are powered, smoky or by a park. Anything
## that changes what a lot needs bumps `version`; preview() drops the cache around its
## temporary change.
var _cache_version := -1
var _need := {}
var _powered := {}
var _smoky := {}
var _parked := {}
var _jammed := {}


func setup(level_data: Dictionary, buildings: Dictionary, seed_value: int = 1) -> void:
	# Copies, so changing one city's numbers (a test, a mode) can never leak into the
	# game's data or another city: a test once did, and every later level ran fast.
	level = level_data.duplicate(true)
	tools = buildings.tools.duplicate(true)
	zones = buildings.zones.duplicate(true)
	rules = buildings.rules.duplicate(true)
	width = int(level.size[0])
	height = int(level.size[1])
	tiles = []
	for i in width * height:
		tiles.append({"type": "grass", "level": 0, "progress": 0.0, "fire": 0.0, "scored": 0, "water": false, "hill": false, "broken": 0.0, "jam": 0.0})
	# Optional terrain: one string per row, "." grass, "~" water, "=" highway over water,
	# "^" hill.
	var rows: Array = level.get("terrain", [])
	for y in rows.size():
		var row: String = rows[y]
		for x in mini(row.length(), width):
			var t := tile(Vector2i(x, y))
			match row[x]:
				"~":
					t.type = "water"
					t.water = true
				"=":
					t.type = "highway"
					t.water = true
				"^":
					t.hill = true
	for entry: Array in level.entries:
		tile(Vector2i(int(entry[0]), int(entry[1]))).type = "highway"
	coins = float(level.coins)
	time_left = float(level.time)
	rng.seed = seed_value
	if level.get("fires") is Dictionary:
		_next_fire = float(level.fires.first)
	if level.get("blackouts") is Dictionary:
		_next_blackout = float(level.blackouts.first)
	if level.get("jams") is Dictionary:
		_next_jam = float(level.jams.first)
	if level.get("endless", false):
		_next_milestone = float(level.milestone)
	_roads_dirty = true


# --- the map -----------------------------------------------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func tile(cell: Vector2i) -> Dictionary:
	return tiles[cell.y * width + cell.x]


func cells() -> Array:
	var out := []
	for y in height:
		for x in width:
			out.append(Vector2i(x, y))
	return out


func is_zone(cell: Vector2i) -> bool:
	return in_bounds(cell) and ZONES.has(tile(cell).type)


## Anything standing on the tile that the board draws as a building: a grown zone or a structure.
func is_building(cell: Vector2i) -> bool:
	var t := tile(cell)
	return (ZONES.has(t.type) and t.level > 0) or STRUCTURES.has(t.type)


## What a tool costs on this tile: a road over water is a bridge; anything on a hill
## costs hill_cost_factor times as much.
func cost_of(cell: Vector2i, tool_id: String) -> int:
	if tool_id == "road" and in_bounds(cell) and tile(cell).water:
		return int(rules.bridge_cost)
	var cost := int(tools.get(tool_id, {}).get("cost", 0))
	if in_bounds(cell) and tile(cell).hill:
		cost *= int(rules.hill_cost_factor)
	return cost


## Cells within a square radius of `cell` (not including it).
func around(cell: Vector2i, radius: int) -> Array:
	var out := []
	for y in range(maxi(0, cell.y - radius), mini(height, cell.y + radius + 1)):
		for x in range(maxi(0, cell.x - radius), mini(width, cell.x + radius + 1)):
			if x != cell.x or y != cell.y:
				out.append(Vector2i(x, y))
	return out


# --- what the player does ------------------------------------------------------------

## Everything a click does, in one place: a click on trouble fixes it whatever the tool
## (a fire, a broken power plant, a traffic jam), otherwise it uses the tool. Returns
## "fire", "repaired", "unjammed", "placed" or why nothing happened.
func click(cell: Vector2i, tool_id: String) -> String:
	if state == "playing" and in_bounds(cell):
		var trouble := tile(cell)
		if trouble.fire > 0.0:
			_put_out(cell)
			return "fire"
		if trouble.broken > 0.0:
			_repair(cell)
			return "repaired"
		if trouble.jam > 0.0:
			_unjam(cell, true)
			return "unjammed"
	var reason := can_place(cell, tool_id)
	if reason != "":
		return reason
	var t := tile(cell)
	if _stroke_pending:
		_stroke = []
		_stroke_at = elapsed
		_grown_since_stroke = []
		_enabled_checked_at = -1
		_stroke_pending = false
		_recording = true
	if _recording:
		_stroke.append({"cell": cell, "before": t.duplicate(), "refund": cost_of(cell, tool_id)})
	if tool_id == "bulldoze":
		if t.type == "road":
			_roads_dirty = true
		t.type = "water" if t.water else "grass"
	else:
		coins -= float(cost_of(cell, tool_id))
		t.type = tool_id
		if tool_id == "road":
			_roads_dirty = true
	t.level = 1 if STRUCTURES.has(t.type) else 0
	t.progress = 0.0
	t.fire = 0.0
	t.broken = 0.0
	t.jam = 0.0
	if _recording:
		_stroke[-1].after = t.duplicate()
	version += 1
	layout_version += 1
	events.append({"kind": "placed", "cell": cell, "tool": tool_id})
	return "placed"


## Starts a new stroke (a press, and any drag that follows): undo takes back a whole stroke.
func begin_stroke() -> void:
	_stroke_pending = true


## True when the last stroke can still be undone: within undo_seconds, and every tile it
## changed is just as it left it (nothing has grown, burned or been built over since).
func can_undo() -> bool:
	if state != "playing" or _stroke.is_empty() or elapsed - _stroke_at > float(rules.undo_seconds):
		return false
	for step: Dictionary in _stroke:
		var t := tile(step.cell)
		var after: Dictionary = step.after
		# (A lot quietly making progress toward stage 1 is fine: progress pays nothing.)
		if t.type != after.type or t.level != after.level or t.fire > 0.0 or t.broken > 0.0 or t.jam > 0.0:
			return false
	# The HUD asks every frame, and the check rebuilds caches: answer once per change.
	if _enabled_checked_at != version:
		_enabled_checked_at = version
		_enabled_answer = _stroke_enabled_growth()
	return not _enabled_answer


## True when something that grew since the stroke couldn't have grown without it (a road
## that joined it, a park that cleared its smoke, a plant that powered it). Undoing then
## would refund the stroke while keeping what it bought, so it's refused. Checked by
## putting the stroke's tiles back as they were and asking each grown lot again.
func _stroke_enabled_growth() -> bool:
	if _grown_since_stroke.is_empty():
		return false
	var now := {}
	for step: Dictionary in _stroke:
		var t := tile(step.cell)
		now[step.cell] = t.duplicate()
		for key: String in step.before:
			t[key] = step.before[key]
	_roads_dirty = true
	_cache_version = -1
	var enabled := false
	for c: Vector2i in _grown_since_stroke:
		var grown := tile(c)
		if not is_zone(c) or grown.level <= 0:
			continue
		grown.level -= 1   # ask: could it have taken that last step without the stroke?
		enabled = missing(c) != ""
		grown.level += 1
		if enabled:
			break
	for cell: Vector2i in now:
		var t := tile(cell)
		for key: String in now[cell]:
			t[key] = now[cell][key]
	_roads_dirty = true
	_cache_version = -1
	return enabled


## Takes back the last stroke: every tile as it was, every coin refunded. Undoing never
## pays points, and a stroke can only be undone untouched, so it can't be used to farm.
func undo() -> bool:
	if not can_undo():
		return false
	for i in range(_stroke.size() - 1, -1, -1):
		var step: Dictionary = _stroke[i]
		var t := tile(step.cell)
		for key: String in step.before:
			t[key] = step.before[key]
		coins += float(step.refund)
	_stroke = []
	_recording = false   # the rest of a drag after an undo isn't part of anything
	_roads_dirty = true
	version += 1
	layout_version += 1
	events.append({"kind": "undone"})
	return true


## "" when the tool can be used on the cell, else a short reason a player can read.
func can_place(cell: Vector2i, tool_id: String) -> String:
	if state != "playing":
		return "The level is over"
	if not in_bounds(cell):
		return "Off the map"
	if not level.tools.has(tool_id) or not tools.has(tool_id):
		return "Not in this level"
	var type: String = tile(cell).type
	if tool_id == "bulldoze":
		if type == "highway":
			return "The highway stays"
		return "Nothing to clear" if type in ["grass", "water"] else ""
	if type == "water" and tool_id != "road":
		return "Can't build on water"
	if type != "grass" and type != "water":
		return "Already built"
	if coins < float(cost_of(cell, tool_id)):
		return "Not enough coins"
	return ""


## What a click would do, without doing it: {"ok", "reason", "cost", "helps", "hurts",
## "ready"}. helps/hurts count lots whose next stage it unblocks or blocks. A new lot is
## judged as it will be once it opens (stage 1), since that's when shops serve, smoke
## spreads and people count; ready says whether it would start growing straight away.
## A road or bulldoze can change which lots reach the highway anywhere, so it checks
## the whole map.
func preview(cell: Vector2i, tool_id: String) -> Dictionary:
	var result := {"ok": false, "reason": can_place(cell, tool_id), "cost": cost_of(cell, tool_id), "helps": 0, "hurts": 0, "ready": false}
	if result.reason != "":
		return result
	result.ok = true
	var zone := ZONES.has(tool_id)
	var reach := maxi(int(rules.worker_radius), int(rules.power_radius))
	var affected: Array = (around(cell, reach) if zone or STRUCTURES.has(tool_id) else cells()).filter(func(c: Vector2i) -> bool: return c != cell and is_zone(c))
	var before := {}
	for c: Vector2i in affected:
		before[c] = missing(c)
	var t := tile(cell)
	var saved: Dictionary = t.duplicate()
	t.type = ("water" if t.water else "grass") if tool_id == "bulldoze" else tool_id
	t.level = 1 if STRUCTURES.has(tool_id) else 0
	_roads_dirty = true
	_cache_version = -1
	if zone:
		result.ready = missing(cell) == ""
		t.level = 1
		_cache_version = -1
	for c: Vector2i in affected:
		var now := missing(c)
		if before[c] != "" and now == "":
			result.helps += 1
		elif (before[c] == "" and now != "") or (now == "smoke" and before[c] != "smoke"):
			# Smoke reaching a home blocks it, whatever it was waiting for before.
			result.hurts += 1
	# Restore the same Dictionary (not a copy), so anyone holding tile(cell) sees it unchanged.
	for key: String in saved:
		t[key] = saved[key]
	_roads_dirty = true
	_cache_version = -1
	return result


# --- growth rules --------------------------------------------------------------------

## What stops a lot reaching its next stage: "" when nothing does (or it's fully grown),
## else "road", "shop", "smoke", "jobs", "people" or "workers".
func missing(cell: Vector2i) -> String:
	if not is_zone(cell):
		return ""
	_refresh_cache()
	if not _need.has(cell):
		_need[cell] = _work_out_need(cell)
	return _need[cell]


func _work_out_need(cell: Vector2i) -> String:
	var t := tile(cell)
	if t.level >= MAX_LEVEL:
		return ""
	if not has_road(cell):
		return "road"
	if level.get("power", false) and not powered(cell):
		return "power"
	if _jammed.has(cell):
		return "traffic"
	var next: int = t.level + 1
	match t.type:
		"home":
			if next >= 2 and smoky_near(cell) and not by_park(cell):
				return "smoke"
			if next >= 2 and not _has_near(cell, int(rules.shop_radius), "shop", 1):
				return "shop"
			if next >= 3 and not (_has_near(cell, int(rules.jobs_radius), "factory", 1) or _has_near(cell, int(rules.jobs_radius), "shop", 2)):
				return "jobs"
		"shop":
			if people_near(cell, int(rules.shop_radius)) < int(rules.shop_customers[next]):
				return "people"
		"factory":
			if people_near(cell, int(rules.worker_radius)) < int(rules.factory_workers[next]):
				return "workers"
	return ""


## True when a power plant joined to the highway by road is within power_radius.
func powered(cell: Vector2i) -> bool:
	_refresh_cache()
	return _powered.has(cell)


## True when a working factory or a power plant is within smog_radius.
func smoky_near(cell: Vector2i) -> bool:
	_refresh_cache()
	return _smoky.has(cell)


## True when a park touches the cell (sides or corners): its trees clear the smoke.
func by_park(cell: Vector2i) -> bool:
	_refresh_cache()
	return _parked.has(cell)


## Rebuilds the reach maps (and forgets cached needs) when the city has changed.
func _refresh_cache() -> void:
	if _cache_version == version and not _roads_dirty:
		return
	if _roads_dirty:
		_find_connected_roads()
	_cache_version = version
	_need = {}
	_powered = {}
	_smoky = {}
	_parked = {}
	_jammed = {}
	for c: Vector2i in cells():
		var t := tile(c)
		if t.jam > 0.0:
			for other: Vector2i in around(c, int(rules.jam_radius)):
				_jammed[other] = true
		if t.type == "power" and t.broken <= 0.0 and has_road(c):
			for other: Vector2i in around(c, int(rules.power_radius)):
				_powered[other] = true
		if (t.type == "factory" and t.level >= 1) or t.type == "power":
			for other: Vector2i in around(c, int(rules.smog_radius)):
				_smoky[other] = true
		if t.type == "park":
			for other: Vector2i in around(c, int(rules.park_radius)):
				_parked[other] = true


## True when a road next to the cell connects (through roads) to a highway tile.
func has_road(cell: Vector2i) -> bool:
	if _roads_dirty:
		_find_connected_roads()
	for d: Vector2i in NEIGHBOURS:
		if _connected.has(cell + d):
			return true
	return false


## Endless mode: the population that earns the next bonus minute.
func next_milestone() -> int:
	return int(_next_milestone) if _next_milestone < INF else 0


## True for a road or highway tile that's joined to a highway (the board tints the rest).
func road_connected(cell: Vector2i) -> bool:
	if _roads_dirty:
		_find_connected_roads()
	return _connected.has(cell)


func people_near(cell: Vector2i, radius: int) -> int:
	var total := 0
	for c: Vector2i in around(cell, radius):
		var t := tile(c)
		if t.type == "home":
			total += int(zones.home.population[t.level])
	return total


func population() -> int:
	var total := 0
	for t: Dictionary in tiles:
		if t.type == "home":
			total += int(zones.home.population[t.level])
	return total


## Coins per second from every standing, unburning building (fractions add up), plus the
## level's grant: power levels give a few coins a second so a city that spent everything
## before building power can always recover.
func income_per_second() -> float:
	var total := float(level.get("grant", 0))
	for t: Dictionary in tiles:
		if ZONES.has(t.type) and t.fire <= 0.0:
			total += float(zones[t.type].income[t.level])
	return total


func _has_near(cell: Vector2i, radius: int, type: String, min_level: int) -> bool:
	for c: Vector2i in around(cell, radius):
		var t := tile(c)
		if t.type == type and t.level >= min_level:
			return true
	return false


func _find_connected_roads() -> void:
	_connected = {}
	var queue := []
	for c: Vector2i in cells():
		if tile(c).type == "highway":
			_connected[c] = true
			queue.append(c)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in NEIGHBOURS:
			var n: Vector2i = c + d
			if in_bounds(n) and not _connected.has(n) and tile(n).type == "road":
				_connected[n] = true
				queue.append(n)
	_roads_dirty = false


# --- the clock ------------------------------------------------------------------------

func update(delta: float) -> void:
	if state != "playing":
		return
	time_left = maxf(0.0, time_left - delta)
	elapsed += delta
	coins += income_per_second() * delta
	_since_growth += delta
	if _since_growth > float(rules.combo_window) and chain > 0:
		chain = 0
		multiplier = 1
		events.append({"kind": "combo_lost"})
	_tick += delta
	while _tick >= TICK:
		_tick -= TICK
		_step(TICK)
	# Endless: every milestone of people buys more time.
	while population() >= _next_milestone and float(level.milestone) > 0.0:
		time_left += float(level.extra_time)
		events.append({"kind": "milestone", "population": int(_next_milestone), "extra": int(level.extra_time)})
		_next_milestone += float(level.milestone)
	if not level.get("endless", false) and population() >= int(level.target):
		state = "won"
		time_bonus = int(ceil(time_left)) * int(rules.time_bonus_per_second)
		score += time_bonus
		events.append({"kind": "won", "bonus": time_bonus})
	elif time_left <= 0.0:
		state = "ended" if level.get("endless", false) else "lost"
		events.append({"kind": state})


func _step(dt: float) -> void:
	var growth := dt / float(rules.growth_seconds)
	var grown := []
	# Trouble timers first, so the growth pass below sees one picture of the town.
	for c: Vector2i in cells():
		var t := tile(c)
		if t.jam > 0.0:
			t.jam -= dt
			if t.jam <= 0.0:
				_unjam(c, false)
		if t.broken > 0.0:
			t.broken += dt
	for c: Vector2i in cells():
		var t := tile(c)
		if not ZONES.has(t.type):
			continue
		if t.fire > 0.0:
			t.fire -= dt
			if t.fire <= 0.0:
				_burn_down(c)
			continue
		if t.level >= MAX_LEVEL:
			continue
		if missing(c) == "":
			t.progress += growth
			if t.progress >= 1.0:
				grown.append(c)
		else:
			t.progress = maxf(0.0, t.progress - growth * 0.5)
	# Growth is decided from one picture of the town and applied after, so a tick costs
	# one cache rebuild, not one per building that grows.
	for c: Vector2i in grown:
		_grow(c)
	if elapsed >= _next_fire:
		# A fire that finds nothing to burn waits a second for a building to grow.
		_next_fire = elapsed + (_gap(level.fires.every) if _start_fire() else 1.0)
	if elapsed >= _next_blackout:
		_next_blackout = elapsed + (_gap(level.blackouts.every) if _start_blackout() else 1.0)
	if elapsed >= _next_jam:
		_next_jam = elapsed + (_gap(level.jams.every) if _start_jam() else 1.0)


## The wait until the next trouble: in endless mode it shrinks the longer the town lasts,
## down to min_gap_factor of the start over escalate_seconds.
func _gap(every: Variant) -> float:
	if not level.get("endless", false):
		return float(every)
	return float(every) * clampf(1.0 - elapsed / float(level.escalate_seconds), float(level.min_gap_factor), 1.0)


func _grow(cell: Vector2i) -> void:
	var t := tile(cell)
	t.level += 1
	if not _stroke.is_empty():
		_grown_since_stroke.append(cell)
	t.progress = 0.0
	version += 1
	if t.level <= int(t.scored):
		# Regrowth after a fire or a rebuild: the town is back, but it isn't new.
		events.append({"kind": "grew", "cell": cell, "points": 0, "multiplier": multiplier, "level": t.level})
		return
	t.scored = t.level
	chain = chain + 1 if _since_growth <= float(rules.combo_window) else 1
	_since_growth = 0.0
	multiplier = mini(int(rules.combo_max), 1 + floori((chain - 1) / float(rules.combo_step)))
	var points: int = int(zones[t.type].points[t.level]) * multiplier
	if t.hill:
		points *= int(rules.hill_points_factor)
	score += points
	events.append({"kind": "grew", "cell": cell, "points": points, "multiplier": multiplier, "level": t.level})


## Sets a random grown building alight; false when there's nothing to burn yet.
func _start_fire() -> bool:
	var candidates := cells().filter(func(c: Vector2i) -> bool: return is_zone(c) and tile(c).level >= 1 and tile(c).fire <= 0.0)
	if candidates.is_empty():
		return false
	var cell: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
	tile(cell).fire = float(level.fires.burn)
	version += 1
	events.append({"kind": "fire", "cell": cell})
	return true


## Breaks a random working power plant; false when there's none yet.
func _start_blackout() -> bool:
	var candidates := cells().filter(func(c: Vector2i) -> bool: return tile(c).type == "power" and tile(c).broken <= 0.0)
	if candidates.is_empty():
		return false
	var cell: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
	tile(cell).broken = 0.001
	version += 1
	events.append({"kind": "blackout", "cell": cell})
	return true


func _repair(cell: Vector2i) -> void:
	tile(cell).broken = 0.0
	# A repair earns a full gap before the next blackout: without this, a plant left broken
	# (blackouts retry every second while there's nothing to break) re-broke a second later.
	if level.get("blackouts") is Dictionary:
		_next_blackout = maxf(_next_blackout, elapsed + _gap(level.blackouts.every))
	var points := int(rules.fix_points)
	score += points
	version += 1
	events.append({"kind": "repaired", "cell": cell, "points": points})


## Jams a random road beside a grown building (not the highway); false when there's none.
func _start_jam() -> bool:
	var candidates := cells().filter(func(c: Vector2i) -> bool:
		if tile(c).type != "road" or tile(c).jam > 0.0:
			return false
		for d: Vector2i in NEIGHBOURS:
			if is_zone(c + d) and tile(c + d).level >= 1:
				return true
		return false)
	if candidates.is_empty():
		return false
	var cell: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
	tile(cell).jam = float(level.jams.last)
	version += 1
	events.append({"kind": "jam", "cell": cell})
	return true


## Clears a jam: by a click (it scores), or on its own when its time is up (it doesn't).
func _unjam(cell: Vector2i, clicked: bool) -> void:
	tile(cell).jam = 0.0
	version += 1
	if clicked:
		var points := int(rules.jam_points)
		score += points
		events.append({"kind": "unjammed", "cell": cell, "points": points})
	else:
		events.append({"kind": "jam_cleared", "cell": cell})


func _put_out(cell: Vector2i) -> void:
	tile(cell).fire = 0.0
	var points := int(rules.fire_points)
	score += points
	version += 1
	events.append({"kind": "fire_out", "cell": cell, "points": points})


func _burn_down(cell: Vector2i) -> void:
	var t := tile(cell)
	t.fire = 0.0
	t.level = 0
	t.progress = 0.0
	version += 1
	events.append({"kind": "burned", "cell": cell})


# --- results -------------------------------------------------------------------------

## 0 until the level is won; then 1, 2 or 3 by the level's score thresholds.
func stars() -> int:
	if state != "won":
		return 0
	var thresholds: Array = level.stars
	if score >= int(thresholds[1]):
		return 3
	if score >= int(thresholds[0]):
		return 2
	return 1
