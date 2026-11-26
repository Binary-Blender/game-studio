extends Control
## The title screen: the battlefield as a backdrop, the logo, Continue (when a battle is
## in progress), Campaign, Skirmish (a battle on the Outpost; asks before replacing one in
## progress), Settings, Fullscreen and Quit.

## "continue", "campaign" or "skirmish"
signal chosen(action: String)
## The text size changed: main shows a fresh title.
signal rebuild_requested

const Battle := preload("res://scripts/rules/battle.gd")
const Board := preload("res://scripts/board.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var continue_button: Button
var campaign_button: Button
var skirmish_button: Button
var _board: Board
var _confirming := false
var _logo: Label
var _tagline: Label
var _veil: ColorRect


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
	_veil = ColorRect.new()
	_veil.color = Color(0.04, 0.04, 0.05, 0.55)
	_veil.set_anchors_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_veil)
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
		continue_button = Style.primary(_continue_text(), Vector2(380, 64))
		continue_button.pressed.connect(func() -> void: chosen.emit("continue"))
		column.add_child(continue_button)
		campaign_button = Style.button("Campaign", Vector2(380, 56))
	else:
		campaign_button = Style.primary("Campaign", Vector2(380, 64))
	campaign_button.tooltip_text = "Act one: The Rust Frontier, mission by mission"
	campaign_button.pressed.connect(func() -> void: chosen.emit("campaign"))
	column.add_child(campaign_button)
	skirmish_button = Style.button("Skirmish", Vector2(380, 56))
	skirmish_button.tooltip_text = "One battle on the Outpost, Vell against Grist"
	skirmish_button.pressed.connect(_on_skirmish)
	column.add_child(skirmish_button)
	var settings := Style.button("Settings", Vector2(380, 56))
	settings.pressed.connect(_open_settings)
	column.add_child(settings)
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 12)
	small.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(small)
	var fullscreen := Style.button("Fullscreen", Vector2(184, 52))
	fullscreen.set_meta("shortcut", "toggle_fullscreen")
	fullscreen.tooltip_text = "Fullscreen (F11)"
	fullscreen.pressed.connect(func() -> void: get_tree().root.get_node("Settings").toggle_fullscreen())
	small.add_child(fullscreen)
	var quit := Style.button("Quit", Vector2(184, 52))
	quit.tooltip_text = "Quit (Esc)"
	quit.set_meta("shortcut", "back")
	# Through Audio, which lets go of every sound first (autoload/audio.gd).
	quit.pressed.connect(func() -> void: get_tree().root.get_node("Audio").quit_game())
	small.add_child(quit)


func _fit() -> void:
	size = get_viewport_rect().size
	if _board != null:
		_board.fit(Rect2(Vector2.ZERO, size))


## "Continue  (round 3)", or for a mission "Continue Salvage Rights  (round 3)".
func _continue_text() -> String:
	var saves: Node = get_tree().root.get_node("Saves")
	var round_text := "(round %d)" % int(saves.data.battle.round)
	var mission := DB.mission(saves.battle_mission())
	if mission.is_empty():
		return "Continue  " + round_text
	return "Continue %s  %s" % [str(mission.get("title", "")), round_text]


## Skirmish: straight away if there's no battle in progress; otherwise the button asks
## once first.
func _on_skirmish() -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	if saves.has_battle() and not _confirming:
		_confirming = true
		skirmish_button.text = "Yes, start over"
		skirmish_button.tooltip_text = "Your battle in progress will be replaced"
		continue_button.text = "No, continue my battle"
		return
	chosen.emit("skirmish")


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
	_veil.color.a = 0.2
	var column := _logo.get_parent() as Control
	column.get_parent().set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	column.get_parent().offset_top = 30
	_stage_standoff()
	_board.set_zoom(2.2)
	# Once the window has its size: the standoff's bridge centred, below the logo.
	for i in 2:
		await get_tree().process_frame
	_board.pan += _board.size / 2.0 - _board.cell_top(Vector2i(3, 7)) + Vector2(_board.half * 0.35, _board.half * 1.0)
	_board._clamp_pan()
	_board._place()
	_board.refresh()


## The cover's scene: the two sides facing off across the western bridge.
func _stage_standoff() -> void:
	var battle := _board.battle
	var cast := [
		["commander", 0, Vector2i(3, 9)], ["brawler", 0, Vector2i(3, 8)], ["scavenger", 0, Vector2i(2, 8)],
		["artillery", 0, Vector2i(4, 9)], ["scout", 0, Vector2i(1, 9)],
		["brawler", 1, Vector2i(3, 5)], ["scout", 1, Vector2i(4, 5)], ["artillery", 1, Vector2i(2, 4)],
		["commander", 1, Vector2i(3, 4)], ["scavenger", 1, Vector2i(4, 4)],
	]
	var template: Dictionary = battle.units[0]
	battle.units.clear()
	for i in cast.size():
		var u := template.duplicate()
		u.id = 900 + i
		u.type = cast[i][0]
		u.side = cast[i][1]
		u.cell = cast[i][2]
		u.hp = int(battle.rules.hp)
		u.done = false
		battle.units.append(u)
		_board.facing[u.id] = 3 if int(u.side) == 0 else 1
