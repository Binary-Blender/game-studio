extends RefCounted
## Rustline's data: the rules (data/rules.json), the maps (data/maps/*.json) and the
## campaign (data/campaign.json), read once; the skirmish's choices (docs/skirmish.md) and
## its maps, made from a seed by scripts/rules/mapgen.gd. Tests may point `campaign_path`
## at a fixture (then call forget_campaign()).

static var campaign_path := "res://data/campaign.json"
const MAPGEN_PATH := "res://scripts/rules/mapgen.gd"
const Mapgen := preload("res://scripts/rules/mapgen.gd")

## The skirmish's map sizes (then the classic map, Outpost), in the order the screen shows
## them, with their par rounds for the score.
const SKIRMISH_SIZES := ["small", "medium", "large", "outpost"]
const SKIRMISH_PAR := {"small": 12, "medium": 16, "large": 20, "outpost": 14}
const SKIRMISH_DIMS := {"small": 12, "medium": 16, "large": 20, "outpost": 14}
const SKIRMISH_STYLES := ["river", "ridges", "ruins", "mixed"]
## The skirmish's themes (the map's "theme" key; the ground is the same in each) with the
## names the screen shows, and the enemy commanders on offer (0.8).
const SKIRMISH_THEMES := ["rust", "city", "frost"]
const THEME_NAMES := {"rust": "Frontier", "city": "City", "frost": "Frost"}
const SKIRMISH_ENEMIES := ["grist", "sable", "marrow"]
## The enemy's difficulty: the AI's caution, the enemy commander's rank, the score factor.
const DIFFICULTIES := ["calm", "standard", "hard"]
const DIFFICULTY := {
	"calm": {"name": "Calm", "caution": 0.8, "rank": 1, "factor": 0.6},
	"standard": {"name": "Standard", "caution": 0.6, "rank": 1, "factor": 1.0},
	"hard": {"name": "Hard", "caution": 0.45, "rank": 2, "factor": 1.5},
}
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


## A skirmish's map: Outpost from its file (always rust), else made from the seed (the
## same seed, size and style always make the same map) and drawn in `theme` (only the
## map's "theme" key: the ground, and its digest, are the same in every theme).
static func skirmish_map(map_seed: int, size: String, style: String, theme := "rust") -> Dictionary:
	if size == "outpost" or not size in SKIRMISH_SIZES:
		return map("outpost")
	var out := Mapgen.generate(map_seed, size, style)
	out["theme"] = skirmish_theme(theme)
	return out


## A known skirmish theme ("rust" for anything else).
static func skirmish_theme(id: Variant) -> String:
	return str(id) if str(id) in SKIRMISH_THEMES else "rust"


## A known skirmish enemy ("grist" for anything else: saves from before 0.8).
static func skirmish_enemy(id: Variant) -> String:
	return str(id) if str(id) in SKIRMISH_ENEMIES else "grist"


## "Medium river", "Outpost": a skirmish's map in words.
static func skirmish_title(settings: Dictionary) -> String:
	var size := str(settings.get("size", "outpost"))
	if size == "outpost":
		return "Outpost"
	return "%s %s" % [size.capitalize(), str(settings.get("style", "")).to_lower()]


## A difficulty's numbers (Standard's for one that isn't known).
static func difficulty(id: String) -> Dictionary:
	return DIFFICULTY.get(id, DIFFICULTY.standard)


static func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("Couldn't read %s" % path)
		return {}
	return json.data
