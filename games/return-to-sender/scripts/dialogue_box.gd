extends CanvasLayer
## A paper note at the bottom of the screen that types out lines of dialogue.
## open() with [[speaker, text], ...]; advance() on each press; `finished` at the end.

signal finished

const CHARS_PER_SECOND := 50.0
const PAPER := Color("ece2cb")
const INK := Color("201a15")
const RUST := Color("9a3f24")

var _lines: Array = []
var _index := 0
var _shown := 0.0
var _panel: PanelContainer
var _speaker: Label
var _text: Label
var _more: Label


func _ready() -> void:
	layer = 10
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	var bold: SystemFont = font.duplicate()
	bold.font_weight = 700

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -420
	_panel.offset_right = 420
	_panel.offset_top = -190
	_panel.offset_bottom = -36
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_offset = Vector2(6, 7)
	box.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	_speaker = _make_label(bold, 18, RUST)
	column.add_child(_speaker)
	_text = _make_label(font, 22, INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	_more = _make_label(bold, 14, RUST)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_more)
	visible = false


func is_open() -> bool:
	return visible


func open(lines: Array) -> void:
	_lines = lines
	_index = 0
	visible = true
	_show_line()


## Finishes the current line if it's still typing, else moves on.
func advance() -> void:
	if _text.visible_ratio < 1.0:
		_text.visible_ratio = 1.0
		_shown = _text.text.length()
		return
	_index += 1
	if _index >= _lines.size():
		visible = false
		finished.emit()
	else:
		_show_line()


func _show_line() -> void:
	_speaker.text = _lines[_index][0]
	_text.text = _lines[_index][1]
	_text.visible_characters = 0
	_shown = 0.0
	_more.text = "E / A  ▸" if _index < _lines.size() - 1 else "E / A  close"


func _process(delta: float) -> void:
	if visible and _text.visible_ratio < 1.0:
		_shown += delta * CHARS_PER_SECOND
		_text.visible_characters = int(_shown)


func _make_label(font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
