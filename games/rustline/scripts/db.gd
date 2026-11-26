extends RefCounted
## Rustline's data: the rules (data/rules.json), the maps (data/maps/*.json) and the
## campaign (data/campaign.json), read once. Tests may point `campaign_path` at a fixture
## (then call forget_campaign()).

static var campaign_path := "res://data/campaign.json"
static var _rules := {}
static var _maps := {}
static var _campaign := {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = _read("res://data/rules.json")
	return _rules


static func map(id: String) -> Dictionary:
	if not _maps.has(id):
		_maps[id] = _read("res://data/maps/%s.json" % id)
	return _maps[id]


## The campaign: {"start_commanders": [...], "acts": [{id, title, about, missions: [...]}]}
## (no acts when the file is missing).
static func campaign() -> Dictionary:
	if _campaign.is_empty():
		_campaign = _read(campaign_path) if FileAccess.file_exists(campaign_path) else {}
		if not _campaign.get("acts") is Array:
			_campaign["acts"] = []
		if not _campaign.get("start_commanders") is Array:
			_campaign["start_commanders"] = ["vell"]
	return _campaign


static func forget_campaign() -> void:
	_campaign = {}


## Every mission in play order, with the index of its act: [{"act": i, "mission": {...}}].
static func missions() -> Array:
	var out := []
	var acts: Array = campaign().acts
	for a in acts.size():
		for m: Dictionary in acts[a].get("missions", []):
			out.append({"act": a, "mission": m})
	return out


## A mission by id ({} when there's none).
static func mission(id: String) -> Dictionary:
	for entry: Dictionary in missions():
		if str(entry.mission.id) == id:
			return entry.mission
	return {}


## The index of the act holding mission `id` (-1 when none).
static func act_index(id: String) -> int:
	for entry: Dictionary in missions():
		if str(entry.mission.id) == id:
			return int(entry.act)
	return -1


## The id of the mission after `id`, or "" after the last.
static func next_mission(id: String) -> String:
	var all := missions()
	for i in all.size() - 1:
		if str(all[i].mission.id) == id:
			return str(all[i + 1].mission.id)
	return ""


## A commander's rules (name, ability, ability_name, charge, about), or {}.
static func commander(id: String) -> Dictionary:
	return rules().get("commanders", {}).get(id, {})


static func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("Couldn't read %s" % path)
		return {}
	return json.data
