extends RefCounted
## The Blender-rendered building sprites (art/buildings/, made by art_src/buildings.py),
## read from art/buildings/manifest.json once. Each zone and stage has a few designs,
## each rendered from four sides. A lot's design and facing come from its position, so
## the same street always looks the same, and turning the map shows the other sides.

const DIR := "res://art/buildings/"

static var _manifest := {}
static var _textures := {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(DIR + "manifest.json")) == OK and json.data is Dictionary:
			_manifest = json.data
	return _manifest


static func available() -> bool:
	return manifest().has("sprites")


## The sprite for a building, or {} if there's no art for it:
## {"texture", "top" (px above the anchor), "smoke" ([px from the anchor]),
##  "anchor", "canvas", "half_tile_px"}.
## `turns` is the map's turn; `cell` picks the design and the way it faces.
static func sprite(zone: String, stage: int, cell: Vector2i, turns: int) -> Dictionary:
	var m := manifest()
	var designs: Array = m.get("sprites", {}).get(zone, {}).get(str(stage), [])
	if designs.is_empty():
		return {}
	var pick := pick_for(cell)
	var design: Dictionary = designs[pick % designs.size()]
	var side := posmod(turns + pick / 7, 4)
	var file: String = design.files[side]
	if not _textures.has(file):
		_textures[file] = load(DIR + file)
	return {
		"texture": _textures[file],
		"top": float(design.top[side]),
		"smoke": design.smoke[side],
		"anchor": Vector2(m.anchor[0], m.anchor[1]),
		"canvas": Vector2(m.canvas[0], m.canvas[1]),
		"half_tile_px": float(m.half_tile_px),
	}


## Loads every building texture now, so none loads mid-game (a first-time load cost a
## 30 ms frame). Called when a level or the title starts.
static func warm() -> void:
	for zone: String in manifest().get("sprites", {}):
		for stage: String in _manifest.sprites[zone]:
			for design: Dictionary in _manifest.sprites[zone][stage]:
				for file: String in design.files:
					if not _textures.has(file):
						_textures[file] = load(DIR + file)


## A steady, well-mixed number for a cell: which design, and (divided by 7) which side faces front.
static func pick_for(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663)) % 9973
