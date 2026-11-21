extends Node
## Read-only game data. Autoloaded as `DB`.
##
## data/*.json for mechanics, data/areas/*.json and data/events/*.json for
## content, art/**/manifest.json for art. A missing file is just empty, so
## every workstream can run before the others have delivered.

var party := {}
var skills := {}
var enemies := {}
var encounters := {}
var items := {}
var parts := {}
var chips := {}
var shops := {}     # data/shops.json (battle owns it)
var config := {}
var events := {}     # event id -> Array of commands
var _areas := {}     # area id -> Dictionary
var _art := {}       # art name -> manifest entry


func _ready() -> void:
	reload()


func reload() -> void:
	party = _load("res://data/party.json")
	skills = _load("res://data/skills.json")
	enemies = _load("res://data/enemies.json")
	encounters = _load("res://data/encounters.json")
	items = _load("res://data/items.json")
	parts = _load("res://data/parts.json")
	chips = _load("res://data/chips.json")
	shops = _load("res://data/shops.json")
	config = _load("res://data/config.json")
	events = {}
	for path in _files("res://data/events"):
		events.merge(_load(path), true)
	_areas = {}
	for path in _files("res://data/areas"):
		var area := _load(path)
		if area.has("id"):
			_areas[area.id] = area
	_art = {}
	for dir in ["res://art/characters", "res://art/environments", "res://art/ui"]:
		_art.merge(_load(dir.path_join("manifest.json")), true)


func area(id: String) -> Dictionary:
	return _areas.get(id, {})


func area_ids() -> Array:
	return _areas.keys()


func event(id: String) -> Array:
	return events.get(id, [])


## The manifest entry for an art name ({"file", "height", "frames", ...}), or {}.
func art(name: String) -> Dictionary:
	return _art.get(name, {})


## Where an id lives: "item", "part", "chip" or "" (for give/take commands).
func kind_of(id: String) -> String:
	if items.has(id):
		return "item"
	if parts.has(id):
		return "part"
	if chips.has(id):
		return "chip"
	return ""


func _files(dir: String) -> Array:
	var found := []
	if not DirAccess.dir_exists_absolute(dir):
		return found
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".json"):
			found.append(dir.path_join(name))
	found.sort()
	return found


func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("DB: %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}
