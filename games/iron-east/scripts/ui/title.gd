extends Control
## The title screen: a railroad the bot has started as the backdrop, the logo, Continue
## (when there's a railroad in progress), New railroad (asks before replacing one),
## Settings, Fullscreen and Quit, and the best fortunes.

## "continue" or "new"
signal chosen(action: String)
## The text size changed: main shows a fresh title.
signal rebuild_requested

const World := preload("res://scripts/rail/world.gd")
const Board := preload("res://scripts/board.gd")
const Bot := preload("res://scripts/rail/bot.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const Game := preload("res://scripts/game.gd")

var continue_button: Button
var new_button: Button
var _board: Board
var _confirming := false
var _logo: Label
var _tagline: Label
## The backdrop railroad takes the bot a moment to build, so it's built once.
static var _backdrop: World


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
	_board = Board.new()
	_board.world = backdrop()
	_board.interactive = false
	add_child(_board)
	_fit()
	var veil := ColorRect.new()
	veil.color = Color(0.06, 0.05, 0.04, 0.5)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	centre.add_child(row)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	row.add_child(column)
	var logo := Style.label("IRON EAST", 76, Style.GOLD, true)
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_outline_color", Color("2a1a0e"))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(logo)
	_logo = logo
	var tagline := Style.label("Build a railroad empire. Don't go broke.", 22)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)
	_tagline = tagline
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	column.add_child(gap)
	if saves.has_railroad():
		var saved: Dictionary = saves.data.railroad
		continue_button = Style.primary("Continue  (%d)" % int(saved.year), Vector2(360, 64))
		continue_button.pressed.connect(func() -> void: chosen.emit("continue"))
		column.add_child(continue_button)
		new_button = Style.button("New railroad", Vector2(360, 56))
	else:
		new_button = Style.primary("New railroad", Vector2(360, 64))
	new_button.pressed.connect(_on_new)
	column.add_child(new_button)
	var settings := Style.button("Settings", Vector2(360, 56))
	settings.pressed.connect(_open_settings)
	column.add_child(settings)
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 12)
	column.add_child(small)
	var fullscreen := Style.button("Fullscreen", Vector2(174, 52))
	fullscreen.set_meta("shortcut", "toggle_fullscreen")
	fullscreen.tooltip_text = "Fullscreen (F11)"
	fullscreen.pressed.connect(func() -> void: get_tree().root.get_node("Settings").toggle_fullscreen())
	small.add_child(fullscreen)
	var quit := Style.button("Quit", Vector2(174, 52))
	quit.tooltip_text = "Quit (Esc)"
	quit.pressed.connect(func() -> void: get_tree().root.get_node("Audio").quit_game())
	small.add_child(quit)
	row.add_child(_best_fortunes(saves))


## The bot's railroad a couple of years in, for the backdrop.
static func backdrop() -> World:
	if _backdrop == null:
		_backdrop = World.new()
		_backdrop.setup(DB.map(), DB.rules(), 7)
		var bot := Bot.new()
		while _backdrop.history.size() < 5 and _backdrop.state == "playing":
			bot.act(_backdrop, World.TICK)
			_backdrop.update(World.TICK)
	return _backdrop


func _process(delta: float) -> void:
	# The backdrop's trains keep running (it never earns anything that matters).
	if _board != null and _backdrop != null and _backdrop.state == "playing":
		_backdrop.update(delta)


func _fit() -> void:
	size = get_viewport_rect().size
	if _board != null:
		_board.fit(Rect2(Vector2.ZERO, size))


func _best_fortunes(saves: Node) -> Control:
	var card := Style.panel(Color(Style.PANEL, 0.88), 14, 20)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(Style.label("Best fortunes", 24, Style.GOLD, true))
	var top: Array = saves.data.top
	if top.is_empty():
		var none := Style.label("None yet: your railroad's\nhighest fortune lands here.", 18, Style.MUTED)
		column.add_child(none)
	for i in top.size():
		var entry: Dictionary = top[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		line.add_child(Style.label("%d." % (i + 1), 20, Style.MUTED))
		var amount := Style.label(Game.money(float(entry.fortune)), 20, Style.TEXT, true)
		amount.custom_minimum_size = Vector2(150, 0)
		line.add_child(amount)
		line.add_child(Style.label(str(entry.date), 18, Style.MUTED))
		column.add_child(line)
	return card


## New railroad: straight away if there's none; otherwise the button asks once first.
func _on_new() -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	if saves.has_railroad() and not _confirming:
		_confirming = true
		new_button.text = "Yes, start over"
		new_button.tooltip_text = "Your railroad in progress will be replaced"
		continue_button.text = "No, continue my railroad"
		return
	chosen.emit("new")


func _open_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.closed.connect(func(rebuild: bool) -> void:
		if rebuild:
			rebuild_requested.emit())


## For the Arcade cover (a portrait window): just the backdrop and a big logo.
func cover_mode() -> void:
	for node: Node in find_children("*", "BaseButton", true, false):
		node.visible = false
	for node: Node in find_children("*", "PanelContainer", true, false):
		node.visible = false
	_tagline.visible = false
	_logo.text = "IRON\nEAST"
	_logo.add_theme_font_size_override("font_size", 150)
	_logo.add_theme_constant_override("line_spacing", -30)
	_board.zoom = 2.2
	_board._place()
	_board.look_at_cell(Vector2(19, 7))
