extends RefCounted
## Battle and progression rules: stats, damage, Charge, Memory, parts, chips,
## XP. Static functions over the state in `Game` and the data in `DB`; nothing
## is stored here. The battle scene and the menus both call these.
##
## Stats: "integrity" (max HP), "power", "plating" (armour), "speed", "heat_cap".

const STATS := ["integrity", "power", "plating", "speed", "heat_cap"]
const BASE_CHARGE := 10
const CHARGE_PER_FIRMWARE := 3
const BASE_MEMORY := 3
## Damage multipliers for a Sync result.
const SYNC_MULT := {"perfect": 1.5, "good": 1.0, "miss": 0.5}
## An overheated robot that vented hits this much harder on its next attack.
const SUPERCHARGE_MULT := 1.5
const NEGATIVE_STATUSES := ["jammed", "rusted", "shorted", "stunned", "distracted"]
## Statuses that leave an enemy open to Pick's Cheap Shot.
const OFF_GUARD := ["jammed", "rusted", "shorted", "stunned", "distracted", "exposed"]
## chip_haggle: shop prices are multiplied by this.
const HAGGLE_MULT := 0.8


static func level() -> int:
	return int(Game.progress.get("level", 1))


static func stat(robot_id: String, stat_name: String) -> int:
	var robot: Dictionary = DB.party.get(robot_id, {})
	var value := float(robot.get("base", {}).get(stat_name, 0))
	value += float(robot.get("growth", {}).get(stat_name, 0)) * (level() - 1)
	var state: Dictionary = Game.robots.get(robot_id, {})
	var parts: Dictionary = state.get("parts", {})
	for slot in parts:
		value += float(DB.parts.get(parts[slot], {}).get("bonus", {}).get(stat_name, 0))
	for chip_id in Game.chips_installed:
		value += float(DB.chips.get(chip_id, {}).get("bonus", {}).get(stat_name, 0))
	return maxi(1 if stat_name in ["integrity", "heat_cap"] else 0, int(floor(value)))


static func max_integrity(robot_id: String) -> int:
	return stat(robot_id, "integrity")


## Current Integrity, with the "-1 = full" convention resolved.
static func current_hp(robot_id: String) -> int:
	var hp := int(Game.robots.get(robot_id, {}).get("integrity", -1))
	return max_integrity(robot_id) if hp < 0 else mini(hp, max_integrity(robot_id))


static func set_hp(robot_id: String, value: int) -> void:
	if not Game.robots.has(robot_id):
		Game.robots[robot_id] = {"integrity": -1, "heat": 0, "parts": {}}
	Game.robots[robot_id]["integrity"] = clampi(value, 0, max_integrity(robot_id))


static func max_charge() -> int:
	var bonus := 0
	for chip_id in Game.chips_installed:
		bonus += int(DB.chips.get(chip_id, {}).get("bonus", {}).get("charge", 0))
	return BASE_CHARGE + CHARGE_PER_FIRMWARE * int(Game.progress.get("charge_bonus", 0)) + bonus


static func max_memory() -> int:
	return BASE_MEMORY + int(Game.progress.get("memory_bonus", 0))


static func memory_used() -> int:
	var used := 0
	for chip_id in Game.chips_installed:
		used += int(DB.chips.get(chip_id, {}).get("memory", 1))
	return used


static func can_install(chip_id: String) -> bool:
	if not DB.chips.has(chip_id) or chip_id in Game.chips_installed or Game.count(chip_id) <= 0:
		return false
	return memory_used() + int(DB.chips[chip_id].get("memory", 1)) <= max_memory()


static func install_chip(chip_id: String) -> bool:
	if not can_install(chip_id):
		return false
	Game.chips_installed.append(chip_id)
	_clamp_all()
	return true


static func uninstall_chip(chip_id: String) -> void:
	Game.chips_installed.erase(chip_id)
	_clamp_all()


