extends RefCounted
## One battle: the map, the two sides' units, buildings and scrap, whose turn it is, and
## every rule (stack/03: rules in one place, with tests). The board and the HUD only read
## this and call its actions; the AI (ai.gd) plays through the same calls.
##
## Sides: 0 is the player (teal), 1 the enemy (red). A turn is one side's; a round is
## both. Each unit moves once, then acts once (attack, capture or wait); a move can be
## taken back until the unit acts. Combat is deterministic: forecast() says exactly what
## attack() will do.
##
## Every change appends to `events` (the game turns them into animations and sounds) and
## bumps `version` (so cached plans know to refresh).

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## 2: commanders, ranks, mission, buildable, starting_scrap and guarded (0.4). A save
## without them (version 1) still loads.
const SAVE_VERSION := 2
const MAX_RANK := 3

var rules := {}
var map := {}
var width := 0
var height := 0
var tiles: Array[String] = []
var heights: Array = []          # heights[y][x], 0-3
## {cell: Vector2i, kind: "hq"|"factory"|"yard", owner: -1|0|1, capture: points left, capturer: unit id or -1}
var buildings: Array = []
## {id, type, side, cell: Vector2i, hp: int, moved: bool, done: bool, from: Vector2i}
var units: Array = []
var scrap := [0, 0]
## The commander id of each side ("vell", "grist"): their ability and its charge.
var commanders := ["", ""]
## Each side's commander's rank (1-3): a stronger ability that charges sooner.
var ranks := [1, 1]
## The campaign mission this battle is ("" in a skirmish).
var mission := ""
## A skirmish's settings ({} otherwise): {"seed", "size", "style", "difficulty"}
## (docs/skirmish.md). Kept in the save, so Continue remakes the same map from them.
var skirmish := {}
## map_digest() of the map this battle is on.
var ground := 0
## The unit types this battle's factories build (the map's, else the rules').
var buildable_types: Array = []
## The scrap each side began with (the map's, else the rules').
var starting_scrap := [0, 0]
var power := [0, 0]
## The side's lasting ability (Overclock, Bulwark) is on for this turn.
var boosted := [false, false]
## The side's units are behind Bulwark: they take less damage until its next turn starts.
var guarded := [false, false]
var side := 0
var round_number := 1
var state := "playing"           # "playing" | "over"
var winner := -1
var reason := ""                 # why the battle ended: "commander", "hq", "routed"
## Units each side has lost.
var lost := [0, 0]
var next_id := 1
var events: Array = []
var version := 0

var _unit_info := {}
## The capture the last move walked away from, so undo_move() can put it back.
var _left := {}


## Sets up a new battle on a map. `options` (all optional): `commanders` [player id, enemy
## id] (else the map's), `ranks` [player, enemy] (1-3, else [1, 1]), `mission` (the
## campaign mission's id, kept in the save), `skirmish` (a skirmish's settings, kept in
## the save).
func setup(map_data: Dictionary, rules_data: Dictionary, options := {}) -> void:
	rules = rules_data
	map = map_data
	_index_units()
	tiles.clear()
	for row: String in map.tiles:
		tiles.append(row)
	height = tiles.size()
	width = tiles[0].length()
	heights = []
	for row: String in map.heights:
		var levels := []
		for ch in row:
			levels.append(int(ch))
		heights.append(levels)
	buildings = []
	for b: Dictionary in map.buildings:
		var cell := Vector2i(int(b.cell[0]), int(b.cell[1]))
		buildings.append({"cell": cell, "kind": str(terrain(cell).get("building", "")), "owner": int(b.owner), "capture": int(rules.capture_points), "capturer": -1})
	units = []
	next_id = 1
	for u: Dictionary in map.units:
		_add_unit(str(u.type), int(u.side), Vector2i(int(u.cell[0]), int(u.cell[1])))
	commanders = [str(map.commanders[0]), str(map.commanders[1])]
	var chosen: Variant = options.get("commanders", null)
	if chosen is Array and chosen.size() >= 2:
		for owner in 2:
			if rules.commanders.has(str(chosen[owner])):
				commanders[owner] = str(chosen[owner])
	ranks = [1, 1]
	var given_ranks: Variant = options.get("ranks", null)
	if given_ranks is Array and given_ranks.size() >= 2:
		ranks = [clampi(int(given_ranks[0]), 1, MAX_RANK), clampi(int(given_ranks[1]), 1, MAX_RANK)]
	mission = str(options.get("mission", ""))
	var given_skirmish: Variant = options.get("skirmish", null)
	skirmish = given_skirmish.duplicate(true) if given_skirmish is Dictionary else {}
	# A fingerprint of the ground, so a save can tell if a later generator would make a
	# different map from the same seed.
	ground = map_digest(map)
	buildable_types = _known_types(map.get("buildable", rules.buildable))
	var start: Variant = map.get("starting_scrap", null)
	if start is Array and start.size() >= 2:
		starting_scrap = [int(start[0]), int(start[1])]
	else:
		starting_scrap = [int(rules.starting_scrap), int(rules.starting_scrap)]
	scrap = starting_scrap.duplicate()
	power = [0, 0]
	boosted = [false, false]
	guarded = [false, false]
	side = 0
	round_number = 1
	state = "playing"
	winner = -1
	reason = ""
	lost = [0, 0]
	events = []
	_start_turn()


