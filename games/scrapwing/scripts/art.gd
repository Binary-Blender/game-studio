extends RefCounted
## Scrapwing's rendered art (art_src/ makes it, art/ holds it): the sprites listed in
## art/sprites/manifest.json and each stage's ground slices. Sprites are rendered at
## 1.5x their size on the playfield so they stay sharp fullscreen at 1080p; `size()` is
## the size to draw them at, in playfield units. Missing art comes back null and the
## field draws a plain shape instead, so the game runs before every sprite exists.

const MANIFEST := "res://art/sprites/manifest.json"
const SCALE := 1.5

static var _manifest := {}
static var _tex := {}


static func manifest() -> Dictionary:
	if _manifest.is_empty() and FileAccess.file_exists(MANIFEST):
		var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		_manifest = data.get("sprites", {}) if data is Dictionary else {}
	return _manifest


static func has(id: String) -> bool:
	return manifest().has(id)


static func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		var entry: Dictionary = manifest().get(id, {})
		var path := "res://art/sprites/%s" % str(entry.get("file", id + ".png"))
		_tex[id] = load(path) if not entry.is_empty() and ResourceLoader.exists(path) else null
	return _tex[id]


## Frames in the sprite's strip (the player's ship has its banking frames side by side).
static func frames(id: String) -> int:
	return int(manifest().get(id, {}).get("frames", 1))


## One frame's size on the playfield.
static func size(id: String) -> Vector2:
	var t := tex(id)
	if t == null:
		return Vector2(40, 40)
	return Vector2(t.get_width() / float(frames(id)), t.get_height()) / SCALE


static func ground(stage_art: String, index: int) -> Texture2D:
	var key := "ground/%s/%d" % [stage_art, index]
	if not _tex.has(key):
		var path := "res://art/ground/%s/slice_%02d.png" % [stage_art, index]
		_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex[key]


## Loads everything up front, so nothing loads mid-stage.
static func warm(stage_art := "scrap_coast", slices := 19) -> void:
	for id: String in manifest():
		tex(id)
	for i in slices:
		ground(stage_art, i)
