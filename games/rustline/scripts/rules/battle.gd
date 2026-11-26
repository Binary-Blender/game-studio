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
const SAVE_VERSION := 1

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
var power := [0, 0]
## The side's ability is on for this turn.
var boosted := [false, false]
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


func setup(map_data: Dictionary, rules_data: Dictionary) -> void:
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
	scrap = [int(rules.starting_scrap), int(rules.starting_scrap)]
	power = [0, 0]
	boosted = [false, false]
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


## The unit's move points this turn (more while its side's ability is on).
func move_points(index: int) -> int:
	var u: Dictionary = units[index]
	var points := int(unit_info(index).move)
	if boosted[int(u.side)]:
		points += int(rules.commanders[commanders[int(u.side)]].get("bonus_move", 0))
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


## Hit points `attacker` (at `hp`, standing at `from`) takes off `defender` at `at`.
func damage(attacker: int, hp: int, from: Vector2i, defender: int, at: Vector2i) -> int:
	var base := float(rules.damage[str(units[attacker].type)][str(units[defender].type)])
	var raw := base * float(hp) / float(rules.hp) * (1.0 - cover(defender, at, from))
	return mini(floori(raw + 0.5), int(units[defender].hp))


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
## counter_defence, height, kills, dies}. `from` is where the attacker fires from.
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
	}


func _damage_at(attacker: int, hp: int, from: Vector2i, defender: int, at: Vector2i) -> int:
	var base := float(rules.damage[str(units[attacker].type)][str(units[defender].type)])
	return floori(base * float(hp) / float(rules.hp) * (1.0 - cover(defender, at, from)) + 0.5)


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
	var c: Dictionary = rules.commanders[commanders[owner]]
	if int(c.get("charge", 0)) > 0:
		power[owner] = mini(power[owner] + amount, int(c.charge))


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
	if not (rules.buildable as Array).has(type):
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

func ability(owner: int) -> Dictionary:
	return rules.commanders[commanders[owner]]


func ability_ready(owner: int) -> bool:
	var c := ability(owner)
	return state == "playing" and owner == side and int(c.get("charge", 0)) > 0 \
		and power[owner] >= int(c.charge) and not boosted[owner] and commander_of(owner) >= 0


## Uses the side's ability (Overclock: units that haven't moved get more move points this
## turn). "used" or why not.
func use_ability(owner: int) -> String:
	if not ability_ready(owner):
		return "Not ready"
	power[owner] = 0
	boosted[owner] = true
	events.append({"kind": "ability", "side": owner, "ability": str(ability(owner).ability)})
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


## The start of a side's turn: its units are ready, and its buildings pay.
func _start_turn() -> void:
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
	return _number(data.scrap[0]) and _number(data.scrap[1]) and _number(data.side) and _number(data.round)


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