func _index_units() -> void:
	_unit_info = {}
	for u: Dictionary in rules.units:
		_unit_info[str(u.id)] = u


## The unit types in `list` that the rules know, in order.
func _known_types(list: Variant) -> Array:
	var out := []
	if list is Array:
		for type: Variant in list:
			if _unit_info.has(str(type)) and not out.has(str(type)):
				out.append(str(type))
	return out


## The unit types this battle's factories may build.
func buildable() -> Array:
	return buildable_types


func _add_unit(type: String, owner: int, cell: Vector2i) -> int:
	units.append({"id": next_id, "type": type, "side": owner, "cell": cell, "hp": int(rules.hp), "moved": false, "done": false, "from": cell})
	next_id += 1
	return units.size() - 1


# --- the map -----------------------------------------------------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func tile(cell: Vector2i) -> String:
	return tiles[cell.y][cell.x]


func terrain(cell: Vector2i) -> Dictionary:
	return rules.terrain[tile(cell)]


func level(cell: Vector2i) -> int:
	return int(heights[cell.y][cell.x])


func building_at(cell: Vector2i) -> int:
	for i in buildings.size():
		if buildings[i].cell == cell:
			return i
	return -1


func unit_at(cell: Vector2i) -> int:
	for i in units.size():
		if units[i].cell == cell:
			return i
	return -1


func unit_by_id(id: int) -> int:
	for i in units.size():
		if int(units[i].id) == id:
			return i
	return -1


func info(type: String) -> Dictionary:
	return _unit_info[type]


func unit_info(index: int) -> Dictionary:
	return _unit_info[str(units[index].type)]


func unit_name(index: int) -> String:
	var u: Dictionary = units[index]
	if bool(unit_info(index).get("commander", false)):
		return str(rules.commanders[commanders[int(u.side)]].name)
	return str(unit_info(index).name)


## Where a side's commander is (its unit index), or -1.
func commander_of(owner: int) -> int:
	for i in units.size():
		if int(units[i].side) == owner and bool(unit_info(i).get("commander", false)):
			return i
	return -1


# --- moving ------------------------------------------------------------------------------

## What it costs `type` to step from one cell to the next (0: it can't).
func step_cost(type: String, from: Vector2i, to: Vector2i) -> int:
	var cost := int(terrain(to).cost.get(str(info(type)["class"]), 0))
	if cost <= 0:
		return 0
	if is_air_type(type):
		return cost   # flying: height and cliffs don't matter
	var climb := level(to) - level(from)
	if absi(climb) > 1:
		return 0   # a cliff
	return cost + maxi(climb, 0)


## The unit's move points this turn (more while its side's Overclock is on).
func move_points(index: int) -> int:
	var u: Dictionary = units[index]
	var points := int(unit_info(index).move)
	var owner := int(u.side)
	if boosted[owner] and ability_id(owner) == "overclock":
		points += roundi(ability_amount(owner))
	return points


## Every cell the unit could move to now: {cell: [cost, previous cell]}. It passes its own
## side's units but not the enemy's, and can't stop on another unit.
func reach(index: int) -> Dictionary:
	var best := _search(index)
	for cell: Vector2i in best.keys():
		var other := unit_at(cell)
		if other >= 0 and other != index:
			best.erase(cell)
	return best


