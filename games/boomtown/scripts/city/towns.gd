extends RefCounted
## 500 Towns: a ladder of generated towns that get harder the higher you climb. Build a
## town before the clock runs out and you move up; build it faster than par and you skip
## ahead (up to five towns at once). Fail and you try the same town again: the same
## number is always the same map, name and trouble.
##
## Everything that shapes the ladder is "towns" in data/levels.json, as [first, last]
## pairs that slide from town 1 to the last town. Each town's population target and par
## come from data/towns.json, made by data/make_towns.gd: the walkthrough bot plays the
## town and the target is what it had built by `par_fraction` of the clock, so every
## town is winnable by construction, and par is when the bot got there.

const DB := preload("res://scripts/db.gd")
const Mapgen := preload("res://scripts/city/mapgen.gd")

## Name parts: 29 starts and 23 ends, both prime, so towns 1 to 667 all get different names.
const STARTS := ["Ash", "Bram", "Brook", "Cal", "Clay", "Cold", "Copper", "Dun", "Elm", "Fair", "Fern", "Glen", "Gold", "Hawk", "Hazel", "Iron", "Kings", "Lark", "Marsh", "Mill", "North", "Oak", "Pine", "Red", "Rose", "Silver", "Stone", "Thorn", "West"]
const ENDS := ["ford", "field", "ton", "wick", "bury", "ham", "ville", "dale", "worth", "stead", "ridge", "port", "haven", "borough", "gate", "wood", "mouth", "burn", "hill", "well", "by", "more", "side"]


static func settings() -> Dictionary:
	return DB.towns()


static func count() -> int:
	return int(settings().get("count", 500))


## 0 for the first town, 1 for the last.
static func difficulty(town: int) -> float:
	return clampf(float(town - 1) / float(maxi(1, count() - 1)), 0.0, 1.0)


## A [first, last] pair from the settings, slid to this town.
static func slide(pair: Array, town: int) -> float:
	return lerpf(float(pair[0]), float(pair[1]), difficulty(town))


## The seed for a town's map and trouble. `attempt` moves on when the maker throws a
## map away (one where even the bot can't get a town going).
static func seed_for(town: int, attempt: int = 0) -> int:
	return town * 7919 + attempt * 104729 + 17


static func kind_for(town: int, seed_value: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var kinds: Array = Mapgen.KINDS.keys()
	if town <= int(settings().get("twin_from", 10)):
		kinds.erase("twin")   # two rivers is a lot to take on in the first few towns
	return kinds[rng.randi_range(0, kinds.size() - 1)]


static func name_for(town: int, kind: String) -> String:
	var start: String = STARTS[(town * 7) % STARTS.size()]
	var end: String = ENDS[(town * 5) % ENDS.size()]
	var words: Array = Mapgen.KINDS[kind]
	return "%s%s %s" % [start, end, words[town % words.size()]]


## The trouble a town has, by name ("fires", "blackouts", "jams"), in that order.
static func trouble_for(town: int) -> Array:
	var out := []
	for kind: String in ["fires", "blackouts", "jams"]:
		var spec: Variant = settings().get(kind)
		if spec is Dictionary and town >= int(spec.from):
			out.append(kind)
	return out


## The town's level, without its target and par (the maker works those out).
static func raw_level(town: int, seed_value: int) -> Dictionary:
	var s := settings()
	var kind := kind_for(town, seed_value)
	var land := Mapgen.town_land(seed_value, kind, slide(s.hills, town))
	var level := {
		"id": "town_%d" % town,
		"town": town,
		"generated": true,
		"name": name_for(town, kind),
		"blurb": str(s.blurb),
		"size": [Mapgen.SIZE, Mapgen.SIZE],
		"entries": land.entries,
		"terrain": land.terrain,
		"kind": kind,
		"time": int(s.time),
		"coins": int(round(slide(s.coins, town) / 10.0)) * 10,
		"tools": s.tools.duplicate(),
		"power": bool(s.get("power", true)),
		"grant": int(s.get("grant", 0)),
		"fires": null,
		"target": 999999999,
		"stars": [999999998, 999999999],
		"seed": seed_value,
	}
	for kind_of: String in trouble_for(town):
		var spec: Dictionary = s[kind_of]
		var trouble := {}
		for key: String in spec:
			if key != "from":
				trouble[key] = slide(spec[key], town) if spec[key] is Array else float(spec[key])
		level[kind_of] = trouble
	return level


## The town ready to play: its map, trouble, target and par (seconds into the clock).
static func level(town: int) -> Dictionary:
	town = clampi(town, 1, count())
	var row: Array = DB.town_table()[town - 1]
	var out := raw_level(town, int(row[0]))
	out.target = int(row[1])
	out.par = float(row[2])
	return out


## How many towns a win moves you up: by how long it took against par (elapsed / par),
## from settings "jumps": [[ratio, towns], ...], fastest first; slower than all of them is
## 1. The ratios shrink by "jump_tighten" up the ladder, so a player who's always 30%
## faster than par skips five towns at a time early on and two near the top: the ladder
## slows everyone down where it starts to bite.
## It goes by the clock as the player sees it (whole seconds, rounded up), so "finish with
## 1:28 left" means exactly what the clock says.
static func jump(time_left: float, time: float, par: float, town: int) -> int:
	var shown := ceili(time_left - 0.001)
	for step: Array in jump_times(par, town):
		if shown >= ceili(time - float(step[1]) - 0.001):
			return int(step[0])
	return 1


## How fast you have to be for each jump: [[towns, seconds into the clock], ...].
static func jump_times(par: float, town: int) -> Array:
	var tighten := slide(settings().get("jump_tighten", [1.0, 1.0]), town)
	var out := []
	for step: Array in settings().get("jumps", []):
		out.append([int(step[1]), par * float(step[0]) * tighten])
	return out


## [seed, target, par] for a town's raw level: the bot plays the whole clock, and the
## target is its population at par_fraction of it. [] when that's under min_target (the
## maker then tries the next seed). data/make_towns.gd and the walkthrough test use it.
static func par_for(raw: Dictionary, seed_value: int) -> Array:
	const City := preload("res://scripts/city/city.gd")
	const Bot := preload("res://scripts/city/bot.gd")
	var city := City.new()
	city.setup(raw, DB.buildings(), seed_value)
	var todo := Bot.plan(city)
	var steps := int(float(raw.time) / City.TICK)
	var pops := []
	for i in steps:
		Bot.act(city, todo)
		city.update(City.TICK)
		pops.append(city.population())
	var at := clampi(int(slide(settings().par_fraction, int(raw.town)) * steps) - 1, 0, steps - 1)
	var target := int(pops[at] / 10) * 10
	if target < int(settings().get("min_target", 1)):
		return []
	for i in steps:
		if pops[i] >= target:
			return [seed_value, target, (i + 1) * City.TICK]
	return []
