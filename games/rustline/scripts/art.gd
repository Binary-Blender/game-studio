extends RefCounted
## The Blender-rendered sprites (made by art_src/robots.py and art_src/structures.py),
## read from each folder's manifest.json once. Without the art (a fresh checkout before
## rendering), the board falls back to its code-drawn shapes.

const UNITS := "res://art/units/"
const STRUCTURES := "res://art/structures/"

static var _manifests := {}
static var _textures := {}


static func manifest(dir: String) -> Dictionary:
	if not _manifests.has(dir):
		var json := JSON.new()
		var text := FileAccess.get_file_as_string(dir + "manifest.json")
		_manifests[dir] = json.data if text != "" and json.parse(text) == OK and json.data is Dictionary else {}
	return _manifests[dir]


## A robot's sprite facing `heading` on screen (0-3: k x 90 degrees from the view's +x
## toward its +y), or {} without art: {"texture", "top", "anchor", "scale_px"}.
static func unit(type: String, side: int, heading: int) -> Dictionary:
	var m := manifest(UNITS)
	var sides: Array = m.get("units", {}).get(type, [])
	if sides.size() <= side:
		return {}
	var entry: Dictionary = sides[side]
	var k := posmod(heading, entry.files.size())
	return _sprite(UNITS, m, str(entry.files[k]), float(entry.top[k]))


## The sprite type for a unit of `type` led by commander `commander_id` (battle.commanders
## [side]): a commander draws as "commander_<id>" when that has art, else as "commander".
static func unit_type(type: String, commander_id: String) -> String:
	if type == "commander" and commander_id != "" and manifest(UNITS).get("units", {}).has("commander_" + commander_id):
		return "commander_" + commander_id
	return type


## A robot's picture for a button: its sprite cropped to the robot (heading 1, three-
## quarters on), or null without art.
static func unit_icon(type: String, side: int) -> Texture2D:
	var sprite := unit(type, side, 1)
	if sprite.is_empty():
		return null
	var top := float(sprite.top)
	var anchor: Vector2 = sprite.anchor
	var icon := AtlasTexture.new()
	icon.atlas = sprite.texture
	var h := top + 34.0
	icon.region = Rect2(anchor.x - h * 0.5, anchor.y - top - 8.0, h, h)
	return icon


## True when `kind` has structure art (the board's themed scenery: "ruins_city",
## "yard_frost").
static func has_structure(kind: String) -> bool:
	return not manifest(STRUCTURES).get("structures", {}).get(kind, []).is_empty()


## A structure's sprite (a building, ruins) seen from view turn `turn`, or {}:
## {"texture", "top", "anchor", "half_tile_px", "flag", "star"}. `pick` chooses among
## its designs.
static func structure(kind: String, turn: int, pick := 0) -> Dictionary:
	var m := manifest(STRUCTURES)
	var designs: Array = m.get("structures", {}).get(kind, [])
	if designs.is_empty():
		return {}
	var design: Dictionary = designs[posmod(pick, designs.size())]
	var k := posmod(turn, design.files.size())
	var out := _sprite(STRUCTURES, m, str(design.files[k]), float(design.top[k]))
	# Where the owner's flag and the HQ star go, in px from the anchor (INF: none).
	for key: String in ["flag", "star"]:
		out[key] = Vector2(design[key][k][0], design[key][k][1]) if design.has(key) else Vector2.INF
	return out


static func _sprite(dir: String, m: Dictionary, file: String, top: float) -> Dictionary:
	if not _textures.has(dir + file):
		_textures[dir + file] = load(dir + file)
	return {
		"texture": _textures[dir + file],
		"top": top,
		"anchor": Vector2(m.anchor[0], m.anchor[1]),
		"half_tile_px": float(m.half_tile_px),
	}


## Loads every texture now, so none loads mid-battle (a first load can cost a frame).
static func warm() -> void:
	var m := manifest(UNITS)
	for type: String in m.get("units", {}):
		for entry: Dictionary in m.units[type]:
			for file: String in entry.files:
				if not _textures.has(UNITS + file):
					_textures[UNITS + file] = load(UNITS + file)
	m = manifest(STRUCTURES)
	for kind: String in m.get("structures", {}):
		for design: Dictionary in m.structures[kind]:
			for file: String in design.files:
				if not _textures.has(STRUCTURES + file):
					_textures[STRUCTURES + file] = load(STRUCTURES + file)
