extends Node
## Two files under user://saves/ (%APPDATA%\BinaryBlender\Rustline\saves\), both versioned
## JSON written the same safe way: a .tmp file renamed into place, with the previous file
## kept as .bak and loaded if the main one is damaged; a damaged main file is set aside
## as .damaged-<time>, never deleted (stack/11-player-trust.md). Tests point `path` and
## `campaign_path` at their own files first.
## - battle.json: the battle in progress (a skirmish or a mission), saved at the start of
##   each of the player's turns and on leaving.
## - campaign.json: the campaign's progress (docs/campaign.md): missions won with their
##   best grade, commanders unlocked, their ranks and how many missions each has won.
## - skirmish.json: the skirmish's top five scores for each map size and Outpost
##   (docs/skirmish.md).

const VERSION := 1
const CAMPAIGN_VERSION := 1
const SKIRMISH_VERSION := 1
## Scores kept for each size (and Outpost).
const TOP := 5
const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const MAX_RANK := 3
## Best first.
const GRADES := ["S", "A", "B"]

var path := "user://saves/battle.json"
## {"version", "battle": a battle's to_dict() or null}
var data := {}
var _main_ok := false

var campaign_path := "user://saves/campaign.json"
## {"version", "won": {mission: {grade, rounds, lost}}, "unlocked": [ids], "ranks": {id: rank},
## "wins_with": {id: missions won}}
var progress := {}
var _campaign_ok := false

var skirmish_path := "user://saves/skirmish.json"
## {"version", "top": {size or "outpost": [{score, rounds, lost, difficulty, style, seed,
## commander, date}, ...] best first}}
var scores := {}
var _scores_ok := false


func _ready() -> void:
	load_saves()
	load_campaign()
	load_scores()


# --- the battle in progress -----------------------------------------------------------------

func _empty() -> Dictionary:
	return {"version": VERSION, "battle": null}


## Loads the newest good copy: the main file, then a .tmp left by a save interrupted
## mid-rename, then the .bak.
func load_saves() -> void:
	var loaded := _load_newest(path, _read)
	data = loaded[0] if loaded[0] != null else _empty()
	_main_ok = loaded[1]


## A battle file's contents, or null when it's missing or damaged in any way.
func _read(file_path: String) -> Variant:
	var parsed: Variant = _parse(file_path, VERSION)
	if parsed == null:
		return null
	var out := _empty()
	var saved: Variant = parsed.get("battle")
	if saved != null:
		if not Battle.valid_save(saved):
			return null
		out.battle = saved
	return out


func has_battle() -> bool:
	return data.battle != null and str(data.battle.get("state", "playing")) == "playing" and _ground_unchanged(data.battle)


## A battle's map is loaded again on Continue (a skirmish's made again from its seed); if
## this version has different ground there (a retuned mission, a changed generator), the
## battle can't continue on it. A save from before the fingerprint continues as it is.
static func _ground_unchanged(battle: Dictionary) -> bool:
	if not battle.get("ground") is float and not battle.get("ground") is int:
		return true
	var id := str(battle.get("map", ""))
	var map := {}
	if id == "skirmish":
		var settings: Variant = battle.get("skirmish", {})
		if not settings is Dictionary:
			return true
		map = DB.skirmish_map(int(settings.get("seed", 0)), str(settings.get("size", "")), str(settings.get("style", "")))
	else:
		map = DB.map(id)
		if map.is_empty():
			return true
	return Battle.map_digest(map) == int(battle.ground)


## The mission id of the battle in progress ("" for a skirmish or none).
func battle_mission() -> String:
	return str(data.battle.get("mission", "")) if data.battle != null else ""


func save_battle(battle: Battle) -> void:
	data.battle = battle.to_dict() if battle.state == "playing" else null
	save()


func forget_battle() -> void:
	data.battle = null
	save()


func save() -> void:
	if _write(path, data, _main_ok):
		_main_ok = true


# --- campaign progress -----------------------------------------------------------------------

func _empty_progress() -> Dictionary:
	return {"version": CAMPAIGN_VERSION, "won": {}, "unlocked": [], "ranks": {}, "wins_with": {}}


func load_campaign() -> void:
	var loaded := _load_newest(campaign_path, _read_progress)
	progress = loaded[0] if loaded[0] != null else _empty_progress()
	_campaign_ok = loaded[1]