## Every cell the unit could pass through, with the cheapest way there.
func _search(index: int) -> Dictionary:
	var u: Dictionary = units[index]
	var start: Vector2i = u.cell
	var best := {start: [0, start]}
	var frontier := [start]
	var points := move_points(index)
	var type := str(u.type)
	while not frontier.is_empty():
		# The cheapest open cell next (maps are small: a scan beats a heap here).
		var pick := 0
		for i in range(1, frontier.size()):
			if best[frontier[i]][0] < best[frontier[pick]][0]:
				pick = i
		var cell: Vector2i = frontier[pick]
		frontier.remove_at(pick)
		for d: Vector2i in DIRS:
			var next := cell + d
			if not in_bounds(next):
				continue
			var cost := step_cost(type, cell, next)
			if cost <= 0:
				continue
			var total: int = best[cell][0] + cost
			if total > points:
				continue
			var other := unit_at(next)
			if other >= 0 and int(units[other].side) != int(u.side):
				continue
			if best.has(next) and best[next][0] <= total:
				continue
			best[next] = [total, cell]
			if not frontier.has(next):
				frontier.append(next)
	return best


## The path from the unit to `cell` (both ends included), or [] if it can't get there.
func path_to(index: int, cell: Vector2i) -> Array:
	var r := _search(index)
	if not r.has(cell) or (unit_at(cell) >= 0 and unit_at(cell) != index):
		return []
	var path := [cell]
	while path[0] != units[index].cell:
		path.push_front(r[path[0]][1])
	return path


## True when it's this unit's side's turn and it hasn't moved or acted yet.
func can_move(index: int) -> bool:
	if state != "playing" or index < 0 or index >= units.size():
		return false
	var u: Dictionary = units[index]
	return int(u.side) == side and not u.moved and not u.done


## Moves a unit (it may stay where it is). "moved" or why not.
func move_unit(index: int, cell: Vector2i) -> String:
	if not can_move(index):
		return "That unit can't move now"
	var path := path_to(index, cell)
	if path.is_empty():
		return "Out of reach"
	var u: Dictionary = units[index]
	u.from = u.cell
	# What leaving would undo: a capture under way here (an undo puts it back).
	var b := building_at(u.cell)
	_left = {}
	if b >= 0 and int(buildings[b].capturer) == int(u.id):
		_left = {"unit": int(u.id), "building": b, "capture": int(buildings[b].capture)}
	if cell != u.cell:
		_leave(index)
	u.cell = cell
	u.moved = true
	events.append({"kind": "move", "unit": int(u.id), "path": path})
	_changed()
	return "moved"


## Takes back a move (before the unit acts). "undone" or why not.
func undo_move(index: int) -> String:
	if state != "playing" or index < 0 or index >= units.size():
		return "Nothing to take back"
	var u: Dictionary = units[index]
	if not u.moved or u.done or int(u.side) != side:
		return "Nothing to take back"
	var back: Vector2i = u.from
	if back != u.cell and unit_at(back) >= 0:
		return "Something is in the way"
	events.append({"kind": "undo", "unit": int(u.id), "from": u.cell, "to": back})
	u.cell = back
	u.moved = false
	if int(_left.get("unit", -1)) == int(u.id):
		buildings[int(_left.building)].capture = int(_left.capture)
		buildings[int(_left.building)].capturer = int(u.id)
	_left = {}
	_changed()
	return "undone"


## A unit leaving its cell stops capturing the building there.
func _leave(index: int) -> void:
	var b := building_at(units[index].cell)
	if b >= 0 and int(buildings[b].capturer) == int(units[index].id):
		buildings[b].capture = int(rules.capture_points)
		buildings[b].capturer = -1


# --- fighting ----------------------------------------------------------------------------

func is_ranged(index: int) -> bool:
	return bool(unit_info(index).get("ranged", false))


func is_air_type(type: String) -> bool:
	return str(info(type)["class"]) == "air"


func is_air(index: int) -> bool:
	return is_air_type(str(units[index].type))


## Whether a unit of type `attacker` can attack one of type `defender` at all.
func can_hit(attacker: String, defender: String) -> bool:
	return float(rules.damage[attacker][defender]) > 0.0


## The defence `defender` (an index) gets at `at` against an attacker at `from`: its
## ground's and height's, or none in the air.
func cover(defender: int, at: Vector2i, from: Vector2i) -> float:
	return 0.0 if is_air(defender) else defence(at, from)


## The defence a unit at `cell` gets against an attacker at `from`: its ground's, plus
## height above the attacker; capped.
func defence(cell: Vector2i, from: Vector2i) -> float:
	var value := float(terrain(cell).defence)
	value += float(rules.height_defence) * clampi(level(cell) - level(from), 0, 2)
	return minf(value, float(rules.max_defence))


