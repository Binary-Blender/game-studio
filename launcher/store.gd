extends RefCounted
## Arcade's store, minus the network: reads the catalog, works out what's new, and
## unpacks a downloaded game into the library. No UI and no downloads in here, so the
## tests can drive it directly. shop.gd does the downloading.

const Library := preload("res://library.gd")

## The list of games lives in the repo; the downloads are its GitHub releases.
const CATALOG_URL := "https://raw.githubusercontent.com/Binary-Blender/game-studio/main/catalog.json"
const SOURCES := [
	"https://github.com/Binary-Blender/game-studio/releases/download/",
	"https://raw.githubusercontent.com/Binary-Blender/game-studio/",
]
const FORMAT := 1
const MAX_DOWNLOAD := 1900000000   # Godot keeps a download's size in 31 bits

const _INCOMING := ".incoming-"   # being unpacked
const _OLD := ".old-"             # the version being replaced; put back if we crash
const _GONE := ".gone-"           # being uninstalled


## {"arcade": entry or {}, "games": [entries]}; {} if this isn't a catalog we can read.
## One bad entry is skipped, so it never hides the rest.
static func parse_catalog(text: String, sources: Array = SOURCES) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = json.data
	if int(data.get("format", 0)) != FORMAT or typeof(data.get("games")) != TYPE_ARRAY:
		return {}
	var out := {"arcade": {}, "games": []}
	if typeof(data.get("arcade")) == TYPE_DICTIONARY:
		out.arcade = _download(data.arcade, sources)
	for raw in data.games:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var game := Library.parse_manifest(JSON.stringify(raw))
		var download := _download(raw, sources)
		if game.is_empty() or download.is_empty():
			continue
		game.merge(download, true)
		game["cover_url"] = str(raw.get("cover_url", ""))
		if not _allowed(game.cover_url, sources):
			game.cover_url = ""
		out.games.append(game)
	return out


## The part of an entry that says what to fetch, or {} if any of it is wrong.
static func _download(raw: Dictionary, sources: Array) -> Dictionary:
	var sha := str(raw.get("sha256", "")).to_lower()
	var size := int(raw.get("size", 0))
	var version := str(raw.get("version", ""))
	if not _allowed(str(raw.get("url", "")), sources) or version_parts(version).is_empty():
		return {}
	if sha.length() != 64 or not sha.is_valid_hex_number() or size <= 0 or size > MAX_DOWNLOAD:
		return {}
	return {"url": str(raw.url), "sha256": sha, "size": size, "version": version,
		"unpacked": maxi(int(raw.get("unpacked", 0)), size)}


static func _allowed(url: String, sources: Array) -> bool:
	if ".." in url:
		return false
	return sources.any(func(source: String): return url.begins_with(source))


## "1.10.0" -> [1, 10, 0]; [] if it isn't MAJOR.MINOR.PATCH.
static func version_parts(version: String) -> Array:
	var parts := version.split(".")
	if parts.size() != 3:
		return []
	var out := []
	for part in parts:
		if not part.is_valid_int() or part.length() > 6 or int(part) < 0:
			return []
		out.append(int(part))
	return out


static func is_newer(candidate: String, than: String) -> bool:
	var a := version_parts(candidate)
	var b := version_parts(than)
	if a.is_empty():
		return false
	return b.is_empty() or a > b


## Adds "store" (the catalog entry, or {}) to every game found on this PC, then the
## catalog's other games as cards of their own.
static func merge(games: Array, catalog: Dictionary, covers_dir: String) -> Array:
	var waiting := {}
	for entry: Dictionary in catalog.get("games", []):
		waiting[entry.id] = entry
	var out := []
	for game: Dictionary in games:
		game["store"] = waiting.get(game.id, {})
		waiting.erase(game.id)
		out.append(game)
	for entry: Dictionary in waiting.values():
		var game := entry.duplicate()
		game["install_dir"] = ""
		game["dev_dir"] = ""
		game["cover_path"] = cover_path(entry, covers_dir)
		game["store"] = entry
		out.append(game)
	out.sort_custom(func(a, b): return a.title.naturalnocasecmp_to(b.title) < 0)
	return out


static func cover_path(entry: Dictionary, covers_dir: String) -> String:
	return covers_dir.path_join("%s-%s.png" % [entry.id, entry.version])