## True when an installed chip has this effect (e.g. "counter", "regen").
static func has_effect(effect: String) -> bool:
	for chip_id in Game.chips_installed:
		if DB.chips.get(chip_id, {}).get("effect", "") == effect:
			return true
	return false


## Equips a part from the inventory; the old one goes back into it.
static func equip(robot_id: String, slot: String, part_id: String) -> bool:
	var part: Dictionary = DB.parts.get(part_id, {})
	var slots: Array = DB.party.get(robot_id, {}).get("slots", [])
	if part.is_empty() or part.get("slot", "") != slot or not slot in slots:
		return false
	var only: Array = part.get("robots", [])
	if not only.is_empty() and not robot_id in only:
		return false
	if not Game.take(part_id):
		return false
	unequip(robot_id, slot)
	if not Game.robots.has(robot_id):
		Game.robots[robot_id] = {"integrity": -1, "heat": 0}
	var parts: Dictionary = Game.robots[robot_id].get("parts", {})
	parts[slot] = part_id
	Game.robots[robot_id]["parts"] = parts   # older saves have no "parts" yet
	_clamp_all()
	return true


static func unequip(robot_id: String, slot: String) -> void:
	var parts: Dictionary = Game.robots.get(robot_id, {}).get("parts", {})
	if parts.has(slot):
		Game.give(parts[slot])
		parts.erase(slot)
	_clamp_all()


## Uses an item outside battle on one robot. False if it can't be used now.
static func use_item_field(item_id: String, robot_id: String) -> bool:
	var item: Dictionary = DB.items.get(item_id, {})
	if item.is_empty() or not item.get("field", false) or Game.count(item_id) <= 0:
		return false
	var hp := current_hp(robot_id)
	match str(item.get("kind", "")):
		"heal":
			if hp <= 0 or hp >= max_integrity(robot_id):
				return false
			set_hp(robot_id, hp + int(item.get("amount", 0)))
		"revive":
			if hp > 0:
				return false
			set_hp(robot_id, maxi(1, max_integrity(robot_id) * int(item.get("amount", 50)) / 100))
		"charge":
			if Game.charge >= max_charge():
				return false
			Game.charge = mini(max_charge(), Game.charge + int(item.get("amount", 0)))
		_:
			return false
	Game.take(item_id)
	return true


## A robot's field abilities. party.json's "field" is a string ("smash") or an
## array (["smash", "wade"]); this always gives an array.
static func field_abilities(robot_id: String) -> Array:
	var field = DB.party.get(robot_id, {}).get("field", [])
	if field is Array:
		return field.map(func(a): return str(a))
	return [] if str(field) == "" else [str(field)]


# --- shops and prices --------------------------------------------------------------

## The data entry for an item, part or chip id ({} if none).
static func entry(id: String) -> Dictionary:
	for table in [DB.items, DB.parts, DB.chips]:
		if table.has(id):
			return table[id]
	return {}


## What a shop charges, in Scrap (0 = not for sale). chip_haggle knocks a fifth off.
static func buy_price(id: String) -> int:
	var price := int(entry(id).get("price", 0))
	if price <= 0:
		return 0
	if has_effect("haggle"):
		price = maxi(1, roundi(price * HAGGLE_MULT))
	return price


## What a shop pays: half the list price, rounded down (0 = can't be sold).
static func sell_price(id: String) -> int:
	return int(entry(id).get("price", 0)) / 2


## How many of `id` could be sold: owned, minus an installed chip's copy.
static func sellable(id: String) -> int:
	return maxi(0, Game.count(id) - (1 if id in Game.chips_installed else 0))


## Buys one: pays Scrap and puts it in the inventory. False if it can't.
static func buy(id: String) -> bool:
	var price := buy_price(id)
	if price <= 0 or Game.scrap < price:
		return false
	Game.add_scrap(-price)
	Game.give(id)
	return true


