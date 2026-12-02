extends RefCounted
## Your money, your car's design and its current damage, and how far you've come.

const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Haul := preload("res://sim/haul.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")

## Where the career lives. Tests point this at their own folder so they never touch
## the player's save.
static var save_path := "user://saves/career.json"

var money := 2500
var chassis := "kestrel"
## Fitted guns: {weapon, side, ammo, broken}
var mounts: Array = []
var armor_max: Array = [14, 12, 10, 12]
var armor_now: Array = [14, 12, 10, 12]
var structure_now := -1.0     # -1 means undamaged
var stash: Array = []         # weapon ids in the garage, not fitted
var haul_index := 1
var seed := 1
var delivered := 0
var failed := 0
var kills := 0
var earned := 0
var paint := Color(0.16, 0.5, 0.55)


static func fresh(seed_: int) -> Career:
	var c := Career.new()
	c.seed = seed_
	c.mounts = [
		{"weapon": "mg", "side": Defs.FRONT, "ammo": Defs.WEAPONS["mg"]["ammo"], "broken": false},
		{"weapon": "mg", "side": Defs.RIGHT, "ammo": Defs.WEAPONS["mg"]["ammo"], "broken": false},
		{"weapon": "mines", "side": Defs.BACK, "ammo": Defs.WEAPONS["mines"]["ammo"], "broken": false},
	]
	return c


func ch() -> Dictionary:
	return Defs.CHASSIS[chassis]


# ---------------------------------------------------------------- weight and performance

func mass() -> float:
	var m: float = ch()["mass"]
	for mt in mounts:
		var d: Dictionary = Defs.WEAPONS[mt["weapon"]]
		m += float(d["mass"]) + float(d["ammo"]) * float(d["shot_mass"])
	for a in armor_max:
		m += float(a) * Defs.ARMOR_MASS
	return m


func load_used() -> float:
	return mass() - float(ch()["mass"])


func load_cap() -> float:
	return ch()["load"]


func overloaded() -> bool:
	return load_used() > load_cap() + 0.01


func perf() -> Dictionary:
	return Defs.perf(ch(), mass())


func structure_max() -> float:
	return ch()["structure"]


func structure() -> float:
	return structure_max() if structure_now < 0.0 else structure_now


func slots(side: int) -> int:
	return ch()["slots"][side]


func used(side: int) -> int:
	var n := 0
	for m in mounts:
		if m["side"] == side:
			n += 1
	return n


# ---------------------------------------------------------------- into and out of a haul

func build_vehicle() -> Vehicle:
	var v := Vehicle.new()
	var c := ch()
	var p := perf()
	v.kind = chassis
	v.model = chassis
	v.name = "You"
	v.mass = mass()
	v.top = p["top"]
	v.accel = p["accel"]
	v.turn = p["turn"]
	v.grip = c["grip"]
	v.length = c["length"]
	v.width = c["width"]
	v.structure_max = structure_max()
	v.structure = structure()
	v.paint = paint
	for s in 4:
		v.armor_max[s] = float(armor_max[s])
		v.armor[s] = float(armor_now[s])
	var slot_count := [0, 0, 0, 0]
	for mt in mounts:
		var d: Dictionary = Defs.WEAPONS[mt["weapon"]]
		var side: int = mt["side"]
		var m := Vehicle.Mount.new(mt["weapon"], side, slot_count[side], mt["ammo"], d["ammo"])
		m.alive = not mt["broken"]
		slot_count[side] += 1
		v.mounts.append(m)
	return v


## Copy the car's state after a haul back into the career.
func absorb(v: Vehicle) -> void:
	for s in 4:
		armor_now[s] = int(ceil(float(v.armor[s])))
	structure_now = maxf(1.0, ceil(v.structure))
	if structure_now >= structure_max():
		structure_now = -1.0
	for i in mounts.size():
		mounts[i]["ammo"] = v.mounts[i].ammo
		mounts[i]["broken"] = not v.mounts[i].alive


# ---------------------------------------------------------------- garage

func repair_cost() -> int:
	var c := 0
	for s in 4:
		c += (int(armor_max[s]) - int(armor_now[s])) * Defs.REPAIR_PRICE
	c += int(ceil(structure_max() - structure())) * Defs.STRUCT_PRICE
	for m in mounts:
		if m["broken"]:
			c += int(float(Defs.WEAPONS[m["weapon"]]["price"]) * 0.3)
	return c


