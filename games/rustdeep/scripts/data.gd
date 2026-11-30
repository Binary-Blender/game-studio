extends RefCounted
## The game's data files (data/*.json), loaded once and shared. Keys starting with "_"
## are notes for people, never ids.

static var _cache := {}


static func file(name: String) -> Dictionary:
	if not _cache.has(name):
		var text := FileAccess.get_file_as_string("res://data/%s.json" % name)
		var parsed: Variant = JSON.parse_string(text)
		_cache[name] = parsed if parsed is Dictionary else {}
	return _cache[name]


static func ids(name: String) -> Array:
	return file(name).keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func chassis(id: String) -> Dictionary:
	return file("chassis")[id]


static func enemy(id: String) -> Dictionary:
	return file("enemies")[id]


static func ability(id: String) -> Dictionary:
	return file("abilities")[id]


static func room(id: String) -> Dictionary:
	return file("rooms")[id]
