extends Node
## The player's progress: best score and stars for each level. Saved as versioned JSON
## in user://saves/progress.json (%APPDATA%\BinaryBlender\Boomtown\saves\), written
## safely: a .tmp file renamed into place, with the previous file kept as .bak and
## loaded if the main one is damaged (stack/11-player-trust.md). Tests point `path`
## at their own file first.

## 2 added each level's top scores; a version-1 save loads with its best as the only entry.
## 3 added 500 Towns; an older save starts the ladder at town 1.
const VERSION := 3
const TOP_SIZE := 5
const DB := preload("res://scripts/db.gd")
const Towns := preload("res://scripts/city/towns.gd")

var path := "user://saves/progress.json"
## {"version": 3, "levels": {level_id: {"stars": int, "best": int,
##   "top": [{"score": int, "stars": int, "date": "YYYY-MM-DD"}, ...]}},  (best first, at most 5)
##  "towns": {"town": int, "highest": int, "built": int, "done": bool}}
## towns: 500 Towns' next town, the highest reached, how many were built, and whether the
## last one has been built.
var data := {"version": VERSION, "levels": {}, "towns": fresh_towns()}
## Whether the main file loaded; a damaged one must never be rotated over the good .bak.
var _main_ok := false
## Where the last record() landed in that level's top scores: 1 for first, 0 for not at all.
var last_rank := 0


func _ready() -> void:
	load_progress()


## Loads the newest good copy: the main file, then a .tmp left by a save that was
## interrupted mid-rename, then the .bak. A copy with any malformed entry counts as
## damaged, so one bad value never wipes the rest.
func load_progress() -> void:
	data = {"version": VERSION, "levels": {}, "towns": fresh_towns()}
	_main_ok = false
	for candidate: String in [path, path + ".tmp", path + ".bak"]:
		var loaded: Variant = _read(candidate)
		if loaded != null:
			data.levels = loaded.levels
			data.towns = loaded.towns
			_main_ok = candidate == path
			return


static func fresh_towns() -> Dictionary:
	return {"town": 1, "highest": 1, "built": 0, "done": false}


## {"levels", "towns"} from one file, or null when it's missing or damaged in any way.
func _read(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json := JSON.new()   # an instance, so a damaged file doesn't spam the log
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return null
	var parsed = json.data
	if not (parsed is Dictionary and parsed.get("levels") is Dictionary):
		return null
	var levels := {}
	for id in parsed.levels:
		var entry = parsed.levels[id]
		if not (id is String and entry is Dictionary and _is_number(entry.get("stars")) and _is_number(entry.get("best"))):
			return null
		var best_score := maxi(0, int(entry.best))
		var star_count := clampi(int(entry.stars), 0, 3)
		var top := []
		var saved_top = entry.get("top", null)
		if saved_top == null:
			# A version-1 save: its best score is the only one we know.
			if best_score > 0:
				top.append({"score": best_score, "stars": star_count, "date": ""})
		elif saved_top is Array:
			for item in saved_top:
				if not (item is Dictionary and _is_number(item.get("score")) and _is_number(item.get("stars")) and item.get("date", "") is String):
					return null
				top.append({"score": maxi(0, int(item.score)), "stars": clampi(int(item.stars), 0, 3), "date": str(item.get("date", ""))})
		else:
			return null
		top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
		if not top.is_empty():
			best_score = maxi(best_score, int(top[0].score))   # a best that disagrees with the table can't stand
		levels[id] = {"stars": star_count, "best": best_score, "top": top.slice(0, TOP_SIZE)}
	var towns := fresh_towns()
	var saved_towns = parsed.get("towns", null)
	if saved_towns != null:
		if not (saved_towns is Dictionary and _is_number(saved_towns.get("town")) and _is_number(saved_towns.get("highest")) and _is_number(saved_towns.get("built")) and saved_towns.get("done") is bool):
			return null
		var last := Towns.count()
		towns.town = clampi(int(saved_towns.town), 1, last)
		towns.highest = clampi(maxi(int(saved_towns.highest), towns.town), 1, last)
		towns.built = maxi(0, int(saved_towns.built))
		towns.done = saved_towns.done
	return {"levels": levels, "towns": towns}


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func stars(level_id: String) -> int:
	return int(data.levels.get(level_id, {}).get("stars", 0))


func best(level_id: String) -> int:
	return int(data.levels.get(level_id, {}).get("best", 0))


## A level is open when it's the first, or the one before it has at least a star. The
## endless mode (the index after the last level) and 500 Towns (the one after that) open
## with a star on their unlock_after.
func unlocked(index: int) -> bool:
	if index == DB.levels().size() + 1:
		return stars(str(DB.towns().get("unlock_after", ""))) > 0
	if index >= DB.levels().size():
		return stars(str(DB.endless().get("unlock_after", ""))) > 0
	return index == 0 or stars(str(DB.level(index - 1).get("id", ""))) > 0


## The level's top scores, best first: [{"score", "stars", "date"}, ...].
func top(level_id: String) -> Array:
	return data.levels.get(level_id, {}).get("top", [])


## Records a finished run (a won level, or an endless run). Returns true when the score
## is a new best; last_rank says where it landed in the top scores (0: not in them).
func record(level_id: String, star_count: int, score: int) -> bool:
	var new_best := score > best(level_id)
	var scores: Array = top(level_id).duplicate(true)
	var entry := {"score": score, "stars": star_count, "date": Time.get_date_string_from_system()}
	# Insert after every score at least as high (an older equal score stays ahead), and
	# rank by that position: Array.find would match an identical older entry instead.
	var at := 0
	while at < scores.size() and int(scores[at].score) >= score:
		at += 1
	scores.insert(at, entry)
	scores = scores.slice(0, TOP_SIZE)
	last_rank = at + 1 if at < TOP_SIZE else 0
	data.levels[level_id] = {"stars": maxi(stars(level_id), star_count), "best": maxi(best(level_id), score), "top": scores}
	save()
	return new_best


## 500 Towns: the town to play next.
func town() -> int:
	return int(data.towns.town)


## Records a built town and moves up `jump` towns (never past the last). Building the
## last town marks the ladder done; it stays on the last town, to play again.
func record_town(built: int, jump: int) -> void:
	var towns: Dictionary = data.towns
	towns.built = int(towns.built) + 1
	if built >= Towns.count():
		towns.done = true
	towns.town = clampi(maxi(int(towns.town), built + jump), 1, Towns.count())
	towns.highest = maxi(int(towns.highest), int(towns.town))
	save()


func save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save progress to %s" % tmp)
		return
	file.store_string(JSON.stringify(data, "  "))
	file.close()
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if _main_ok:
			DirAccess.remove_absolute(full + ".bak")
			DirAccess.rename_absolute(full, full + ".bak")
		else:
			# Damaged: set it aside rather than delete it (saves never get lost); the .bak,
			# if any, stays the fallback.
			DirAccess.remove_absolute(full + ".damaged")
			DirAccess.rename_absolute(full, full + ".damaged")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), full)
	_main_ok = true