## Fix as much as the money allows: structure first, then weapons, then plating.
func repair() -> int:
	var spent := 0
	var need := int(ceil(structure_max() - structure()))
	var pts := mini(need, money / Defs.STRUCT_PRICE)
	if pts > 0:
		structure_now = structure() + pts
		if structure_now >= structure_max():
			structure_now = -1.0
		money -= pts * Defs.STRUCT_PRICE
		spent += pts * Defs.STRUCT_PRICE
	for m in mounts:
		var cost := int(float(Defs.WEAPONS[m["weapon"]]["price"]) * 0.3)
		if m["broken"] and money >= cost:
			m["broken"] = false
			money -= cost
			spent += cost
	for s in 4:
		var miss := int(armor_max[s]) - int(armor_now[s])
		var can := mini(miss, money / Defs.REPAIR_PRICE)
		if can > 0:
			armor_now[s] = int(armor_now[s]) + can
			money -= can * Defs.REPAIR_PRICE
			spent += can * Defs.REPAIR_PRICE
	return spent


func reload_cost() -> int:
	var c := 0
	for m in mounts:
		var d: Dictionary = Defs.WEAPONS[m["weapon"]]
		c += (int(d["ammo"]) - int(m["ammo"])) * int(d["shot_price"])
	return c


func reload() -> int:
	var spent := 0
	for m in mounts:
		var d: Dictionary = Defs.WEAPONS[m["weapon"]]
		var miss := int(d["ammo"]) - int(m["ammo"])
		var can := mini(miss, money / maxi(1, int(d["shot_price"])))
		if can > 0:
			m["ammo"] = int(m["ammo"]) + can
			money -= can * int(d["shot_price"])
			spent += can * int(d["shot_price"])
	return spent


## Returns "" on success or the reason it can't be done.
func buy_weapon(w: String, side: int) -> String:
	var d: Dictionary = Defs.WEAPONS[w]
	if not d["sides"].has(side):
		return "Only fits on the %s." % Defs.SIDE_NAME[d["sides"][0]].to_lower()
	if used(side) >= slots(side):
		return "No free mount on that side."
	if money < int(d["price"]):
		return "Not enough money."
	money -= int(d["price"])
	mounts.append({"weapon": w, "side": side, "ammo": d["ammo"], "broken": false})
	_sort_mounts()
	return ""


func fit_from_stash(i: int, side: int) -> String:
	var w: String = stash[i]
	var d: Dictionary = Defs.WEAPONS[w]
	if not d["sides"].has(side):
		return "Only fits on the %s." % Defs.SIDE_NAME[d["sides"][0]].to_lower()
	if used(side) >= slots(side):
		return "No free mount on that side."
	stash.remove_at(i)
	mounts.append({"weapon": w, "side": side, "ammo": 0, "broken": false})
	_sort_mounts()
	return ""


## Take a gun off; it goes to the stash (unspent ammo is lost).
func unmount(i: int) -> void:
	stash.append(mounts[i]["weapon"])
	mounts.remove_at(i)


func sell_stash(i: int) -> int:
	var v := int(float(Defs.WEAPONS[stash[i]]["price"]) * Defs.SELL_RATE)
	money += v
	stash.remove_at(i)
	return v


func add_armor(side: int, n: int) -> String:
	if money < n * Defs.ARMOR_PRICE:
		return "Not enough money."
	if load_used() + float(n) * Defs.ARMOR_MASS > load_cap() + 0.01:
		return "Too heavy: the chassis can't carry more."
	money -= n * Defs.ARMOR_PRICE
	armor_max[side] = int(armor_max[side]) + n
	armor_now[side] = int(armor_now[side]) + n
	return ""


func remove_armor(side: int, n: int) -> void:
	n = mini(n, int(armor_max[side]))
	if n <= 0:
		return
	var intact := mini(n, int(armor_now[side]))
	money += intact * Defs.ARMOR_REFUND
	armor_max[side] = int(armor_max[side]) - n
	armor_now[side] = mini(int(armor_now[side]), int(armor_max[side]))


func chassis_cost(id: String) -> int:
	return int(Defs.CHASSIS[id]["price"]) - int(float(ch()["price"]) * Defs.SELL_RATE)


