extends RefCounted
## The campaign (docs/campaign.md): data/campaign.json names only maps and commanders that
## exist; every mission map is sound (rectangular, heights to match, buildings on building
## tiles, units where they can stand, both commanders (the act's enemy), factory lists of real
## units, a known theme); and the walkthrough bot wins every mission within 40 rounds with its
## commander standing, against the enemy at the act's (or the mission's) rank. A mission with
## a commander choice is played with each commander unlocked by then, at rank 1 (each act's
## leaders, below). Each act has its own enemy and theme; only the finales raise the enemy's
## rank, and only the campaign's last mission carries an epilogue. Each mission's result is
## printed beside its par, which is set from these runs.

const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")

const ROUNDS := 40
## Each act's enemy commander and map theme, the leaders the player can pick from in its
## choice missions, and the missions whose enemy is above rank 1 (docs/campaign.md).
const ENEMIES := {"act1": "grist", "act2": "sable", "act3": "marrow"}
const THEMES := ["rust", "city", "frost"]
const ACT_THEMES := {"act1": "rust", "act2": "city", "act3": "frost"}
const LEADERS := {"act1": ["vell", "mira"], "act2": ["vell", "mira", "okon"], "act3": ["vell", "mira", "okon", "brann"]}
const ENEMY_RANKS := {"m10": 2, "m15": 2}

## Missions to play through (all when empty), and the [bot caution, enemy caution] to play
## them at: the bot plays a bolder game than the enemy AI (0.6). data/maps/src/playtest.gd
## changes these to tune a map (and to try the other settings test_ai.gd plays).
var only: Array = []
var settings: Array = [[0.35, 0.6]]
## {mission id: map id} to play a mission on another map (a variant being tried).
var maps := {}


func run(t) -> void:
	var campaign := _read("res://data/campaign.json")
	t.check(not campaign.is_empty(), "data/campaign.json reads")
	if campaign.is_empty():
		return
	var rules := DB.rules()
	var commanders: Dictionary = rules.commanders
	var start: Array = campaign.get("start_commanders", [])
	t.check(not start.is_empty(), "the campaign starts with a commander")
	for id in start:
		t.check(commanders.has(str(id)), "starting commander %s is in rules.json" % id)
	var acts: Array = campaign.get("acts", [])
	t.check(not acts.is_empty(), "the campaign has acts")
	var ids := {}
	var unlocked := start.duplicate()
	var last_act: Dictionary = acts[-1] if not acts.is_empty() else {}
	var last_id := str((last_act.get("missions", [{}]) as Array)[-1].get("id", "")) if not last_act.is_empty() else ""
	for act: Dictionary in acts:
		t.check(str(act.get("title", "")) != "" and str(act.get("about", "")) != "", "act %s has a title and a line" % act.get("id", "?"))
		var missions: Array = act.get("missions", [])
		var act_rank := int(act.get("enemy_rank", 1))
		t.check(act_rank in range(1, 4), "act %s's enemy rank is 1-3 (%d)" % [act.get("id", "?"), act_rank])
		t.check(not missions.is_empty(), "act %s has missions" % act.get("id", "?"))
		for m: Dictionary in missions:
			var id := str(m.get("id", ""))
			t.check(id != "" and not ids.has(id), "mission id %s is set and unique" % id)
			ids[id] = true
			t.check(str(m.get("title", "")) != "" and str(m.get("briefing", "")) != "", "%s has a title and a briefing" % id)
			# Only the campaign's last mission has an epilogue: two to four short sentences.
			var epilogue := str(m.get("epilogue", ""))
			if id == last_id:
				var sentences := epilogue.count(". ") + (1 if epilogue.ends_with(".") else 0)
				t.check(sentences in range(2, 5), "%s, the campaign's last mission, has an epilogue of two to four sentences (%d)" % [id, sentences])
			else:
				t.check(not m.has("epilogue"), "%s has no epilogue (only the last mission does)" % id)
			var par: Dictionary = m.get("par", {})
			t.check(int(par.get("rounds", 0)) in range(1, ROUNDS + 1) and int(par.get("lost", -1)) >= 0, "%s has a par (%s)" % [id, par])
			var commander = m.get("commander")
			t.check(commander == null or (commanders.has(str(commander)) and unlocked.has(str(commander))), "%s's commander %s exists and is unlocked by then" % [id, commander])
			for c in m.get("unlocks", []):
				t.check(commanders.has(str(c)), "%s unlocks %s, who is in rules.json" % [id, c])
				unlocked.append(str(c))
			var map_id := str(maps.get(id, m.get("map", "")))
			var path := "res://data/maps/%s.json" % map_id
			t.check(FileAccess.file_exists(path), "%s's map %s exists" % [id, path])
			if not FileAccess.file_exists(path):
				continue
			var map := DB.map(map_id)
			var act_id := str(act.get("id", ""))
			_check_map(t, map_id, map, rules, str(ENEMIES.get(act_id, "")))
			if ACT_THEMES.has(act_id) and maps.is_empty():
				t.check(str(map.get("theme", "rust")) == str(ACT_THEMES[act_id]), "%s is drawn in its act's theme (%s)" % [id, ACT_THEMES[act_id]])
			var enemy_rank := int(m.get("enemy_rank", act_rank))
			t.check(enemy_rank in range(1, 4), "%s's enemy rank is 1-3 (%d)" % [id, enemy_rank])
			t.check(enemy_rank == int(ENEMY_RANKS.get(id, 1)), "%s's enemy is at rank %d (%d)" % [id, int(ENEMY_RANKS.get(id, 1)), enemy_rank])
			# With a choice, the bot wins with each commander the player could pick.
			var choices := [str(commander)] if commander != null else unlocked.filter(func(c: String) -> bool: return commanders.has(c))
			if commander == null and LEADERS.has(act_id):
				t.check(choices == LEADERS[act_id], "%s offers the act's leaders %s (%s)" % [id, LEADERS[act_id], choices])
			if only.is_empty() or only.has(id):
				for who: String in choices:
					for setting: Array in settings:
						_walkthrough(t, id, map, who, par, float(setting[0]), float(setting[1]), enemy_rank)