## A campaign file's contents, cleaned up, or null when it's missing or damaged.
func _read_progress(file_path: String) -> Variant:
	var parsed: Variant = _parse(file_path, CAMPAIGN_VERSION)
	if parsed == null:
		return null
	for key: String in ["won", "ranks", "wins_with"]:
		if not parsed.get(key, {}) is Dictionary:
			return null
	if not parsed.get("unlocked", []) is Array:
		return null
	var out := _empty_progress()
	for id: String in parsed.get("won", {}):
		var w: Variant = parsed.won[id]
		if not (w is Dictionary and str(w.get("grade", "")) in GRADES):
			return null
		out.won[id] = {"grade": str(w.grade), "rounds": int(w.get("rounds", 0)), "lost": int(w.get("lost", 0))}
	for id: Variant in parsed.get("unlocked", []):
		if not str(id) in out.unlocked:
			out.unlocked.append(str(id))
	for id: String in parsed.get("ranks", {}):
		out.ranks[id] = clampi(int(parsed.ranks[id]), 1, MAX_RANK)
	for id: String in parsed.get("wins_with", {}):
		out.wins_with[id] = maxi(0, int(parsed.wins_with[id]))
	return out


func save_campaign() -> void:
	if _write(campaign_path, progress, _campaign_ok):
		_campaign_ok = true


## Forgets every mission won (tests and demos; the game itself never does).
func reset_campaign() -> void:
	progress = _empty_progress()
	save_campaign()


## The grade for a win: S within par rounds and par units lost, A within par + 4 rounds,
## else B (docs/campaign.md).
static func grade(mission: Dictionary, rounds: int, lost: int) -> String:
	var par: Dictionary = mission.get("par", {})
	var par_rounds := int(par.get("rounds", 0))
	if rounds <= par_rounds and lost <= int(par.get("lost", 0)):
		return "S"
	if rounds <= par_rounds + 4:
		return "A"
	return "B"


## Records a won mission played with `commander`; returns what changed:
## {"grade", "first": its first win, "new_best": a better grade than an earlier win,
## "unlocked": [ids who joined], "rank": the commander's new rank, or 0 if unchanged}.
## A commander's wins count once per mission (its first win), so replays can't farm
## ranks; a rank comes with every second such win, up to MAX_RANK.
func record_win(mission: Dictionary, commander: String, rounds: int, lost: int) -> Dictionary:
	var id := str(mission.get("id", ""))
	var g := grade(mission, rounds, lost)
	var before: Variant = progress.won.get(id)
	var out := {"grade": g, "first": before == null, "new_best": false, "unlocked": [], "rank": 0}
	if before == null or _better(g, rounds, lost, before):
		out.new_best = before != null and GRADES.find(g) < GRADES.find(str(before.grade))
		progress.won[id] = {"grade": g, "rounds": rounds, "lost": lost}
	for who: Variant in mission.get("unlocks", []):
		if not is_unlocked(str(who)):
			progress.unlocked.append(str(who))
			out.unlocked.append(str(who))
	if before == null and commander != "":
		var wins := int(progress.wins_with.get(commander, 0)) + 1
		progress.wins_with[commander] = wins
		var new_rank := mini(MAX_RANK, 1 + floori(wins / 2.0))
		if new_rank > rank(commander):
			progress.ranks[commander] = new_rank
			out.rank = new_rank
	save_campaign()
	return out


## True when the new run beats the kept one: a better grade, or the same grade sooner
## (or as soon, with fewer lost).
static func _better(g: String, rounds: int, lost: int, kept: Dictionary) -> bool:
	var a := GRADES.find(g)
	var b := GRADES.find(str(kept.grade))
	if a != b:
		return a < b
	if rounds != int(kept.rounds):
		return rounds < int(kept.rounds)
	return lost < int(kept.lost)


## The best win of a mission ({grade, rounds, lost}), or {}.
func best(mission_id: String) -> Dictionary:
	return progress.won.get(mission_id, {})


func is_won(mission_id: String) -> bool:
	return progress.won.has(mission_id)


## Missions open in order: the first, and each after a won one. Won missions replay.
func is_open(mission_id: String) -> bool:
	var all := DB.missions()
	for i in all.size():
		if str(all[i].mission.id) == mission_id:
			return i == 0 or is_won(mission_id) or is_won(str(all[i - 1].mission.id))
	return false


## "locked", "open" or "won".
func mission_state(mission_id: String) -> String:
	if is_won(mission_id):
		return "won"
	return "open" if is_open(mission_id) else "locked"


## The commanders the player may choose: the campaign's first ones, then those unlocked.
func unlocked_commanders() -> Array:
	var out := []
	for id: Variant in DB.campaign().start_commanders + progress.unlocked:
		if not str(id) in out:
			out.append(str(id))
	return out


func is_unlocked(commander: String) -> bool:
	return commander in unlocked_commanders()


func rank(commander: String) -> int:
	return clampi(int(progress.ranks.get(commander, 1)), 1, MAX_RANK)


# --- skirmish scores ---------------------------------------------------------------------------

func _empty_scores() -> Dictionary:
	return {"version": SKIRMISH_VERSION, "top": {}}


func load_scores() -> void:
	var loaded := _load_newest(skirmish_path, _read_scores)
	scores = loaded[0] if loaded[0] != null else _empty_scores()
	_scores_ok = loaded[1]