## Sells one from the inventory for sell_price. False if there's none to sell.
static func sell(id: String) -> bool:
	var price := sell_price(id)
	if price <= 0 or sellable(id) <= 0:
		return false
	Game.take(id)
	Game.add_scrap(price)
	return true


## A shop from data/shops.json ({"name", "greeting", "stock": [ids]}), or {}.
static func shop(id: String) -> Dictionary:
	var shops = DB.get("shops")
	if not shops is Dictionary or (shops as Dictionary).is_empty():
		var file := FileAccess.open("res://data/shops.json", FileAccess.READ)
		shops = JSON.parse_string(file.get_as_text()) if file else {}
	return shops.get(id, {}) if shops is Dictionary else {}


# --- XP and firmware -------------------------------------------------------------

## XP needed for the next level, counted from the start of this one.
static func xp_threshold() -> int:
	return 10 + (level() - 1) * 8


## XP still needed to reach the next level.
static func xp_to_next() -> int:
	return maxi(0, xp_threshold() - int(Game.progress.get("xp", 0)))


## Adds XP and returns how many levels were gained (each earns a firmware choice).
static func add_xp(amount: int) -> int:
	var gained := 0
	Game.progress["xp"] = int(Game.progress.get("xp", 0)) + amount
	while int(Game.progress.xp) >= xp_threshold():
		Game.progress["xp"] = int(Game.progress.xp) - xp_threshold()
		Game.progress["level"] = level() + 1
		gained += 1
	return gained


## A level-up choice: "charge" (+3 max Charge) or "memory" (+1 Memory for chips).
static func firmware(kind: String) -> void:
	var key := "memory_bonus" if kind == "memory" else "charge_bonus"
	Game.progress[key] = int(Game.progress.get(key, 0)) + 1


# --- whole-party helpers -----------------------------------------------------------

static func heal_all() -> void:
	for id in Game.party:
		set_hp(id, max_integrity(id))
		Game.robots[id]["heat"] = 0
	Game.charge = max_charge()
	Game.progress["charge_init"] = true


## Fills the "-1 = full" placeholders and the first-ever Charge. Safe to call often.
static func ensure_full() -> void:
	for id in Game.party:
		if not Game.robots.has(id):
			Game.robots[id] = {"integrity": -1, "heat": 0, "parts": {}}
		if int(Game.robots[id].get("integrity", -1)) < 0:
			set_hp(id, max_integrity(id))
	if not Game.progress.get("charge_init", false):
		Game.charge = max_charge()
		Game.progress["charge_init"] = true
	Game.charge = mini(Game.charge, max_charge())


static func _clamp_all() -> void:
	for id in Game.robots:
		var hp := int(Game.robots[id].get("integrity", -1))
		if hp > max_integrity(id):
			Game.robots[id]["integrity"] = max_integrity(id)
	Game.charge = mini(Game.charge, max_charge())


# --- combat math ---------------------------------------------------------------------

## Damage from one hit. pierce ignores plating; supercharged is the post-vent bonus.
static func damage(power: int, plating: int, result := "good", supercharged := false, pierce := false) -> int:
	var base := maxi(1, power - (0 if pierce else plating))
	var value := base * float(SYNC_MULT.get(result, 1.0))
	if supercharged:
		value *= SUPERCHARGE_MULT * (1.33 if has_effect("overclock") else 1.0)
	if result == "perfect" and has_effect("edge"):
		value += 1
	return maxi(1, roundi(value))


## Damage a robot takes from a hit after its guard press.
## Perfect = a superguard (no damage); Good takes off a quarter and one more.
static func guarded(raw: int, result: String) -> int:
	match result:
		"perfect":
			return 0
		"good":
			return maxi(0, raw - 1 - int(ceil(raw * 0.25)))
	return raw


## Flee chance before the mash bonus.
static func flee_chance(party_speed: float, enemy_speed: float) -> float:
	return clampf(0.45 + (party_speed - enemy_speed) * 0.05, 0.2, 0.9)