## The range of `index` attacking from `from` at `to`: [min, max]. A ranged unit higher
## than its target reaches one tile further.
func attack_range(index: int, from: Vector2i, to: Vector2i) -> Array:
	var r: Array = unit_info(index).range
	var far := int(r[1])
	if is_ranged(index) and level(from) > level(to):
		far += 1
	return [int(r[0]), far]


func in_range(index: int, from: Vector2i, to: Vector2i) -> bool:
	var r := attack_range(index, from, to)
	var d := absi(from.x - to.x) + absi(from.y - to.y)
	return d >= int(r[0]) and d <= int(r[1])


## Hit points `attacker` (at `hp`, standing at `from`) takes off `defender` at `at`
## (less behind its side's Bulwark).
func damage(attacker: int, hp: int, from: Vector2i, defender: int, at: Vector2i) -> int:
	return mini(_damage_at(attacker, hp, from, defender, at), int(units[defender].hp))


## The share of damage a side's units are spared now (Bulwark), 0 without it.
func guard(owner: int) -> float:
	return ability_amount(owner) if guarded[owner] else 0.0


## Enemy units `index` could attack if it stood at `from` (a ranged unit only from where it
## started the turn).
func targets_from(index: int, from: Vector2i) -> Array:
	var out := []
	var u: Dictionary = units[index]
	# A ranged unit fires only from where it began the turn (staying put isn't moving).
	if is_ranged(index) and from != (u.from if u.moved else u.cell):
		return out
	for i in units.size():
		if int(units[i].side) != int(u.side) and can_hit(str(u.type), str(units[i].type)) and in_range(index, from, units[i].cell):
			out.append(i)
	return out


## Exactly what attack() would do: {damage, target_hp, counter, attacker_hp, defence,
## counter_defence, height, kills, dies, guard, counter_guard} (guard: the share Bulwark
## spares the target; counter_guard: the attacker, from the counter). `from` is where the attacker fires from.
func forecast(index: int, target: int, from: Vector2i) -> Dictionary:
	var a: Dictionary = units[index]
	var t: Dictionary = units[target]
	var dealt := damage(index, int(a.hp), from, target, t.cell)
	var left := int(t.hp) - dealt
	var counter := 0
	# A survivor hits back if it can reach the attacker; ranged units never trade blows.
	if left > 0 and not is_ranged(index) and not is_ranged(target) and can_hit(str(t.type), str(a.type)) and in_range(target, t.cell, from):
		counter = mini(_damage_at(target, left, t.cell, index, from), int(a.hp))
	return {
		"damage": dealt, "target_hp": left, "counter": counter, "attacker_hp": int(a.hp) - counter,
		"defence": cover(target, t.cell, from), "counter_defence": cover(index, from, t.cell),
		"height": level(t.cell) - level(from), "kills": left <= 0, "dies": int(a.hp) - counter <= 0,
		"guard": guard(int(t.side)), "counter_guard": guard(int(a.side)),
	}


func _damage_at(attacker: int, hp: int, from: Vector2i, defender: int, at: Vector2i) -> int:
	var base := float(rules.damage[str(units[attacker].type)][str(units[defender].type)])
	var raw := base * float(hp) / float(rules.hp) * (1.0 - cover(defender, at, from))
	raw *= 1.0 - guard(int(units[defender].side))
	return floori(raw + 0.5)


## Attacks from where the unit stands (after its move). "attacked" or why not.
func attack(index: int, target: int) -> String:
	if state != "playing" or index < 0 or index >= units.size() or target < 0 or target >= units.size():
		return "No target"
	var a: Dictionary = units[index]
	if int(a.side) != side or a.done:
		return "That unit has already acted"
	if not targets_from(index, a.cell).has(target):
		return "Out of range"
	var f := forecast(index, target, a.cell)
	var t: Dictionary = units[target]
	t.hp = int(f.target_hp)
	a.hp = int(f.attacker_hp)
	a.moved = true
	a.done = true
	_charge(int(a.side), int(f.damage) + int(f.counter))
	_charge(int(t.side), int(f.damage) + int(f.counter))
	events.append({"kind": "attack", "unit": int(a.id), "target": int(t.id), "damage": int(f.damage), "counter": int(f.counter), "at": a.cell, "to": t.cell})
	var target_id := int(t.id)
	var attacker_id := int(a.id)
	if int(t.hp) <= 0:
		_destroy(unit_by_id(target_id))
	if int(a.hp) <= 0:
		_destroy(unit_by_id(attacker_id))
	_check_end()
	_changed()
	return "attacked"