static func has_update(game: Dictionary) -> bool:
	var entry: Dictionary = game.get("store", {})
	return game.install_dir != "" and not entry.is_empty() and is_newer(entry.version, game.version)


## True if the file is exactly the one the catalog promised.
static func verify(path: String, size: int, sha256: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() != size:
		return false
	file.close()
	return FileAccess.get_sha256(path) == sha256


## Unpacks a verified zip into <library>/<id>, replacing what was there only once the new
## copy is complete. "" on success, else why not, in words for the player.
static func install_zip(zip_path: String, entry: Dictionary, library_dir: String) -> String:
	var id: String = entry.id
	var incoming := library_dir.path_join(_INCOMING + id)
	_remove_dir(incoming)
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		return "The download can't be opened."
	if DirAccess.make_dir_recursive_absolute(incoming) != OK:
		reader.close()
		return "Arcade can't write to %s." % library_dir
	var problem := _unpack(reader, id, incoming)
	reader.close()
	if problem == "":
		var manifest := Library.read_manifest(incoming)
		if manifest.get("id", "") != id or manifest.get("version", "") != entry.version \
				or manifest.get("exe", "") == "" or not FileAccess.file_exists(incoming.path_join(manifest.exe)):
			problem = "The download isn't %s %s." % [entry.title, entry.version]
	if problem == "":
		problem = _swap_in(incoming, id, entry.title, library_dir)
	_remove_dir(incoming)
	return problem


## A release zip is one folder, named after the game, with plain files in it. Anything
## else (a deeper path, "..", a drive letter) is refused, so nothing lands elsewhere.
static func _unpack(reader: ZIPReader, id: String, into: String) -> String:
	for path in reader.get_files():
		if path.ends_with("/"):
			continue
		var name := path.trim_prefix(id + "/")
		if not path.begins_with(id + "/") or not name.is_valid_filename() or name.begins_with("."):
			return "The download has files Arcade didn't expect."
		var data := reader.read_file(path)
		var file := FileAccess.open(into.path_join(name), FileAccess.WRITE)
		if file == null or not file.store_buffer(data):
			return "Arcade couldn't write %s. Is the disk full?" % name
		file.flush()
		if file.get_error() != OK:
			return "Arcade couldn't write %s. Is the disk full?" % name
		file.close()
	return ""


static func _swap_in(incoming: String, id: String, title: String, library_dir: String) -> String:
	var home := library_dir.path_join(id)
	var old := library_dir.path_join(_OLD + id)
	_remove_dir(old)
	# Windows won't rename a folder while a program in it is running.
	if DirAccess.dir_exists_absolute(home) and DirAccess.rename_absolute(home, old) != OK:
		return "Close %s to finish updating it." % title
	if DirAccess.rename_absolute(incoming, home) != OK:
		if DirAccess.dir_exists_absolute(old):
			DirAccess.rename_absolute(old, home)
		return "Windows wouldn't let Arcade install %s." % title
	_remove_dir(old)
	return ""


## Removes the game's program files. Its saves live elsewhere and are never touched.
static func uninstall(id: String, library_dir: String) -> bool:
	var home := library_dir.path_join(id)
	var gone := library_dir.path_join(_GONE + id)
	_remove_dir(gone)
	if not DirAccess.dir_exists_absolute(home) or DirAccess.rename_absolute(home, gone) != OK:
		return false
	_remove_dir(gone)
	return true


## Tidies up after a crash or power cut mid-install. Run once at start, before any install.
static func repair(library_dir: String) -> void:
	for name in folders(library_dir):
		var path := library_dir.path_join(name)
		if name.begins_with(_OLD):
			var home := library_dir.path_join(name.trim_prefix(_OLD))
			if not DirAccess.dir_exists_absolute(home):
				DirAccess.rename_absolute(path, home)
				continue
		if name.begins_with(_OLD) or name.begins_with(_INCOMING) or name.begins_with(_GONE):
			_remove_dir(path)


## Every folder in a folder, dot-folders included (get_directories_at leaves those out on Linux).
static func folders(path: String) -> PackedStringArray:
	var dir := DirAccess.open(path)
	if dir == null:
		return []
	dir.include_hidden = true
	return dir.get_directories()


static func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_files():
		dir.remove(name)
	for name in dir.get_directories():
		if dir.is_link(name):
			dir.remove(name)   # the link, never what it points at
		else:
			_remove_dir(path.path_join(name))
	DirAccess.remove_absolute(path)
