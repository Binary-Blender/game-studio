extends Control
## The title screen: a town the bot has built as the backdrop, the Boomtown logo, one
## card per level (stars, best score, locked or not), cards for the endless mode and 500
## Towns under them, and Fullscreen, Settings and Quit buttons.

signal level_chosen(index: int)
## The text size changed: main shows a fresh title.
signal rebuild_requested

const DB := preload("res://scripts/db.gd")
const City := preload("res://scripts/city/city.gd")
const Board := preload("res://scripts/board.gd")
const Bot := preload("res://scripts/city/bot.gd")
const Style := preload("res://scripts/ui/style.gd")
const Towns := preload("res://scripts/city/towns.gd")

var cards: Array = []
var _board: Board
var _corner: Control
## The backdrop town takes the bot most of a second to build, so it's built once.
static var _town: City
var _logo: Label
var _menu: Array = []


func _ready() -> void:
	# A screen's parent is a plain Node, so anchors would give it no size: set it,
	# and again whenever the window changes shape.
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_fit)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Style.theme()
	var view := get_viewport_rect().size

	var sky := Style.sky()
	add_child(sky)

	var board := Board.new()
	board.city = town()
	board.interactive = false
	board.show_badges = false
	_board = board
	_fit()
	add_child(board)
	var veil := ColorRect.new()
	veil.color = Color(0.06, 0.09, 0.13, 0.45)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	var logo := Style.label("BOOMTOWN", 72, Style.GOLD, true)
	_logo = logo
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_constant_override("outline_size", 16)
	logo.add_theme_color_override("font_outline_color", Color("2a1a0e"))
	column.add_child(logo)
	var tagline := Style.label(ProjectSettings.get_setting("application/config/description", ""), 24, Style.TEXT)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_constant_override("outline_size", 8)
	tagline.add_theme_color_override("font_outline_color", Color("1a1f28"))
	column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	column.add_child(gap)

	# Five cards to a row: the campaign in three rows, the two modes centred under it.
	var row := GridContainer.new()
	row.columns = 5
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 14)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(row)
	_menu.append(row)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 14)
	modes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(modes)
	_menu.append(modes)
	var progress: Node = get_tree().root.get_node("Progress")
	# Every level, then the endless mode, then 500 Towns.
	for i in DB.levels().size() + 2:
		var card := _card(i, progress)
		(row if i < DB.levels().size() else modes).add_child(card)
		cards.append(card)

	var corner := HBoxContainer.new()
	corner.add_theme_constant_override("separation", 12)
	# Top right, growing leftwards: the level grid fills the bottom, more so with large text.
	corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -16
	corner.offset_top = 16
	_corner = corner
	add_child(corner)
	_fit()
	_menu.append(corner)
	var full := Style.button("Fullscreen", Vector2(136, 48), 18)
	full.set_meta("shortcut", "toggle_fullscreen")
	full.pressed.connect(func() -> void: get_tree().root.get_node("Settings").toggle_fullscreen())
	corner.add_child(full)
	var settings_button := Style.button("Settings", Vector2(136, 48), 18)
	settings_button.pressed.connect(open_settings)
	corner.add_child(settings_button)
	var quit := Style.button("Quit", Vector2(136, 48), 18)
	quit.set_meta("shortcut", "back")
	quit.pressed.connect(func() -> void: get_tree().root.get_node("Audio").quit_game())
	corner.add_child(quit)


func open_settings() -> Control:
	const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.closed.connect(func(rebuild: bool) -> void:
		if rebuild:
			rebuild_requested.emit())
	return panel


## A busy little town behind the menu, built the same way every time.
static func town() -> City:
	if _town == null:
		_town = City.new()
		var showcase: Dictionary = DB.level(1).duplicate(true)
		showcase.target = 999999
		_town.setup(showcase, DB.buildings(), 11)
		Bot.play(_town, 95.0)
		_town.events.clear()
	return _town


func _fit() -> void:
	var view := get_viewport_rect().size
	size = view
	if _board != null:
		_board.fit(Rect2(Vector2(-80, 60), view + Vector2(160, 40)))



func _card(index: int, progress: Node) -> Button:
	var towns := index == DB.levels().size() + 1
	var endless := index >= DB.levels().size()   # (a mode: the endless mode or 500 Towns)
	var level := DB.towns() if towns else DB.endless() if endless else DB.level(index)
	var id: String = "endless" if endless else str(level.id)
	var open: bool = progress.unlocked(index)
	var card := Button.new()
	card.custom_minimum_size = Vector2(230, 92)
	card.focus_mode = FOCUS_NONE
	card.disabled = not open
	var edge := Style.GOLD if endless else Style.ACCENT
	card.add_theme_stylebox_override("normal", Style.box(Style.PANEL, 12, edge, 3, 12))
	card.add_theme_stylebox_override("hover", Style.box(Style.PANEL_LIGHT, 12, Style.GOLD, 4, 12))
	card.add_theme_stylebox_override("pressed", Style.box(Style.PANEL_LIGHT, 12, Style.GOLD, 4, 12))
	card.add_theme_stylebox_override("disabled", Style.box(Color(Style.PANEL, 0.8), 12, Color.TRANSPARENT, 0, 12))
	card.pressed.connect(Style.click_sound)
	card.pressed.connect(func() -> void: level_chosen.emit(index))
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 14
	column.offset_top = 10
	column.offset_right = -14
	column.offset_bottom = -10
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(column)
	var title := str(level.name) if endless else "%d. %s" % [index + 1, level.name]
	column.add_child(Style.label(title, 20, (Style.GOLD if endless else Style.TEXT) if open else Style.MUTED, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(row)
	if not endless:
		row.add_child(Style.stars(3, progress.stars(id), 20.0))
	var best: int = progress.best(id)
	var note := ""
	if towns:
		best = 0
	if not open:
		var after: String = str(level.get("unlock_after", "")) if endless else ""
		note = "Star on %s" % _name_of(after) if endless else "Locked"
	elif towns:
		var at: int = progress.town()
		note = "All %d built!" % Towns.count() if progress.data.towns.done else ("Start at town 1" if int(progress.data.towns.built) == 0 else "Next: town %d" % at)
	else:
		note = ("Best %s" % Style.thousands(best)) if best > 0 else ("New map every time" if endless else "Not played")
	row.add_child(Style.label(note, 15, Style.GOLD if best > 0 or (towns and open and int(progress.data.towns.built) > 0) else Style.MUTED))
	return card


func _name_of(level_id: String) -> String:
	for level: Dictionary in DB.levels():
		if level.id == level_id:
			return str(level.name)
	return level_id


## Just the logo over the town, for the Arcade cover (--demo-screen=cover).
func cover_mode() -> void:
	for node: Control in _menu:
		node.visible = false
	_logo.text = "BOOM\nTOWN"
	_logo.add_theme_font_size_override("font_size", 150)
	_logo.add_theme_constant_override("line_spacing", -30)