func _destroy(index: int) -> void:
	var u: Dictionary = units[index]
	_leave(index)
	lost[int(u.side)] += 1
	events.append({"kind": "destroyed", "unit": int(u.id), "type": str(u.type), "side": int(u.side), "cell": u.cell})
	units.remove_at(index)


## Fills a side's ability meter (only a side whose commander has an ability).
func _charge(owner: int, amount: int) -> void:
	var need := charge_needed(owner)
	if need > 0:
		power[owner] = mini(power[owner] + amount, need)


# --- capturing, waiting, building ----------------------------------------------------------

func can_capture(index: int) -> bool:
	if state != "playing" or index < 0 or index >= units.size():
		return false
	var u: Dictionary = units[index]
	if int(u.side) != side or u.done or not bool(unit_info(index).get("captures", false)):
		return false
	var b := building_at(u.cell)
	return b >= 0 and int(buildings[b].owner) != int(u.side)


## Works on taking the building the unit stands on: as many points as its hit points.
## "captured", "capturing" or why not.
func capture(index: int) -> String:
	if not can_capture(index):
		return "Nothing to capture here"
	var u: Dictionary = units[index]
	var b: Dictionary = buildings[building_at(u.cell)]
	if int(b.capturer) != int(u.id):
		b.capture = int(rules.capture_points)
		b.capturer = int(u.id)
	b.capture = int(b.capture) - int(u.hp)
	u.moved = true
	u.done = true
	if int(b.capture) <= 0:
		var was := int(b.owner)
		b.owner = int(u.side)
		b.capture = int(rules.capture_points)
		b.capturer = -1
		events.append({"kind": "captured", "unit": int(u.id), "cell": b.cell, "building": str(b.kind), "from": was})
		_check_end()
		_changed()
		return "captured"
	events.append({"kind": "capturing", "unit": int(u.id), "cell": b.cell, "left": int(b.capture)})
	_changed()
	return "capturing"


## Ends the unit's turn where it stands.
func wait(index: int) -> String:
	if state != "playing" or index < 0 or index >= units.size():
		return "No unit"
	var u: Dictionary = units[index]
	if int(u.side) != side or u.done:
		return "That unit has already acted"
	u.moved = true
	u.done = true
	_changed()
	return "waited"


## True when the side whose turn it is can build at this building now.
func can_build_at(b: int) -> bool:
	return state == "playing" and b >= 0 and b < buildings.size() and str(buildings[b].kind) == "factory" \
		and int(buildings[b].owner) == side and unit_at(buildings[b].cell) < 0


## Builds a unit at one of the side's factories; it can act next turn. "built" or why not.
func build(b: int, type: String) -> String:
	if not can_build_at(b):
		return "You can't build there now"
	if not buildable().has(type):
		return "Unknown unit"
	var cost := int(info(type).cost)
	if scrap[side] < cost:
		return "Not enough scrap"
	scrap[side] -= cost
	var i := _add_unit(type, side, buildings[b].cell)
	units[i].moved = true
	units[i].done = true
	events.append({"kind": "built", "unit": int(units[i].id), "type": type, "cell": buildings[b].cell})
	_changed()
	return "built"


# --- the commander's ability ----------------------------------------------------------------

## The side's commander as the rules give it, with `charge` scaled for its rank and `rank`
## added: {name, ability, ability_name, charge, amount, per_rank, about, rank, ...}.
func ability(owner: int) -> Dictionary:
	var c: Dictionary = rules.commanders.get(commanders[owner], {}).duplicate()
	c["rank"] = ranks[owner]
	c["charge"] = charge_needed(owner)
	return c


## The side's ability's effect id ("overclock", "patchwork", "barrage", "bulwark"), or "".
func ability_id(owner: int) -> String:
	return str(rules.commanders.get(commanders[owner], {}).get("ability", ""))


## Meter points the side's ability needs at its commander's rank: 15% less for each rank
## above 1, rounded (0: no ability).
func charge_needed(owner: int) -> int:
	var base := int(rules.commanders.get(commanders[owner], {}).get("charge", 0))
	if base <= 0:
		return 0
	return maxi(1, roundi(float(base) * (1.0 - 0.15 * float(ranks[owner] - 1))))


