extends CanvasLayer
## The talk box: a paper note at the bottom of the screen with the speaker's
## portrait, a typewriter line and, when asked, a list of choices.
##   await box.say("HOWIE", "Text")             # waits for the player
##   var picked: int = await box.choose(["Yes", "No"])
## Portraits: art "<speaker>_portrait", else the speaker's own sprite.

signal advanced
signal chosen(index: int)

const CHARS_PER_SECOND := 48.0
const PAPER := Color("ece2cb")
const INK := Color("201a15")
const SPEAKER_COLORS := {
	"STAMP": Color("2f6283"), "HOWIE": Color("56602c"), "MERCY": Color("a3312a"),
	"SIGN": Color("6b5a48"), "SIGNAL": Color("2f6b6b"), "PRIM": Color("6b3a6b"),
	"GRADER": Color("8a6a1a"), "LOLLIPOP": Color("b0702a"), "RECLAIMER": Color("8a1f1f"),
}
const DEFAULT_SPEAKER := Color("9a3f24")

## Tests: lines finish at once and choices pick auto_choice.
var auto := false
var auto_choice := 0
## Recordings: advance by itself this many seconds after a line has typed out.
var auto_delay := 0.0

var _panel: PanelContainer
var _portrait_box: PanelContainer
var _portrait: TextureRect
var _speaker: Label
var _text: Label
var _more: Label
var _choices: VBoxContainer
var _shown := 0.0
var _waiting := false
var _choosing := false
var _opened_frame := -1
var _hold := 0.0
var _blip := 0


## Above the HUD (20), whose fade-to-black must never hide what is being said:
## the opening plays its first lines over black. Below the pause menu (50).
const LAYER := 30


func _ready() -> void:
	layer = LAYER
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	var bold: SystemFont = font.duplicate()
	bold.font_weight = 700

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -450
	_panel.offset_right = 450
	_panel.offset_top = -200
	_panel.offset_bottom = -34
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.add_theme_stylebox_override("panel", _paper_box(PAPER, 3, Vector2(6, 7), 20))
	add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_panel.add_child(row)
	_portrait_box = PanelContainer.new()
	_portrait_box.custom_minimum_size = Vector2(124, 124)
	_portrait_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait_box.add_theme_stylebox_override("panel", _paper_box(PAPER.darkened(0.12), 2, Vector2(3, 3), 4))
	row.add_child(_portrait_box)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_box.add_child(_portrait)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	row.add_child(column)
	_speaker = _make_label(bold, 19, DEFAULT_SPEAKER)
	column.add_child(_speaker)
	_text = _make_label(font, 22, INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(0, 62)
	column.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 2)
	column.add_child(_choices)
	_more = _make_label(bold, 14, DEFAULT_SPEAKER)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_more)
	visible = false


## Puts the box along the top edge (true) or the bottom (false).
func set_at_top(top: bool) -> void:
	if top:
		_panel.anchor_top = 0.0
		_panel.anchor_bottom = 0.0
		_panel.offset_top = 34
		_panel.offset_bottom = 200
		_panel.grow_vertical = Control.GROW_DIRECTION_END
	else:
		_panel.anchor_top = 1.0
		_panel.anchor_bottom = 1.0
		_panel.offset_top = -200
		_panel.offset_bottom = -34
		_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	_waiting = false


## Shows one line and waits until the player moves on.
func say(speaker: String, text: String, portrait := "") -> void:
	_show_line(speaker, text, portrait)
	if auto:
		_text.visible_ratio = 1.0
		await get_tree().process_frame
		return
	_waiting = true
	await advanced
	_waiting = false


## Lists options under the last line; returns the picked index.
func choose(options: Array) -> int:
	visible = true
	_more.text = ""
	_text.visible_ratio = 1.0
	_clear_choices()
	if auto:
		await get_tree().process_frame
		return clampi(auto_choice, 0, options.size() - 1)
	_choosing = true
	var buttons := []
	for i in options.size():
		var button := Button.new()
		button.text = "▸  " + str(options[i])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_focus_color", DEFAULT_SPEAKER)
		button.add_theme_color_override("font_hover_color", DEFAULT_SPEAKER)
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0, 0, 0, 0)
		button.add_theme_stylebox_override("normal", flat)
		button.add_theme_stylebox_override("hover", flat)
		button.add_theme_stylebox_override("pressed", flat)
		var focus := StyleBoxFlat.new()
		focus.bg_color = PAPER.darkened(0.1)
		focus.set_corner_radius_all(3)
		button.add_theme_stylebox_override("focus", focus)
		button.pressed.connect(func(): chosen.emit(i))
		button.focus_entered.connect(func(): Audio.sfx("cursor"))
		_choices.add_child(button)
		buttons.append(button)
	buttons[0].grab_focus()
	if auto_delay > 0.0:
		get_tree().create_timer(auto_delay).timeout.connect(func(): chosen.emit(0))
	var picked: int = await chosen
	_choosing = false
	_clear_choices()
	Audio.sfx("confirm")
	return picked


## Finishes the typing, or moves on if the line is already out.
func advance() -> void:
	if not visible or _choosing:
		return
	if _text.visible_ratio < 1.0:
		_text.visible_ratio = 1.0
		_shown = _text.text.length()
		return
	if _waiting:
		advanced.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _choosing:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		# The press that opened the conversation must not also skip its first line.
		if Engine.get_process_frames() - _opened_frame <= 1:
			return
		advance()


func _process(delta: float) -> void:
	if not visible:
		return
	if _text.visible_ratio < 1.0:
		_shown += delta * CHARS_PER_SECOND
		var chars := int(_shown)
		if chars / 3 != _blip:
			_blip = chars / 3
			Audio.sfx("talk_blip")
		_text.visible_characters = chars
		_hold = 0.0
	elif _waiting and auto_delay > 0.0:
		_hold += delta
		if _hold >= auto_delay:
			_hold = 0.0
			advanced.emit()


func _show_line(speaker: String, text: String, portrait: String) -> void:
	visible = true
	_opened_frame = Engine.get_process_frames()
	_clear_choices()
	_speaker.text = speaker
	_speaker.add_theme_color_override("font_color", SPEAKER_COLORS.get(speaker.to_upper(), DEFAULT_SPEAKER))
	_speaker.visible = speaker != ""
	_text.text = text
	_text.visible_characters = 0
	_shown = 0.0
	_hold = 0.0
	_more.text = "E / A  ▸"
	var texture := _portrait_texture(portrait if portrait != "" else speaker.to_lower() + "_portrait", speaker.to_lower())
	_portrait.texture = texture
	_portrait_box.visible = texture != null


## A portrait art piece if there is one, else frame 0 of the speaker's sprite.
func _portrait_texture(name: String, fallback: String) -> Texture2D:
	for candidate in [name, fallback]:
		var info: Dictionary = DB.art(candidate)
		var file: String = info.get("file", "")
		if file == "" and ResourceLoader.exists("res://art/%s.svg" % candidate):
			file = "res://art/%s.svg" % candidate
		if file == "" or not ResourceLoader.exists(file):
			continue
		var texture: Texture2D = load(file)
		var frames := int(info.get("frames", 1))
		if frames <= 1:
			return texture
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		var w := texture.get_width() / frames
		atlas.region = Rect2(0, 0, w, texture.get_height())
		return atlas
	return null


func _clear_choices() -> void:
	for child in _choices.get_children():
		child.queue_free()


func _make_label(font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


static func _paper_box(color: Color, border: int, shadow: Vector2, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = INK
	box.set_border_width_all(border)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_offset = shadow
	box.set_content_margin_all(pad)
	return box
