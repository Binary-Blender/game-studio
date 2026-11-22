extends RefCounted
## Reads Boomtown's data files (data/*.json) once and hands out the parsed copies.
## The formats are described at the top of each file and in docs/architecture.md.

static var _cache := {}


static func buildings() -> Dictionary:
	return _load("res://data/buildings.json")


static func levels() -> Array:
	return _load("res://data/levels.json").get("levels", [])


## The endless mode's settings (its map is made by scripts/city/mapgen.gd).
static func endless() -> Dictionary:
	return _load("res://data/levels.json").get("endless", {})


## The level at a 0-based index, or {} if there isn't one.
static func level(index: int) -> Dictionary:
	var all := levels()
	return all[index] if index >= 0 and index < all.size() else {}


static func _load(path: String) -> Dictionary:
	if not _cache.has(path):
		var json := JSON.new()
		var data = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
		if typeof(data) != TYPE_DICTIONARY:
			push_error("%s is missing or isn't a JSON object" % path)
			data = {}
		_cache[path] = data
	return _cache[path]
