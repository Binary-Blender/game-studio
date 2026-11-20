extends Node3D
## One art piece in the world, by art name: looks it up in the art manifests
## (DB.art), falls back to the prototype SVGs in res://art/, and otherwise
## shows a labelled paper placeholder so content can name art before it exists.
## Plays sprite-strip animations from the manifest's frames/fps/anims.

const Cutout := preload("res://scripts/world/cutout.gd")

## Manifest names the prototype SVGs answer to.
const SVG_ALIASES := {"sign_depot": "sign"}
const PAPER := Color("ece2cb")
const INK := Color("201a15")

static var _placeholder_texture: Texture2D

var art_name := ""
var mesh: MeshInstance3D
var height := 1.6
var width := 1.0
var frames := 1
var fps := 10.0
var anim_fps := {}   # per-animation speed overrides from the manifest
var _play_fps := 10.0
var anims := {}
var anim := ""
var mirrored := false
var placeholder := false

var _first := 0
var _last := 0
var _frame := 0
var _clock := 0.0


## Builds the card. Returns false when there was no art (a placeholder was made,
## or nothing at all if allow_placeholder is false).
func setup(name: String, height_override := 0.0, default_height := 1.6, shaded := true,
		soft := false, fog := true, allow_placeholder := true) -> bool:
	art_name = name
	var info: Dictionary = DB.art(name) if name != "" else {}
	var texture: Texture2D = null
	var file: String = info.get("file", "")
	if file != "" and ResourceLoader.exists(file):
		texture = load(file)
	if texture == null and name != "":
		var svg := "res://art/%s.svg" % SVG_ALIASES.get(name, name)
		if ResourceLoader.exists(svg):
			texture = load(svg)
			info = {}
	height = float(info.get("height", default_height))
	if height_override > 0.0:
		height = height_override
		# An override names the robot's own height; rendered frames carry headroom above it.
		if info.has("model_height"):
			height = float(info.height) * height_override / float(info.model_height)
	if texture == null:
		if allow_placeholder:
			_make_placeholder(name, shaded)
		return false
	frames = maxi(1, int(info.get("frames", 1)))
	fps = float(info.get("fps", 10.0))
	anims = info.get("anims", {})
	anim_fps = info.get("anim_fps", {})
	mesh = Cutout.make(texture, height, shaded, soft, fog, frames)
	# Rendered strips leave a little room under the feet (manifest "ground_px"); plant them.
	(mesh.mesh as QuadMesh).center_offset.y -= height * float(info.get("ground_px", 0)) / texture.get_height()
	width = (mesh.mesh as QuadMesh).size.x
	add_child(mesh)
	play("idle")
	return true


## Loops an animation from the manifest. "walk" on a strip without anims plays
## the whole strip; anything missing shows frame 0. Same name = no restart.
func play(name: String) -> void:
	if name == anim or mesh == null:
		return
	anim = name
	_play_fps = float(anim_fps.get(name, fps))
	if anims.has(name):
		var span: Array = anims[name]
		_first = int(span[0])
		_last = int(span[1])
	elif name == "walk" and frames > 1 and anims.is_empty():
		_first = 0
		_last = frames - 1
	else:
		_first = 0
		_last = 0
	_frame = _first
	_clock = 0.0
	Cutout.set_frame(mesh, _frame)


func has_anim(name: String) -> bool:
	return anims.has(name) or (name == "walk" and frames > 1)


func set_mirrored(value: bool) -> void:
	mirrored = value
	if mesh:
		Cutout.set_mirrored(mesh, value)


## 0 = opaque, 1 = invisible (used to fade pieces in and out).
func set_fade(amount: float) -> void:
	if mesh:
		mesh.transparency = amount


func _process(delta: float) -> void:
	if mesh == null or _last <= _first:
		return
	_clock += delta
	var step := 1.0 / maxf(_play_fps, 1.0)
	while _clock >= step:
		_clock -= step
		_frame = _first if _frame >= _last else _frame + 1
		Cutout.set_frame(mesh, _frame)


func _make_placeholder(name: String, shaded: bool) -> void:
	placeholder = true
	if _placeholder_texture == null:
		var image := Image.create(64, 96, false, Image.FORMAT_RGBA8)
		image.fill(PAPER.darkened(0.05))
		for x in 64:
			for y in 96:
				if x < 3 or y < 3 or x > 60 or y > 92:
					image.set_pixel(x, y, INK.lightened(0.3))
		_placeholder_texture = ImageTexture.create_from_image(image)
	mesh = Cutout.make(_placeholder_texture, height, shaded)
	width = (mesh.mesh as QuadMesh).size.x
	add_child(mesh)
	var label := Label3D.new()
	label.text = name.replace("_", "\n") if name != "" else "?"
	label.font_size = 48
	label.pixel_size = height / 520.0
	label.modulate = INK
	label.outline_size = 0
	label.position = Vector3(0, height * 0.55, 0.02)
	label.double_sided = true
	add_child(label)