## The ability's strength at the commander's rank: move points (Overclock), hit points
## mended (Patchwork), damage (Barrage) or the share of damage stopped (Bulwark).
func ability_amount(owner: int) -> float:
	var c: Dictionary = rules.commanders.get(commanders[owner], {})
	return float(c.get("amount", 0)) + float(c.get("per_rank", 0)) * float(ranks[owner] - 1)


func ability_ready(owner: int) -> bool:
	var need := charge_needed(owner)
	return state == "playing" and owner == side and need > 0 and ability_id(owner) != "" \
		and power[owner] >= need and not boosted[owner] and commander_of(owner) >= 0


## Enemy units a Barrage from the side's commander would hit now (indices): within its
## radius, and above 1 hit point.
func barrage_targets(owner: int) -> Array:
	var out := []
	var c := commander_of(owner)
	if c < 0:
		return out
	var radius := int(rules.commanders.get(commanders[owner], {}).get("radius", 3))
	var at: Vector2i = units[c].cell
	for i in units.size():
		var u: Dictionary = units[i]
		if int(u.side) != owner and int(u.hp) > 1 and absi(u.cell.x - at.x) + absi(u.cell.y - at.y) <= radius:
			out.append(i)
	return out


## What a Barrage would take off unit `index` (never leaving it below 1 hit point, and less
## behind Bulwark).
func barrage_damage(owner: int, index: int) -> int:
	var raw := ability_amount(owner) * (1.0 - guard(int(units[index].side)))
	return clampi(floori(raw + 0.5), 0, int(units[index].hp) - 1)


## Uses the side's ability: Overclock (units that haven't moved get more move points this
## turn), Patchwork (every unit mends now), Barrage (enemies near the commander are hit,
## never destroyed) or Bulwark (its units take less damage until its next turn starts).
## "used" or why not.
func use_ability(owner: int) -> String:
	if not ability_ready(owner):
		return "Not ready"
	var kind := ability_id(owner)
	power[owner] = 0
	events.append({"kind": "ability", "side": owner, "ability": kind})
	match kind:
		"patchwork":
			var mend := roundi(ability_amount(owner))
			for u: Dictionary in units:
				if int(u.side) != owner:
					continue
				var mended := mini(mend, int(rules.hp) - int(u.hp))
				if mended > 0:
					u.hp = int(u.hp) + mended
					events.append({"kind": "repaired", "unit": int(u.id), "cell": u.cell, "amount": mended})
		"barrage":
			var taken := 0
			for i: int in barrage_targets(owner):
				var dealt := barrage_damage(owner, i)
				if dealt <= 0:
					continue
				units[i].hp = int(units[i].hp) - dealt
				taken += dealt
				events.append({"kind": "barrage", "unit": int(units[i].id), "cell": units[i].cell, "damage": dealt})
			# Damage taken charges the other side's meter, as in a fight.
			_charge(1 - owner, taken)
		"bulwark":
			boosted[owner] = true
			guarded[owner] = true
		_:
			boosted[owner] = true   # overclock: for the rest of this turn
	_changed()
	return "used"


# --- turns ----------------------------------------------------------------------------------

## Units of the side whose turn it is that haven't acted.
func ready_units() -> Array:
	var out := []
	for i in units.size():
		if int(units[i].side) == side and not units[i].done:
			out.append(i)
	return out


func end_turn() -> String:
	if state != "playing":
		return "The battle is over"
	# A move left hanging counts as waiting there.
	for u: Dictionary in units:
		if int(u.side) == side and u.moved:
			u.done = true
	boosted[side] = false
	side = 1 - side
	if side == 0:
		round_number += 1
	_start_turn()
	_changed()
	return "ended"


## The start of a side's turn: its Bulwark ends, its units are ready, and its buildings pay.
func _start_turn() -> void:
	guarded[side] = false
	for u: Dictionary in units:
		if int(u.side) == side:
			u.moved = false
			u.done = false
			u.from = u.cell
	var pay := income(side)
	scrap[side] += pay
	events.append({"kind": "turn", "side": side, "round": round_number, "income": pay})
	_repair(side)


## Menders mend each of their side's units beside them (not themselves), up to full health.
func _repair(owner: int) -> void:
	for m: Dictionary in units.duplicate():
		var heals := int(info(str(m.type)).get("heals", 0))
		if int(m.side) != owner or heals <= 0:
			continue
		for d: Vector2i in DIRS:
			var i := unit_at(m.cell + d)
			if i < 0 or int(units[i].side) != owner:
				continue
			var mended := mini(heals, int(rules.hp) - int(units[i].hp))
			if mended > 0:
				units[i].hp = int(units[i].hp) + mended
				events.append({"kind": "repaired", "unit": int(units[i].id), "cell": units[i].cell, "amount": mended})


