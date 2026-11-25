extends RefCounted
## Rustline's data: the rules (data/rules.json) and the maps (data/maps/*.json), read once.

static var _rules := {}
static var _maps := {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = _read("res://data/rules.json")
	return _rules


static func map(id: String) -> Dictionary:
	if not _maps.has(id):
		_maps[id] = _read("res://data/maps/%s.json" % id)
	return _maps[id]


static func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("Couldn't read %s" % path)
		return {}
	return json.data