## A map that loads and plays: the shape, the tiles, the buildings and the units.
func _check_map(t, id: String, map: Dictionary, rules: Dictionary, enemy: String) -> void:
	for key in ["id", "name", "tiles", "heights", "buildings", "units", "commanders"]:
		t.check(map.has(key), "%s has %s" % [id, key])
	if not (map.has("tiles") and map.has("heights")):
		return
	t.check(str(map.id) == id, "%s's id matches its file" % id)
	var tiles: Array = map.tiles
	var heights: Array = map.heights
	var w := str(tiles[0]).length()
	var h := tiles.size()
	var shape := heights.size() == h
	var symbols := true
	for y in h:
		shape = shape and str(tiles[y]).length() == w and str(heights[y]).length() == w
		for x in w:
			symbols = symbols and rules.terrain.has(str(tiles[y])[x])
			if y < heights.size() and x < str(heights[y]).length():
				symbols = symbols and str(heights[y])[x] in ["0", "1", "2", "3"]
	t.check(shape, "%s is rectangular (%d x %d) with a height for every tile" % [id, w, h])
	t.check(symbols, "%s uses only rules.json terrain and heights 0-3" % id)
	if not (shape and symbols):
		return
	var at := func(c: Vector2i) -> Dictionary: return rules.terrain[str(tiles[c.y])[c.x]]
	var inside := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h
	# Every building tile has exactly one building, with an owner.
	var owned := {}
	var hqs := [0, 0]
	var ok := true
	for b: Dictionary in map.buildings:
		var c := Vector2i(int(b.cell[0]), int(b.cell[1]))
		var fine: bool = inside.call(c) and (at.call(c) as Dictionary).has("building") and not owned.has(c) and int(b.owner) in [-1, 0, 1]
		t.check(fine, "%s: the building at %s stands on a building tile" % [id, c])
		ok = ok and fine
		owned[c] = true
		if fine and str(at.call(c).building) == "hq" and int(b.owner) >= 0:
			hqs[int(b.owner)] += 1
	var missing := []
	for y in h:
		for x in w:
			if (at.call(Vector2i(x, y)) as Dictionary).has("building") and not owned.has(Vector2i(x, y)):
				missing.append(Vector2i(x, y))
	t.check(missing.is_empty(), "%s: every building tile is listed (%s)" % [id, missing])
	t.check(hqs == [1, 1], "%s: each side has one headquarters (%s)" % [id, hqs])
	# Units: known types on cells their class can enter, one a cell, one commander a side.
	var types := {}
	for u: Dictionary in rules.units:
		types[str(u.id)] = u
	var taken := {}
	var heads := [0, 0]
	for u: Dictionary in map.units:
		var c := Vector2i(int(u.cell[0]), int(u.cell[1]))
		var type := str(u.type)
		var fine: bool = types.has(type) and int(u.side) in [0, 1] and inside.call(c) and not taken.has(c)
		if fine:
			fine = int(at.call(c).cost.get(str(types[type]["class"]), 0)) > 0
		t.check(fine, "%s: the %s at %s can stand there" % [id, type, c])
		taken[c] = true
		if fine and bool(types[type].get("commander", false)):
			heads[int(u.side)] += 1
	t.check(heads == [1, 1], "%s: one commander a side (%s)" % [id, heads])
	var names: Array = map.commanders
	t.check(names.size() == 2 and rules.commanders.has(str(names[0])) and rules.commanders.has(str(names[1])), "%s's commanders %s are in rules.json" % [id, names])
	t.check(enemy == "" or (names.size() == 2 and str(names[1]) == enemy), "%s's enemy is the act's (%s)" % [id, enemy])
	t.check(str(map.get("theme", "rust")) in THEMES, "%s's theme %s is known" % [id, map.get("theme", "rust")])
	var buildable: Array = map.get("buildable", rules.buildable)
	var real := not buildable.is_empty()
	for type in buildable:
		real = real and types.has(str(type)) and not bool(types[str(type)].get("commander", false))
	t.check(real, "%s's factories build real units (%s)" % [id, buildable])
	var scrap: Array = map.get("starting_scrap", [0, 0])
	t.check(scrap.size() == 2 and int(scrap[0]) >= 0 and int(scrap[1]) >= 0, "%s's starting scrap is [player, enemy] (%s)" % [id, scrap])