## Scrap a side's buildings pay at the start of its turn.
func income(owner: int) -> int:
	var total := 0
	for b: Dictionary in buildings:
		if int(b.owner) == owner:
			total += int(rules.income.get(str(b.kind), 0))
	return total


func buildings_of(owner: int) -> int:
	return buildings.filter(func(b: Dictionary) -> bool: return int(b.owner) == owner).size()


## The battle ends when a commander falls, a headquarters is taken, or a side has no
## units left.
func _check_end() -> void:
	if state != "playing":
		return
	for owner in 2:
		if commander_of(owner) < 0:
			_finish(1 - owner, "commander")
			return
	for b: Dictionary in buildings:
		var home := map_owner(b.cell)
		if str(b.kind) == "hq" and home >= 0 and int(b.owner) != home:
			_finish(int(b.owner), "hq")
			return
	for owner in 2:
		if units.filter(func(u: Dictionary) -> bool: return int(u.side) == owner).is_empty():
			_finish(1 - owner, "routed")
			return


## Who a building belonged to when the battle began.
func map_owner(cell: Vector2i) -> int:
	for b: Dictionary in map.buildings:
		if Vector2i(int(b.cell[0]), int(b.cell[1])) == cell:
			return int(b.owner)
	return -1


func _finish(who: int, why: String) -> void:
	state = "over"
	winner = who
	reason = why
	events.append({"kind": "over", "winner": who, "reason": why})


func _changed() -> void:
	version += 1


# --- saves ----------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var saved_units := []
	for u: Dictionary in units:
		saved_units.append({"id": u.id, "type": u.type, "side": u.side, "cell": [u.cell.x, u.cell.y], "hp": u.hp, "moved": u.moved, "done": u.done, "from": [u.from.x, u.from.y]})
	var saved_buildings := []
	for b: Dictionary in buildings:
		saved_buildings.append({"cell": [b.cell.x, b.cell.y], "owner": b.owner, "capture": b.capture, "capturer": b.capturer})
	return {
		"version": SAVE_VERSION, "map": str(map.id), "units": saved_units, "buildings": saved_buildings,
		"scrap": scrap.duplicate(), "power": power.duplicate(), "boosted": boosted.duplicate(),
		"side": side, "round": round_number, "state": state, "winner": winner, "reason": reason,
		"lost": lost.duplicate(), "next_id": next_id,
		"commanders": commanders.duplicate(), "ranks": ranks.duplicate(), "mission": mission,
		"buildable": buildable_types.duplicate(), "starting_scrap": starting_scrap.duplicate(),
		"guarded": guarded.duplicate(), "skirmish": skirmish.duplicate(true), "ground": ground,
	}


