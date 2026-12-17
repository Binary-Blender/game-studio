extends RefCounted
## Finds games and reads their game.json manifests. No UI in here, so the tests
## can drive it directly.
##
## A game can come from two places, and one card shows both:
##   installed  <library>/<id>/game.json next to the exported exe
##   source     <repo>/games/<id>/game.json, run with the Godot editor binary

const MANIFEST := "game.json"
const _ID_PATTERN := "^[a-z0-9]+(-[a-z0-9]+)*$"
const SHELVES := ["studio", "kettle-creek"]
const DEFAULT_SHELF := "studio"


## %LOCALAPPDATA%\BinaryBlender\Library on Windows; the user data dir elsewhere.
static func default_library_dir() -> String:
	var base := OS.get_environment("LOCALAPPDATA")
	if base == "":
		base = OS.get_data_dir()
	return base.replace("\\", "/").path_join("BinaryBlender").path_join("Library")


## The repo root when the launcher runs from source (repo/launcher), else "".
static func detect_repo_dir() -> String:
	var dir := ProjectSettings.globalize_path("res://").rstrip("/")
	for i in 3:
		if is_repo(dir):
			return dir
		dir = dir.get_base_dir()
	return ""


static func is_repo(dir: String) -> bool:
	return dir != "" and DirAccess.dir_exists_absolute(dir.path_join("games")) \
		and FileAccess.file_exists(dir.path_join("tools/versions.json"))


## Validates a manifest and fills defaults. Returns {} when it can't be used.
static func parse_manifest(text: String) -> Dictionary:
	var json := JSON.new()   # an instance, so a broken file doesn't spam the log
	if json.parse(text) != OK:
		return {}
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var id := str(data.get("id", "")).strip_edges()
	var title := str(data.get("title", "")).strip_edges()
	var id_check := RegEx.create_from_string(_ID_PATTERN)
	if title == "" or id_check.search(id) == null:
		return {}
	var accent := str(data.get("accent", ""))
	if not Color.html_is_valid(accent):
		accent = "#e0812f"
	var shelf := str(data.get("shelf", DEFAULT_SHELF)).strip_edges().to_lower()
	if not (shelf in SHELVES):
		shelf = DEFAULT_SHELF
	return {
		"id": id,
		"title": title,
		"tagline": str(data.get("tagline", "")),
		"description": str(data.get("description", "")),
		"developer": str(data.get("developer", "Binary Blender")),
		"version": str(data.get("version", "0.0.0")),
		"cover": str(data.get("cover", "")),
		"exe": str(data.get("exe", "")),
		"accent": accent,
		"shelf": shelf,
	}


static func filter_shelf(games: Array, shelf: String) -> Array:
	if shelf == "" or shelf == "all":
		return games.duplicate()
	var out := []
	for g in games:
		if str(g.get("shelf", DEFAULT_SHELF)) == shelf:
			out.append(g)
	return out


static func read_manifest(dir: String) -> Dictionary:
	var path := dir.path_join(MANIFEST)
	if not FileAccess.file_exists(path):
		return {}
	var game := parse_manifest(FileAccess.get_file_as_string(path))
	if not game.is_empty():
		game["cover_path"] = dir.path_join(game.cover) if game.cover != "" else ""
	return game


## One entry per game id, sorted by title. Each has install_dir and dev_dir
## ("" when that copy doesn't exist); an installed copy's manifest wins.
static func scan(library_dir: String, repo_dir: String) -> Array:
	var by_id := {}
	for dir in _subdirs(library_dir):
		var game := read_manifest(dir)
		if game.is_empty():
			continue
		game["install_dir"] = dir
		game["dev_dir"] = ""
		by_id[game.id] = game
	if repo_dir != "":
		for dir in _subdirs(repo_dir.path_join("games")):
			var game := read_manifest(dir)
			if game.is_empty():
				continue
			if by_id.has(game.id):
				by_id[game.id]["dev_dir"] = dir
			else:
				game["install_dir"] = ""
				game["dev_dir"] = dir
				by_id[game.id] = game
	var games := by_id.values()
	games.sort_custom(func(a, b): return a.title.naturalnocasecmp_to(b.title) < 0)
	return games


## The Godot binary that runs source projects: this one when the launcher itself
## runs on the editor binary, else the repo's pinned engine. "" if neither.
static func dev_godot(repo_dir: String) -> String:
	var exe := ""
	if OS.has_feature("editor"):
		exe = OS.get_executable_path()
	elif repo_dir != "":
		var version := pinned_godot_version(repo_dir)
		if version != "":
			exe = repo_dir.path_join("tools/.engine/%s/Godot_v%s_win64.exe" % [version, version])
	# Prefer the windowed binary so a game doesn't open with a console beside it.
	if exe.ends_with("_console.exe") and FileAccess.file_exists(exe.replace("_console.exe", ".exe")):
		exe = exe.replace("_console.exe", ".exe")
	return exe if exe != "" and FileAccess.file_exists(exe) else ""


## The Godot version the repo pins (tools/versions.json), or "" if it can't be read.
static func pinned_godot_version(repo_dir: String) -> String:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(repo_dir.path_join("tools/versions.json"))) != OK:
		return ""
	var pins = json.data
	if typeof(pins) != TYPE_DICTIONARY or typeof(pins.get("godot")) != TYPE_DICTIONARY:
		return ""
	return str(pins.godot.get("version", ""))


## What to run: {"path": exe, "args": [...]}, or {} when this copy can't start.
static func launch_command(game: Dictionary, use_dev: bool, godot_exe: String) -> Dictionary:
	if use_dev:
		var dev_dir: String = game.get("dev_dir", "")
		if dev_dir == "" or godot_exe == "":
			return {}
		return {"path": godot_exe, "args": PackedStringArray(["--path", dev_dir])}
	var install_dir: String = game.get("install_dir", "")
	var exe_name: String = game.get("exe", "")
	if install_dir == "" or exe_name == "":
		return {}
	var exe := install_dir.path_join(exe_name)
	if not FileAccess.file_exists(exe):
		return {}
	return {"path": exe, "args": PackedStringArray()}


static func _subdirs(root: String) -> Array:
	var dirs := []
	if root == "" or not DirAccess.dir_exists_absolute(root):
		return dirs
	for name in DirAccess.get_directories_at(root):
		if not name.begins_with("."):
			dirs.append(root.path_join(name))
	return dirs
