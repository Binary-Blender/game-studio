extends Node
## The railroad in progress, and the best fortunes. One railroad at a time: saved as
## versioned JSON in user://saves/railroad.json (%APPDATA%\BinaryBlender\IronEast\saves\),
## written safely: a .tmp file renamed into place, with the previous file kept as .bak and
## loaded if the main one is damaged; a damaged main file is set aside as .damaged, never
## deleted (stack/11-player-trust.md). Tests point `path` at their own file first.
##
## Two copies of the railroad are kept: `railroad` (autosaved every quarter and on
## leaving) and `checkpoint` (the moment the current region opened, or the start), which
## a bankruptcy goes back to. A railroad that has gone bankrupt is never kept as the one
## to continue: the checkpoint takes its place (on saving, and on loading an old file).
##
## The best fortunes hold each railroad once (by its run id), at its peak: updated on every
## save, so a railroad that never goes bankrupt is listed too, and trying again after a
## bankruptcy can't list the same railroad twice.

const VERSION := 1
const TOP_SIZE := 5
const World := preload("res://scripts/rail/world.gd")
const DB := preload("res://scripts/db.gd")

var path := "user://saves/railroad.json"
## {"version", "railroad": world dict or null, "checkpoint": world dict or null,
##  "top": [{"fortune": float, "year": int, "date": "YYYY-MM-DD", "run": run id}, ...] best first}
var data := {}
var _main_ok := false
## Where the last record_fortune() landed in the top fortunes: 1 for first, 0 not at all.
var last_rank := 0


func _ready() -> void:
	load_saves()


func _empty() -> Dictionary:
	return {"version": VERSION, "railroad": null, "checkpoint": null, "top": []}


## Loads the newest good copy: the main file, then a .tmp left by a save interrupted
## mid-rename, then the .bak.
func load_saves() -> void:
	data = _empty()
	_main_ok = false
	for candidate: String in [path, path + ".tmp", path + ".bak"]:
		var loaded: Variant = _read(candidate)
		if loaded != null:
			data = loaded
			_main_ok = candidate == path
			return


## A file's contents, or null when it's missing or damaged in any way.
func _read(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return null
	var parsed: Dictionary = json.data
	var out := _empty()
	for key: String in ["railroad", "checkpoint"]:
		var saved: Variant = parsed.get(key)
		if saved == null:
			continue
		if not (saved is Dictionary and World.valid_save(saved)):
			return null
		# Made by a newer version on a map that has since moved (a downgrade): its track
		# wouldn't fit this map, so it isn't loaded rather than loaded without its lines.
		if typeof(saved.get("layout")) in [TYPE_INT, TYPE_FLOAT] and int(saved.layout) > int(DB.map().get("layout", 1)):
			return null
		out[key] = saved
	if out.railroad != null and out.railroad.state == "bankrupt":
		out.railroad = out.checkpoint.duplicate(true) if out.checkpoint != null else null
	var top: Variant = parsed.get("top", [])
	if not top is Array:
		return null
	for item: Variant in top:
		if not (item is Dictionary and _is_number(item.get("fortune")) and _is_number(item.get("year")) and item.get("date", "") is String):
			return null
		out.top.append({"fortune": float(item.fortune), "year": int(item.year), "date": str(item.get("date", "")), "run": str(item.get("run", ""))})
	out.top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fortune > b.fortune)
	out.top = out.top.slice(0, TOP_SIZE)
	return out


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func has_railroad() -> bool:
	return data.railroad != null


## Saves the railroad as it is now; with `checkpoint`, also as the place a bankruptcy
## returns to.
func save_railroad(world: World, checkpoint := false) -> void:
	_note_fortune(world)
	if world.state == "bankrupt":
		data.railroad = data.checkpoint.duplicate(true) if data.checkpoint != null else null
	else:
		data.railroad = world.to_dict()
		if checkpoint:
			data.checkpoint = data.railroad.duplicate(true)
	save()


## A fresh start: forget the railroad and its checkpoint (the top fortunes stay).
func forget_railroad() -> void:
	data.railroad = null
	data.checkpoint = null
	save()


## Puts a railroad's peak fortune in the best fortunes (replacing its own earlier entry
## if this is higher), without saving. Sets last_rank: 1 for first, 0 for not listed.
func _note_fortune(world: World) -> void:
	last_rank = 0
	if world.peak_fortune <= 0.0:
		return
	var top: Array = data.top.filter(func(e: Dictionary) -> bool: return e.run != world.run_id or world.run_id == "")
	var mine: Array = data.top.filter(func(e: Dictionary) -> bool: return e.run == world.run_id and world.run_id != "")
	var entry := {"fortune": world.peak_fortune, "year": world.peak_year, "date": Time.get_date_string_from_system(), "run": world.run_id}
	if not mine.is_empty() and float(mine[0].fortune) >= world.peak_fortune:
		entry = mine[0]
	var at := 0
	while at < top.size() and float(top[at].fortune) >= float(entry.fortune):
		at += 1
	top.insert(at, entry)
	data.top = top.slice(0, TOP_SIZE)
	last_rank = at + 1 if at < TOP_SIZE else 0


## Records a railroad's peak fortune and saves. True when it's the best yet.
func record_fortune(world: World) -> bool:
	_note_fortune(world)
	save()
	return last_rank == 1


func best_fortune() -> float:
	return float(data.top[0].fortune) if not data.top.is_empty() else 0.0


func save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save the railroad to %s" % tmp)
		return
	# Full precision: the default rounds to 14 digits, and a loaded railroad must carry on
	# exactly as it would have (stocks refill in fractions of a crate).
	file.store_string(JSON.stringify(data, "", false, true))
	file.close()
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if _main_ok:
			DirAccess.remove_absolute(full + ".bak")
			DirAccess.rename_absolute(full, full + ".bak")
		else:
			# Set aside under a new name each time: a damaged file is never deleted.
			DirAccess.rename_absolute(full, "%s.damaged-%d" % [full, Time.get_unix_time_from_system()])
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), full)
	_main_ok = true
