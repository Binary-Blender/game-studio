extends Control
## The title screen: the battlefield as a backdrop, the logo, Continue (when a battle is
## in progress), New battle (asks before replacing one), Settings, Fullscreen and Quit.

## "continue" or "new"
signal chosen(action: String)
## The text size changed: main shows a fresh title.
signal rebuild_requested

const Battle := preload("res://scripts/rules/battle.gd")
const Board := preload("res://scripts/board.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var continue_button: Button
var new_button: Button
var _board: Board
var _confirming := false
var _logo: Label
var _tagline: Label


func _ready() -> void:
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_fit)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Style.theme()
	var saves: Node = get_tree().root.get_node("Saves")
	var table := ColorRect.new()
	table.color = Style.TABLE
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(table)
	var backdrop := Battle.new()
	backdrop.setup(DB.map("outpost"), DB.rules())
	_board = Board.new()
	_board.battle = backdrop
	_board.interactive = false
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_board)
	_fit()
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.04, 0.05, 0.55)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	_logo = Style.label("RUSTLINE", 84, Style.ACCENT, true)
	_logo.add_theme_constant_override("outline_size", 12)
	_logo.add_theme_color_override("font_outline_color", Color("1a0f08"))
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_logo)
	_tagline = Style.label("Command salvaged war machines across a ruined frontier.", 22)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_tagline)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	column.add_child(gap)
	if saves.has_battle():
		continue_button = Style.primary("Continue  (round %d)" % int(saves.data.battle.round), Vector2(380, 64))
		continue_button.pressed.connect(func() -> void: chosen.emit("continue"))
		column.add_child(continue_button)
		new_button = Style.button("New battle", Vector2(380, 56))
	else:
		new_button = Style.primary("New battle", Vector2(380, 64))
	new_button.pressed.connect(_on_new)
	column.add_child(new_button)
	var settings := Style.button("Settings", Vector2(380, 56))
	settings.pressed.connect(_open_settings)
	column.add_child(settings)
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 12)
	column.add_child(small)
	var fullscreen := Style.button("Fullscreen", Vector2(184, 52))
	fullscreen.set_meta("shortcut", "toggle_fullscreen")
	fullscreen.tooltip_text = "Fullscreen (F11)"
	fullscreen.pressed.connect(func() -> void: get_tree().root.get_node("Settings").toggle_fullscreen())
	small.add_child(fullscreen)
	var quit := Style.button("Quit", Vector2(184, 52))
	quit.tooltip_text = "Quit (Esc)"
	quit.set_meta("shortcut", "back")
	quit.pressed.connect(func() -> void: get_tree().quit())
	small.add_child(quit)


func _fit() -> void:
	size = get_viewport_rect().size
	if _board != null:
		_board.fit(Rect2(Vector2.ZERO, size))


## New battle: straight away if there's none; otherwise the button asks once first.
func _on_new() -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	if saves.has_battle() and not _confirming:
		_confirming = true
		new_button.text = "Yes, start over"
		new_button.tooltip_text = "Your battle in progress will be replaced"
		continue_button.text = "No, continue my battle"
		return
	chosen.emit("new")


func _open_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.closed.connect(func(rebuild: bool) -> void:
		if rebuild:
			rebuild_requested.emit())


## For the Arcade cover (a portrait window): the backdrop close up and a big logo.
func cover_mode() -> void:
	for node: Node in find_children("*", "BaseButton", true, false):
		node.visible = false
	_tagline.visible = false
	_logo.text = "RUST\nLINE"
	_logo.add_theme_font_size_override("font_size", 150)
	_logo.add_theme_constant_override("line_spacing", -30)
	_board.set_zoom(1.8)
