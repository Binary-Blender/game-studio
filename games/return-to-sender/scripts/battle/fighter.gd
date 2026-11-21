extends Node3D
## One combatant on the battle stage: a cut-paper card, frame-animated from an
## art strip (or a labelled placeholder card while the art doesn't exist), plus
## its battle numbers. battle.gd drives it.

const PAPER := Color("ece2cb")
const INK := Color("201a15")

var id := ""                 # robot id or enemy id
var display_name := ""
var is_enemy := false
var data := {}               # the robot's or enemy's data entry
var max_hp := 1
var hp := 1
var base_power := 0
var base_plating := 0
var speed := 0
var heat := 0
var heat_cap := 10
var statuses := {}           # status -> turns left
var overheated := false
var supercharged := false
var reassembled := false
var phase := 1
var moves: Array = []        # enemies: the current move list
var pending_move := {}       # enemies: a telegraphed move that fires next turn
var creep := 0               # mannequins: steps taken toward the party while unwatched
var pocketed := false        # Pick's Snatch already emptied its pockets
var stripped_part := false   # Pick's Strip already took its part
var stripped_chip := false   # its chip is gone (Strip or Sign for It)
var dug_in := false          # trench enemies: double Plating, no Snatch, until flushed out
var schedule: Array = []     # Fire Control: move names it works through in order
var step := 0                # where it is in that schedule
var home := Vector3.ZERO
var height := 1.5
var width := 1.0

var card: MeshInstance3D
var _material: StandardMaterial3D
var _frames := 1
var _fps := 8.0
var _base_fps := 8.0
var _anim_fps := {}
var _anims := {}
var _range := [0, 0]
var _loop := true
var _frame := 0
var _clock := 0.0
var _mirrored := false
var _idle_t := 0.0


func alive() -> bool:
	return hp > 0


func power() -> int:
	var value := base_power
	if statuses.has("boosted"):
		value += 2
	if statuses.has("distracted"):
		value -= 1
	return maxi(0, value)


func plating() -> int:
	var value := base_plating * (2 if dug_in else 1)
	if statuses.has("rusted"):
		value -= 1
	if statuses.has("exposed"):
		value -= 2
	if statuses.has("submerged"):
		value += 3
	return maxi(0, value)


## Mannequins: close enough to grab on their next unwatched turn.
func in_reach() -> bool:
	return data.has("creeps") and creep >= int(data.get("creeps", 1))


## Builds the card. Art faces right; enemies pass mirrored = true.
func build(art_name: String, fallback_height: float, mirrored: bool, tint: Color) -> void:
	_mirrored = mirrored
	var info: Dictionary = DB.art(art_name)
	var file := str(info.get("file", ""))
	var texture: Texture2D = null
	if file != "" and ResourceLoader.exists(file):
		texture = load(file)
	height = float(info.get("height", fallback_height))
	# Data heights name the robot itself; rendered frames carry headroom above it.
	if info.has("model_height") and fallback_height > 0.0:
		height = float(info.height) * fallback_height / float(info.model_height)

	_material = StandardMaterial3D.new()
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = 1.0
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_material.alpha_scissor_threshold = 0.5
	_material.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var label: Label3D = null
	if texture:
		_frames = maxi(1, int(info.get("frames", 1)))
		_base_fps = float(info.get("fps", 8))
		_fps = _base_fps
		_anim_fps = info.get("anim_fps", {})
		_anims = info.get("anims", {})
		width = height * (texture.get_width() / float(_frames)) / texture.get_height()
		_material.albedo_texture = texture
	else:
		# Placeholder: a coloured card with the name on it, until the art lands.
		width = height * 0.68
		_material.albedo_texture = _placeholder(tint)
		label = Label3D.new()
		label.text = display_name.replace(" ", "\n")
		label.font_size = 64
		label.pixel_size = height / 900.0
		label.modulate = PAPER
		label.outline_modulate = INK
		label.outline_size = 12
		label.position = Vector3(0, height * 0.55, 0.02)

	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	# Rendered strips leave a little room under the feet (manifest "ground_px"); plant them.
	var sink := 0.0
	if texture:
		sink = height * float(info.get("ground_px", 0)) / texture.get_height()
	quad.center_offset = Vector3(0, height / 2.0 - sink, 0)
	card = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = _material
	add_child(card)
	if label:
		card.add_child(label)
	play("idle")


func play(anim_name: String, loop := true) -> void:
	var span = _anims.get(anim_name, _anims.get("idle", [0, 0]))
	_range = [int(span[0]), int(span[1])]
	_fps = float(_anim_fps.get(anim_name, _base_fps))
	_loop = loop
	_frame = _range[0]
	_clock = 0.0
	_apply_frame()


func has_anim(anim_name: String) -> bool:
	return _anims.has(anim_name)


func _process(delta: float) -> void:
	# A gentle breathing sway so even single-frame art feels alive.
	_idle_t += delta
	if card and alive() and card.rotation.x == 0.0:
		card.scale.y = 1.0 + sin(_idle_t * 2.2 + float(get_index())) * 0.012
	if _range[1] == _range[0]:
		return
	_clock += delta
	if _clock < 1.0 / _fps:
		return
	_clock = 0.0
	_frame += 1
	if _frame > _range[1]:
		if _loop:
			_frame = _range[0]
		else:
			play("idle")
			return
	_apply_frame()


func _apply_frame() -> void:
	if _material == null:
		return
	var f := float(_frames)
	if _mirrored:
		_material.uv1_scale = Vector3(-1.0 / f, 1, 1)
		_material.uv1_offset = Vector3((_frame + 1) / f, 0, 0)
	else:
		_material.uv1_scale = Vector3(1.0 / f, 1, 1)
		_material.uv1_offset = Vector3(_frame / f, 0, 0)


# --- motion (each returns its Tween so the battle can wait on it) ----------------

## A paper flutter when hit: squash edge-on and back, rocked by the blow.
func flutter() -> Tween:
	if has_anim("hurt"):
		play("hurt", false)
	var tween := create_tween()
	tween.tween_property(card, "scale:x", 0.35, 0.06)
	tween.parallel().tween_property(card, "rotation:z", 0.18 * (1 if is_enemy else -1), 0.06)
	tween.tween_property(card, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(card, "rotation:z", 0.0, 0.16)
	return tween


## Falls over backwards like a card knocked flat.
func fall(instant := false) -> Tween:
	var tween := create_tween()
	if instant:
		card.rotation.x = -PI / 2.0
		return tween
	tween.tween_property(card, "rotation:x", -PI / 2.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween


func rise() -> Tween:
	var tween := create_tween()
	tween.tween_property(card, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween


## Spins edge-on and floats away: a signed-for, delivered enemy.
func deliver() -> Tween:
	var tween := create_tween()
	tween.tween_property(card, "scale:x", 0.0, 0.25)
	tween.parallel().tween_property(self, "position:y", 1.5, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): visible = false)
	return tween


func hop() -> Tween:
	var tween := create_tween()
	tween.tween_property(self, "position:y", 0.45, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween


static func _placeholder(tint: Color) -> Texture2D:
	var image := Image.create(68, 100, false, Image.FORMAT_RGBA8)
	image.fill(PAPER)
	image.fill_rect(Rect2i(5, 5, 58, 90), tint)
	image.fill_rect(Rect2i(5, 80, 58, 15), tint.darkened(0.3))
	return ImageTexture.create_from_image(image)
