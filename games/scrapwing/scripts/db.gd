extends RefCounted
## Scrapwing's data, read once from data/: tuning.json (every number), enemies.json
## (every enemy and boss) and stages/*.json (each stage's wave timeline). Code is the
## rules; this is the content (stack/00, principle 5).

const STAGE_ORDER := ["scrap_coast"]

static var _cache := {}


static func _json(path: String) -> Dictionary:
	if not _cache.has(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		_cache[path] = data if data is Dictionary else {}
	return _cache[path]


static func tuning() -> Dictionary:
	return _json("res://data/tuning.json")


static func enemies() -> Dictionary:
	return _json("res://data/enemies.json").get("enemies", {})


static func enemy(id: String) -> Dictionary:
	return enemies().get(id, {})


static func stage(id: String) -> Dictionary:
	return _json("res://data/stages/%s.json" % id)


## The stage ids in play order.
static func stages() -> Array:
	return STAGE_ORDER.duplicate()


static func difficulty(id: String) -> Dictionary:
	return tuning().difficulty.get(id, tuning().difficulty.normal)
