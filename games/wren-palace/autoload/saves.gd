extends Node
## The story in progress, in user://saves/story.json (%APPDATA%\BinaryBlender\TheWrenPalace\
## saves\), saved after every action. Versioned JSON written safely: a .tmp file renamed
## into place, the previous file kept as .bak and loaded if the main one is damaged; a
## damaged main file is set aside as .damaged-<time>, never deleted
## (stack/11-player-trust.md). Tests and demos point `path` at their own file first.
##
## {"version": 1, "story": World.to_dict() or null}

const VERSION := 1

var path := "user://saves/story.json"
## The saved story (a World.to_dict()), or {} when there is none.
var story := {}
var _main_ok := false


func _ready() -> void:
	load_story()


func load_story() -> void:
	story = {}
	_main_ok = false
	for candidate: String in [path, path + ".tmp", path + ".bak"]:
		var loaded: Variant = _read(candidate)
		if loaded != null:
			story = loaded
			_main_ok = candidate == path
			return


## A save's story, or null when the file is missing, damaged or from a newer version.
func _read(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return null
	if int(json.data.get("version", 0)) > VERSION:
		return null
	var saved: Variant = json.data.get("story")
	if saved == null:
		return {}
	if not saved is Dictionary or not saved.get("room") is String:
		return null
	return saved


## A story you can continue: saved and not yet at its end.
func has_story() -> bool:
	return not story.is_empty() and str(story.get("ended", "")) == ""


func save_story(d: Dictionary) -> bool:
	story = d
	return _write({"version": VERSION, "story": d})


func forget_story() -> void:
	story = {}
	_write({"version": VERSION, "story": null})


func _write(contents: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save to %s" % tmp)
		return false
	file.store_string(JSON.stringify(contents, "", false, true))
	file.close()
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if _main_ok:
			DirAccess.remove_absolute(full + ".bak")
			DirAccess.rename_absolute(full, full + ".bak")
		else:
			var aside := "%s.damaged-%d" % [full, Time.get_unix_time_from_system()]
			while FileAccess.file_exists(aside):
				aside += "x"
			DirAccess.rename_absolute(full, aside)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), full)
	_main_ok = true
	return true