## True when `data` looks like a battle this version can load.
static func valid_save(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key: String in ["map", "units", "buildings", "scrap", "side", "round"]:
		if not data.has(key):
			return false
	if not (data.units is Array and data.buildings is Array and data.scrap is Array and data.scrap.size() >= 2):
		return false
	if int(data.get("version", 0)) > SAVE_VERSION:
		return false
	for u: Variant in data.units:
		if not (u is Dictionary and _cell_ok(u.get("cell")) and _number(u.get("hp")) and _number(u.get("id")) and _number(u.get("side")) and u.get("type") is String):
			return false
	for b: Variant in data.buildings:
		if not (b is Dictionary and _cell_ok(b.get("cell")) and _number(b.get("owner")) and _number(b.get("capture")) and _number(b.get("capturer"))):
			return false
	# 0.4's fields: optional (a 0.3 save has none), but well formed when there.
	if data.has("commanders") and not (data.commanders is Array and data.commanders.size() >= 2 and data.commanders[0] is String and data.commanders[1] is String):
		return false
	for key: String in ["ranks", "starting_scrap"]:
		if data.has(key) and not (data[key] is Array and data[key].size() >= 2 and _number(data[key][0]) and _number(data[key][1])):
			return false
	if data.has("guarded") and not (data.guarded is Array and data.guarded.size() >= 2 and data.guarded.slice(0, 2).all(func(v: Variant) -> bool: return v is bool or _number(v))):
		return false
	if data.has("mission") and not data.mission is String:
		return false
	# 0.5's skirmish settings: optional, well formed when there; a generated map needs them.
	if data.has("skirmish") and not valid_skirmish(data.skirmish):
		return false
	if str(data.map) == "skirmish" and not (data.get("skirmish") is Dictionary and not data.skirmish.is_empty()):
		return false
	if data.has("buildable") and not (data.buildable is Array and data.buildable.all(func(v: Variant) -> bool: return v is String)):
		return false
	return _number(data.scrap[0]) and _number(data.scrap[1]) and _number(data.side) and _number(data.round)


## A skirmish's saved settings: {} (not a skirmish) or seed, size, style and difficulty.
## A short fingerprint of a map's ground (tiles and heights).
static func map_digest(map_data: Dictionary) -> int:
	return hash(str(map_data.get("tiles", [])) + "|" + str(map_data.get("heights", [])))


static func valid_skirmish(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	if v.is_empty():
		return true
	return _number(v.get("seed")) and v.get("size") is String and v.get("style") is String and v.get("difficulty") is String


static func _number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _cell_ok(v: Variant) -> bool:
	return v is Array and v.size() == 2 and _number(v[0]) and _number(v[1])


## Restores a saved battle onto its map (set up the map first with setup()).
func from_dict(data: Dictionary) -> void:
	units = []
	for u: Dictionary in data.units:
		if not _unit_info.has(str(u.type)):
			continue
		var cell := Vector2i(int(u.cell[0]), int(u.cell[1]))
		var from: Array = u.get("from", u.cell)
		units.append({"id": int(u.id), "type": str(u.type), "side": clampi(int(u.side), 0, 1), "cell": cell,
			"hp": clampi(int(u.hp), 1, int(rules.hp)), "moved": bool(u.moved), "done": bool(u.done),
			"from": Vector2i(int(from[0]), int(from[1]))})
	for saved: Dictionary in data.buildings:
		var b := building_at(Vector2i(int(saved.cell[0]), int(saved.cell[1])))
		if b >= 0:
			buildings[b].owner = clampi(int(saved.owner), -1, 1)
			buildings[b].capture = clampi(int(saved.capture), 1, int(rules.capture_points))
			buildings[b].capturer = int(saved.capturer)
	scrap = [int(data.scrap[0]), int(data.scrap[1])]
	var saved_power: Array = data.get("power", [0, 0])
	power = [int(saved_power[0]), int(saved_power[1])]
	var saved_boost: Array = data.get("boosted", [false, false])
	boosted = [bool(saved_boost[0]), bool(saved_boost[1])]
	side = clampi(int(data.side), 0, 1)
	round_number = maxi(1, int(data.round))
	state = str(data.get("state", "playing"))
	winner = int(data.get("winner", -1))
	reason = str(data.get("reason", ""))
	var saved_lost: Array = data.get("lost", [0, 0])
	lost = [int(saved_lost[0]), int(saved_lost[1])]
	# 0.4's fields (a 0.3 save keeps what setup() gave).
	var saved_commanders: Array = data.get("commanders", [])
	if saved_commanders.size() >= 2:
		for owner in 2:
			if rules.commanders.has(str(saved_commanders[owner])):
				commanders[owner] = str(saved_commanders[owner])
	var saved_ranks: Array = data.get("ranks", [])
	if saved_ranks.size() >= 2:
		ranks = [clampi(int(saved_ranks[0]), 1, MAX_RANK), clampi(int(saved_ranks[1]), 1, MAX_RANK)]
	mission = str(data.get("mission", mission))
	if data.get("skirmish") is Dictionary:
		skirmish = data.skirmish.duplicate(true)
	if data.has("buildable"):
		buildable_types = _known_types(data.buildable)
	var saved_start: Array = data.get("starting_scrap", [])
	if saved_start.size() >= 2:
		starting_scrap = [int(saved_start[0]), int(saved_start[1])]
	var saved_guard: Array = data.get("guarded", [false, false])
	guarded = [bool(saved_guard[0]), bool(saved_guard[1])]
	for owner in 2:
		power[owner] = clampi(int(power[owner]), 0, charge_needed(owner))
	next_id = int(data.get("next_id", 1))
	for u: Dictionary in units:
		next_id = maxi(next_id, int(u.id) + 1)
	# Saved mid-move (on leaving while a unit was on its way): the move is taken back, so
	# the unit can move and act again (the half-made move never acted).
	for u: Dictionary in units:
		if u.moved and not u.done:
			if u.from == u.cell or unit_at(u.from) < 0:
				u.cell = u.from
				u.moved = false
			else:
				u.done = true
	_left = {}
	events = []
	_changed()