func change_chassis(id: String) -> String:
	if id == chassis:
		return ""
	var cost := chassis_cost(id)
	if money < cost:
		return "Not enough money."
	money -= cost
	chassis = id
	structure_now = -1.0
	# Guns that no longer fit go to the stash.
	var keep: Array = []
	var count := [0, 0, 0, 0]
	for m in mounts:
		var s: int = m["side"]
		if count[s] < slots(s):
			count[s] += 1
			keep.append(m)
		else:
			stash.append(m["weapon"])
	mounts = keep
	return ""


func _sort_mounts() -> void:
	mounts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["side"]) < int(b["side"]))


# ---------------------------------------------------------------- results

func haul() -> Haul:
	return Haul.make(haul_index, seed)


## Paid for each truck that arrives, plus the bounties.
func settle(sim: Sim) -> Dictionary:
	var h := sim.haul
	var arrived := sim.trucks_alive()
	var pay := 0
	if sim.result == "delivered":
		pay = int(round(float(h.pay) * float(arrived) / float(h.trucks) / 10.0) * 10)
		absorb(sim.player)
		money += pay + sim.bounty
		earned += pay + sim.bounty
		kills += sim.kills
		delivered += 1
		haul_index += 1
	else:
		failed += 1
	return {"pay": pay, "bounty": sim.bounty, "arrived": arrived, "trucks": h.trucks}


# ---------------------------------------------------------------- save

func to_dict() -> Dictionary:
	return {
		"v": 1, "money": money, "chassis": chassis, "mounts": mounts.duplicate(true),
		"armor_max": armor_max.duplicate(), "armor_now": armor_now.duplicate(),
		"structure_now": structure_now, "stash": stash.duplicate(), "haul_index": haul_index,
		"seed": seed, "delivered": delivered, "failed": failed, "kills": kills, "earned": earned,
		"paint": paint.to_html(false),
	}


static func from_dict(d: Dictionary) -> Career:
	var c := Career.new()
	c.money = int(d.get("money", 2500))
	c.chassis = d.get("chassis", "kestrel")
	c.mounts = []
	for m in d.get("mounts", []):
		c.mounts.append({"weapon": m["weapon"], "side": int(m["side"]), "ammo": int(m["ammo"]), "broken": bool(m["broken"])})
	# Missing or short armor lists keep the starter car's values for those sides.
	var am: Array = d.get("armor_max", []) if d.get("armor_max", []) is Array else []
	var an: Array = d.get("armor_now", []) if d.get("armor_now", []) is Array else []
	for s in 4:
		if s < am.size():
			c.armor_max[s] = int(am[s])
		c.armor_now[s] = int(an[s]) if s < an.size() else c.armor_max[s]
	c.structure_now = float(d.get("structure_now", -1.0))
	c.stash = []
	for w in d.get("stash", []):
		c.stash.append(String(w))
	c.haul_index = int(d.get("haul_index", 1))
	c.seed = int(d.get("seed", 1))
	c.delivered = int(d.get("delivered", 0))
	c.failed = int(d.get("failed", 0))
	c.kills = int(d.get("kills", 0))
	c.earned = int(d.get("earned", 0))
	c.paint = Color.html(d.get("paint", "297f8c"))
	return c


func save() -> void:
	# Written safely (stack/11): a .tmp renamed into place, the previous save kept as .bak.
	var full := ProjectSettings.globalize_path(save_path)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var f := FileAccess.open(full + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(to_dict(), "", false, true))
	f.close()
	if FileAccess.file_exists(full):
		DirAccess.remove_absolute(full + ".bak")
		DirAccess.rename_absolute(full, full + ".bak")
	DirAccess.rename_absolute(full + ".tmp", full)


## The save, or the .tmp left by a crash mid-rename, or the .bak if the save won't parse.
static func load_saved() -> Career:
	var full := ProjectSettings.globalize_path(save_path)
	for candidate: String in [full, full + ".tmp", full + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		# JSON.new().parse() rather than parse_string(): a damaged save is expected
		# here and shouldn't log an engine error.
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			return from_dict(json.data)
	return null


static func has_save() -> bool:
	return load_saved() != null


static func wipe() -> void:
	var full := ProjectSettings.globalize_path(save_path)
	for candidate: String in [full, full + ".tmp", full + ".bak"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
