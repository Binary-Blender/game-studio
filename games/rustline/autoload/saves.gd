extends Node
## The battle in progress: saved as versioned JSON in user://saves/battle.json
## (%APPDATA%\BinaryBlender\Rustline\saves\), at the start of each of the player's turns
## and on leaving. Written safely: a .tmp file renamed into place, with the previous file
## kept as .bak and loaded if the main one is damaged; a damaged main file is set aside
## as .damaged, never deleted (stack/11-player-trust.md). Tests point `path` at their own
## file first.

const VERSION := 1
const Battle := preload("res://scripts/rules/battle.gd")

var path := "user://saves/battle.json"
## {"version", "battle": a battle's to_dict() or null}
var data := {}
var _main_ok := false


func _ready() -> void:
	load_saves()


func _empty() -> Dictionary:
	return {"version": VERSION, "battle": null}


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
	if int(parsed.get("version", 0)) > VERSION:
		return null
	var out := _empty()
	var saved: Variant = parsed.get("battle")
	if saved != null:
		if not Battle.valid_save(saved):
			return null
		out.battle = saved
	return out


func has_battle() -> bool:
	return data.battle != null and str(data.battle.get("state", "playing")) == "playing"


func save_battle(battle: Battle) -> void:
	data.battle = battle.to_dict() if battle.state == "playing" else null
	save()


func forget_battle() -> void:
	data.battle = null
	save()


func save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save the battle to %s" % tmp)
		return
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