## A scores file's contents, cleaned up (best first, five a key), or null when it's
## missing or damaged.
func _read_scores(file_path: String) -> Variant:
	var parsed: Variant = _parse(file_path, SKIRMISH_VERSION)
	if parsed == null or not parsed.get("top", {}) is Dictionary:
		return null
	var out := _empty_scores()
	for key: String in parsed.get("top", {}):
		var list: Variant = parsed.top[key]
		if not list is Array:
			return null
		var clean := []
		for e: Variant in list:
			if not (e is Dictionary and Battle._number(e.get("score"))):
				return null
			clean.append({"score": int(e.score), "rounds": int(e.get("rounds", 0)), "lost": int(e.get("lost", 0)),
				"difficulty": str(e.get("difficulty", "standard")), "style": str(e.get("style", "")),
				"seed": int(e.get("seed", 0)), "commander": str(e.get("commander", "")), "date": str(e.get("date", "")),
				"theme": DB.skirmish_theme(e.get("theme", "rust")), "enemy": DB.skirmish_enemy(e.get("enemy", "grist"))})
		clean.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.score) > int(b.score))
		out.top[key] = clean.slice(0, TOP)
	return out


func save_scores() -> void:
	if _write(skirmish_path, scores, _scores_ok):
		_scores_ok = true


## Forgets every score (tests and demos; the game itself never does).
func reset_scores() -> void:
	scores = _empty_scores()
	save_scores()


## The top five for a size or "outpost", best first.
func top_scores(key: String) -> Array:
	return scores.top.get(key, [])


## Records a won skirmish's `entry` ({score, rounds, lost, difficulty, style, seed,
## commander, theme, enemy}; the date is today's; an entry from before 0.8 reads as rust
## against Grist) under `key`; returns its place, 1-5, or 0 when it
## didn't make the top five. An equal score goes below the ones already there.
func record_skirmish(key: String, entry: Dictionary) -> int:
	var e := entry.duplicate()
	if not e.has("date"):
		e.date = Time.get_date_string_from_system()
	var list: Array = top_scores(key).duplicate()
	var at := list.size()
	for i in list.size():
		if int(e.score) > int(list[i].score):
			at = i
			break
	if at >= TOP:
		return 0
	list.insert(at, e)
	scores.top[key] = list.slice(0, TOP)
	save_scores()
	return at + 1


## A skirmish win's score and its parts (docs/skirmish.md): 1000, plus 60 a round under
## par (less over it), 25 an enemy destroyed, minus 40 a unit lost, plus 15 a building
## held at the end, times the difficulty's factor, at least 100, rounded. `size` is a
## size or "outpost". {"score", "base", "rounds", "destroyed", "lost", "held" (each part's
## points), "par", "factor"}.
static func skirmish_score(size: String, difficulty: String, rounds: int, destroyed: int, lost: int, held: int) -> Dictionary:
	var par := int(DB.SKIRMISH_PAR.get(size, DB.SKIRMISH_PAR.outpost))
	var factor := float(DB.difficulty(difficulty).factor)
	var parts := {"base": 1000, "rounds": 60 * (par - rounds), "destroyed": 25 * destroyed, "lost": -40 * lost, "held": 15 * held}
	var raw := 0
	for k: String in parts:
		raw += int(parts[k])
	parts.par = par
	parts.factor = factor
	parts.score = roundi(maxf(100.0, raw * factor))
	return parts


# --- reading and writing safely ---------------------------------------------------------------

## [contents or null, whether they came from the main file]: the main file, then a .tmp
## left by a save interrupted mid-rename, then the .bak.
func _load_newest(file_path: String, reader: Callable) -> Array:
	for candidate: String in [file_path, file_path + ".tmp", file_path + ".bak"]:
		var loaded: Variant = reader.call(candidate)
		if loaded != null:
			return [loaded, candidate == file_path]
	return [null, false]


## A file's JSON object, or null when it's missing, damaged or from a newer version.
func _parse(file_path: String, newest: int) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return null
	if int(json.data.get("version", 0)) > newest:
		return null
	return json.data


## Writes `contents` to .tmp, keeps the old main file as .bak (or sets it aside when it
## was damaged: `main_ok` false), and renames the .tmp into place. True once written.
func _write(file_path: String, contents: Dictionary, main_ok: bool) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(file_path.get_base_dir()))
	var tmp := file_path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save to %s" % tmp)
		return false
	file.store_string(JSON.stringify(contents, "", false, true))
	file.close()
	var full := ProjectSettings.globalize_path(file_path)
	if FileAccess.file_exists(file_path):
		if main_ok:
			DirAccess.remove_absolute(full + ".bak")
			DirAccess.rename_absolute(full, full + ".bak")
		else:
			# Set aside under a new name each time: a damaged file is never deleted.
			var aside := "%s.damaged-%d" % [full, Time.get_unix_time_from_system()]
			while FileAccess.file_exists(aside):
				aside += "x"
			DirAccess.rename_absolute(full, aside)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), full)
	return true
