extends Node
## The player's progress: best score and stars for each level. Saved as versioned JSON
## in user://saves/progress.json (%APPDATA%\BinaryBlender\Boomtown\saves\), written
## safely: a .tmp file renamed into place, with the previous file kept as .bak and
## loaded if the main one is damaged (stack/11-player-trust.md). Tests point `path`
## at their own file first.

const VERSION := 1
const DB := preload("res://scripts/db.gd")

var path := "user://saves/progress.json"
## {"version": 1, "levels": {level_id: {"stars": int, "best": int}}}
var data := {"version": VERSION, "levels": {}}
## Whether the main file loaded; a damaged one must never be rotated over the good .bak.
var _main_ok := false


func _ready() -> void:
	load_progress()


## Loads the newest good copy: the main file, then a .tmp left by a save that was
## interrupted mid-rename, then the .bak. A copy with any malformed entry counts as
## damaged, so one bad value never wipes the rest.
func load_progress() -> void:
	data = {"version": VERSION, "levels": {}}
	_main_ok = false
	for candidate: String in [path, path + ".tmp", path + ".bak"]:
		var levels: Variant = _read(candidate)
		if levels != null:
			data.levels = levels
			_main_ok = candidate == path
			return


## The levels from one file, or null when it's missing or damaged in any way.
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
		levels[id] = {"stars": clampi(int(entry.stars), 0, 3), "best": maxi(0, int(entry.best))}
	return levels


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func stars(level_id: String) -> int:
	return int(data.levels.get(level_id, {}).get("stars", 0))


func best(level_id: String) -> int:
	return int(data.levels.get(level_id, {}).get("best", 0))


## A level is open when it's the first, or the one before it has at least a star.
func unlocked(index: int) -> bool:
	return index == 0 or stars(str(DB.level(index - 1).get("id", ""))) > 0


## Records a won level. Returns true when the score is a new best.
func record(level_id: String, star_count: int, score: int) -> bool:
	var new_best := score > best(level_id)
	data.levels[level_id] = {"stars": maxi(stars(level_id), star_count), "best": maxi(best(level_id), score)}
	save()
	return new_best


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
			DirAccess.remove_absolute(full)   # damaged: the .bak stays the fallback
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), full)
	_main_ok = true
