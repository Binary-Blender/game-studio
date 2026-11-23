extends RefCounted
## Iron East's data files (data/map.json and data/rules.json), read once.

static var _map := {}
static var _rules := {}


static func map() -> Dictionary:
	if _map.is_empty():
		_map = _load("res://data/map.json")
	return _map


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = _load("res://data/rules.json")
	return _rules


static func _load(file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		push_error("Can't read %s" % file)
		return {}
	return json.data