## The bot (your side) against the enemy AI, at these cautions.
func _walkthrough(t, mission: String, map: Dictionary, commander: String, par: Dictionary, bot_caution: float, enemy_caution: float, enemy_rank := 1) -> void:
	var id := mission if settings.size() == 1 and maps.is_empty() else "%s %s %.2f/%.2f" % [mission, maps.get(mission, ""), bot_caution, enemy_caution]
	var b := _start(map, commander, mission, enemy_rank)
	var bot := AI.new()
	bot.caution = bot_caution
	var enemy := AI.new()
	enemy.caution = enemy_caution
	var illegal := []
	var started := Time.get_ticks_msec()
	while b.state == "playing" and b.round_number <= ROUNDS:
		var ai := bot if b.side == 0 else enemy
		var owner := b.side
		var guard := 0
		while b.state == "playing" and b.side == owner and guard < 200:
			guard += 1
			var action := ai.next_action(b)
			var result := AI.apply(b, action)
			if not result in ["used", "built", "attacked", "captured", "capturing", "waited", "ended"]:
				illegal.append([action, result])
		t.check(guard < 200, "%s: a turn ends (round %d)" % [id, b.round_number])
	t.check(illegal.is_empty(), "%s: every action the AIs pick is allowed (%s)" % [id, str(illegal.slice(0, 3))])
	t.check(b.state == "over" and b.winner == 0, "%s: the bot wins within %d rounds (winner %d, round %d)" % [id, ROUNDS, b.winner, b.round_number])
	t.check(b.commander_of(0) >= 0, "%s: with its commander standing" % id)
	var grade := "B"
	if b.winner == 0 and b.round_number <= int(par.get("rounds", 0)) and int(b.lost[0]) <= int(par.get("lost", 0)):
		grade = "S"
	elif b.winner == 0 and b.round_number <= int(par.get("rounds", 0)) + 4:
		grade = "A"
	print("NOTE %s (%s): %s by %s in round %d; lost %s (par %s, grade %s); %d ms" % [id, commander, "the bot won" if b.winner == 0 else "the bot lost" if b.winner == 1 else "no winner", b.reason, b.round_number, b.lost, par, grade, Time.get_ticks_msec() - started])


## A battle on the mission's map with this commander. Uses setup()'s options when battle.gd
## has them (0.4); before that, applies the map's factory list and starting scrap by hand.
func _start(map: Dictionary, commander: String, mission: String, enemy_rank := 1) -> Battle:
	var b := Battle.new()
	var args := 2
	for m: Dictionary in b.get_script().get_script_method_list():
		if str(m.name) == "setup":
			args = (m.args as Array).size()
	if args >= 3:
		b.callv("setup", [map, DB.rules(), {"commanders": [commander, str(map.commanders[1])], "ranks": [1, enemy_rank], "mission": mission}])
		return b
	var rules := DB.rules().duplicate(true)
	if map.has("buildable"):
		rules.buildable = map.buildable.duplicate()
	var copy := map.duplicate(true)
	copy.commanders[0] = commander
	b.setup(copy, rules)
	if map.has("starting_scrap"):
		# setup() has already paid the player's first turn.
		b.scrap = [int(map.starting_scrap[0]) + b.income(0), int(map.starting_scrap[1])]
	return b


func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data
