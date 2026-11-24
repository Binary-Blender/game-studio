extends RefCounted
## The Blender-rendered trains and station house (art/trains/, made by
## art_src/rolling_stock.py), read from art/trains/manifest.json once. Each vehicle is
## rendered at eight headings; the station house from four sides. Without the art, the
## board draws its toy trains in code.

const DIR := "res://art/trains/"
## Screen pixels per tile unit of height, per pixel of a tile's half-width (2:1 isometric:
## sqrt(2) x cos(30 degrees)).
const Z_PER_HALF := 1.2247449

static var _manifest := {}
static var _textures := {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(DIR + "manifest.json")) == OK and json.data is Dictionary:
			_manifest = json.data
	return _manifest


## True when there's art for the coach, the wagon and every locomotive in `locos`.
static func available(locos: Array) -> bool:
	var vehicles: Dictionary = manifest().get("vehicles", {})
	if not (vehicles.has("coach") and vehicles.has("wagon")):
		return false
	return locos.all(func(loco: Dictionary) -> bool: return vehicles.has(str(loco.id)))


## Which of the eight headings a direction on the board (in tiles) is nearest.
static func heading(d: Vector2) -> int:
	return posmod(roundi(atan2(d.y, d.x) / (PI / 4.0)), 8)


static func vehicle(id: String, k: int) -> Texture2D:
	var entry: Dictionary = manifest().get("vehicles", {}).get(id, {})
	if entry.is_empty():
		return null
	return _texture(entry.files[k])


## Where a locomotive's smoke leaves its stack at heading k, in sprite pixels from the
## anchor (Vector2.INF if it has none).
static func smoke(id: String, k: int) -> Vector2:
	var entry: Dictionary = manifest().get("vehicles", {}).get(id, {})
	var at: Variant = entry.get("smoke", [])[k] if entry.get("smoke", []).size() > k else null
	return Vector2(at[0], at[1]) if at is Array else Vector2.INF


static func station(side: int) -> Texture2D:
	var files: Array = manifest().get("station", {}).get("files", [])
	return _texture(files[posmod(side, files.size())]) if not files.is_empty() else null


static func anchor() -> Vector2:
	return Vector2(manifest().anchor[0], manifest().anchor[1])


static func canvas() -> Vector2:
	return Vector2(manifest().canvas[0], manifest().canvas[1])


static func half_tile_px() -> float:
	return float(manifest().get("half_tile_px", 128))


## The goods wagon's floor height, in tile units.
static func deck_z() -> float:
	return float(manifest().get("deck_z", 0.075))


static func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(DIR + file)
	return _textures[file]


## Loads every texture now, so none loads mid-game.
static func warm() -> void:
	for id: String in manifest().get("vehicles", {}):
		for file: String in _manifest.vehicles[id].files:
			_texture(file)
	for file: String in manifest().get("station", {}).get("files", []):
		_texture(file)
