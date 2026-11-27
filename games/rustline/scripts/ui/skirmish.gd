extends Control
## The skirmish screen (docs/skirmish.md): one battle against the AI on a map made from a
## seed, for a score. The choices on the left (the map's size, or the classic Outpost; its
## style; the seed, with New map and an optional typed one; the commander, from those the
## campaign has unlocked; the enemy commander, Grist, Sable or Marrow; the difficulty), the
## map drawn small on the right with its theme (Frontier, City, Frost) under it and that
## size's top five scores, and Back and Start below. Start asks once before replacing a
## battle in progress.

## Start pressed: {"seed", "size", "style", "difficulty", "commander", "theme", "enemy"}.
signal start_requested(settings: Dictionary)
signal back_requested

const Battle := preload("res://scripts/rules/battle.gd")
const Board := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")

## The highest seed New map rolls (any whole number typed works).
const MAX_SEED := 99999
const THEME_ABOUT := {
	"rust": "The frontier: rust-red dirt and scrub",
	"city": "A ruined city: concrete and asphalt",
	"frost": "The frozen north: snow and ice",
}
const STYLE_ABOUT := {
	"river": "A river across the middle, crossed by bridges.",
	"ridges": "Ridge lines with passes and ramps.",
	"ruins": "A ruined town in the middle: blocks, roads, rubble.",
	"mixed": "Some of each.",
}

## The choices: a size from DB.SKIRMISH_SIZES ("outpost" the classic map), a style from
## DB.SKIRMISH_STYLES, the seed, the player's commander, a difficulty, the map's theme
## from DB.SKIRMISH_THEMES (Outpost is always rust) and the enemy from DB.SKIRMISH_ENEMIES.
var size_id := "medium"
var style := "river"
var map_seed := 0
var commander := "vell"
var difficulty := "standard"
var map_theme := "rust"
var enemy := "grist"

var start_button: Button
var back_button: Button
var new_map_button: Button
var seed_edit: LineEdit
## Choice id -> its button.
var size_buttons := {}
var style_buttons := {}
var commander_buttons := {}
var difficulty_buttons := {}
var theme_buttons := {}
var enemy_buttons := {}
## The map drawn small (non-interactive).
var preview: Board

var _preview_frame: Control
var _preview_key := ""
var _map_title: Label
var _seed_label: Label
var _style_parts: Array = []
var _seed_parts: Array = []
var _outpost_parts: Array = []
var _theme_row: Control
var _commander_about: Label
var _enemy_about: Label
var _factor_label: Label
var _top_title: Label
var _top_box: VBoxContainer
var _note: Label
var _confirming := false


func _ready() -> void:
	theme = Style.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	mouse_filter = MOUSE_FILTER_IGNORE
	if map_seed <= 0:
		map_seed = randi_range(1, MAX_SEED)
	var choices: Array = _commanders()
	if not commander in choices:
		commander = str(choices[0])
	var table := ColorRect.new()
	table.color = Style.TABLE
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(table)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	page.add_child(header)
	header.add_child(Style.label("Skirmish", 40, Style.ACCENT, true))
	var line := Style.label("One battle against the AI, for a score: win fast, keep your machines.", 20, Style.MUTED)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.clip_text = true
	header.add_child(line)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(body)
	var left := Style.panel(Color(Style.PANEL, 0.94), 14, 24)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(left)
	# Scrolls (the mouse wheel) when large text makes the choices taller than the screen.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(grid)

	var sizes := _row(grid, "Map")
	for id: String in DB.SKIRMISH_SIZES:
		var b := _choice(sizes, id.capitalize(), _size_tip(id))
		b.pressed.connect(choose_size.bind(id))
		size_buttons[id] = b
	var styles := _row(grid, "Style")
	_style_parts = [styles.get_parent().get_child(styles.get_index() - 1), styles]
	for id: String in DB.SKIRMISH_STYLES:
		var b := _choice(styles, id.capitalize(), str(STYLE_ABOUT.get(id, "")))
		b.pressed.connect(choose_style.bind(id))
		style_buttons[id] = b
	var seeds := _row(grid, "Seed")
	_seed_parts = [seeds.get_parent().get_child(seeds.get_index() - 1), seeds]
	_seed_label = Style.label("", 22, Style.TEXT, true)
	_seed_label.custom_minimum_size = Vector2(90 * Style.text_scale(), 0)
	_seed_label.size_flags_vertical = SIZE_SHRINK_CENTER
	_seed_label.mouse_filter = MOUSE_FILTER_PASS
	_seed_label.tooltip_text = "The same seed always makes the same map"
	seeds.add_child(_seed_label)
	new_map_button = Style.button("New map", Vector2(140, 52))
	new_map_button.tooltip_text = "Roll another map"
	new_map_button.pressed.connect(new_map)
	seeds.add_child(new_map_button)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "or type one"
	seed_edit.max_length = 9
	seed_edit.custom_minimum_size = Vector2(150, 52)
	seed_edit.add_theme_font_size_override("font_size", Style.px(20))
	seed_edit.tooltip_text = "Optional: type a seed to play a map again or share one"
	seed_edit.text_changed.connect(type_seed)
	seeds.add_child(seed_edit)
	var outpost_row := _row(grid, "")
	_outpost_parts = [outpost_row.get_parent().get_child(outpost_row.get_index() - 1), outpost_row]
	var outpost_line := Style.label("The classic map: a river camp, the same every time.", 20, Style.MUTED)
	outpost_line.size_flags_vertical = SIZE_SHRINK_CENTER
	outpost_row.add_child(outpost_line)

	var leaders := _row(grid, "Commander")
	for id: String in choices:
		var b := _leader(leaders, id, 0)
		b.pressed.connect(choose_commander.bind(id))
		commander_buttons[id] = b
	grid.add_child(Control.new())
	_commander_about = _paragraph("", 18, Style.MUTED)
	grid.add_child(_commander_about)

	# The enemy: who leads them (their own ability) and how hard they play.
	var foes := _row(grid, "Enemy")
	for id: String in DB.SKIRMISH_ENEMIES:
		var b := _leader(foes, id, 1)
		b.pressed.connect(choose_enemy.bind(id))
		enemy_buttons[id] = b
	var levels := _row(grid, "Difficulty")
	for id: String in DB.DIFFICULTIES:
		var b := _choice(levels, str(DB.difficulty(id).name), _difficulty_text(id))
		b.pressed.connect(choose_difficulty.bind(id))
		difficulty_buttons[id] = b
	_factor_label = Style.label("", 18, Style.MUTED)
	_factor_label.size_flags_vertical = SIZE_SHRINK_CENTER
	levels.add_child(_factor_label)
	grid.add_child(Control.new())
	_enemy_about = _paragraph("", 18, Style.MUTED)
	grid.add_child(_enemy_about)

	# The map, small, and the size's top five.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(440, 0)
	body.add_child(right)
	_map_title = Style.label("", 22, Style.TEXT, true)
	right.add_child(_map_title)
	var frame := Style.panel(Style.PANEL_DARK, 12, 0)
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(0, 180)
	right.add_child(frame)
	_preview_frame = Control.new()
	_preview_frame.clip_contents = true
	_preview_frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(_preview_frame)
	preview = Board.new()
	preview.interactive = false
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	_preview_frame.add_child(preview)
	_preview_frame.resized.connect(_fit_preview)
	# The map's look, under the map it changes (Outpost has one look).
	var themes := HBoxContainer.new()
	themes.add_theme_constant_override("separation", 8)
	right.add_child(themes)
	_theme_row = themes
	var theme_label := Style.label("Theme", 20, Style.GOLD, true)
	theme_label.size_flags_vertical = SIZE_SHRINK_CENTER
	theme_label.custom_minimum_size.x = 70 * Style.text_scale()
	themes.add_child(theme_label)
	for id: String in DB.SKIRMISH_THEMES:
		var b := _choice(themes, str(DB.THEME_NAMES[id]), str(THEME_ABOUT.get(id, "")))
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(choose_theme.bind(id))
		theme_buttons[id] = b
	var scores := Style.panel(Color(Style.PANEL, 0.94), 12, 14)
	right.add_child(scores)
	var score_column := VBoxContainer.new()
	score_column.add_theme_constant_override("separation", 4)
	scores.add_child(score_column)
	_top_title = Style.label("", 20, Style.GOLD, true)
	score_column.add_child(_top_title)
	_top_box = VBoxContainer.new()
	score_column.add_child(_top_box)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	page.add_child(footer)
	back_button = Style.button("Back", Vector2(200, 56))
	back_button.tooltip_text = "Back to the title (Esc)"
	back_button.set_meta("shortcut", "back")
	back_button.pressed.connect(func() -> void: back_requested.emit())
	footer.add_child(back_button)
	_note = Style.label("", 20, Style.GOLD)
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.size_flags_vertical = SIZE_SHRINK_CENTER
	footer.add_child(_note)
	start_button = Style.primary("Start", Vector2(260, 56))
	start_button.pressed.connect(start_pressed)
	footer.add_child(start_button)
	_refresh()


func _saves() -> Node:
	return get_tree().root.get_node("Saves")


## The commanders on offer: those the campaign has unlocked, Vell always.
func _commanders() -> Array:
	var out: Array = ["vell"]
	if is_inside_tree():
		for id: Variant in _saves().unlocked_commanders():
			if not str(id) in out and not DB.commander(str(id)).is_empty():
				out.append(str(id))
	return out


## The choices so far (for Start, and for main to come back to).
func settings() -> Dictionary:
	var outpost := size_id == "outpost"
	return {"seed": 0 if outpost else map_seed, "size": size_id, "style": "" if outpost else style,
		"difficulty": difficulty, "commander": commander, "theme": map_theme, "enemy": enemy}


## Sets the choices from earlier ones (before or after the screen is shown).
func configure(given: Dictionary) -> void:
	if str(given.get("size", "")) in DB.SKIRMISH_SIZES:
		size_id = str(given.size)
	if str(given.get("style", "")) in DB.SKIRMISH_STYLES:
		style = str(given.style)
	if str(given.get("difficulty", "")) in DB.DIFFICULTIES:
		difficulty = str(given.difficulty)
	if int(given.get("seed", 0)) > 0:
		map_seed = int(given.seed)
	# The theme picked for generated maps stays while Outpost is chosen (it plays rust).
	if str(given.get("theme", "")) in DB.SKIRMISH_THEMES:
		map_theme = str(given.theme)
	if str(given.get("enemy", "")) in DB.SKIRMISH_ENEMIES:
		enemy = str(given.enemy)
	if given.has("commander"):
		commander = str(given.commander)
	if is_node_ready():
		if not commander in _commanders():
			commander = "vell"
		_refresh()


func choose_size(id: String) -> void:
	if id in DB.SKIRMISH_SIZES:
		size_id = id
		_refresh()


func choose_style(id: String) -> void:
	if id in DB.SKIRMISH_STYLES and size_id != "outpost":
		style = id
		_refresh()


func choose_commander(id: String) -> void:
	if id in _commanders():
		commander = id
		_refresh()


func choose_theme(id: String) -> void:
	if id in DB.SKIRMISH_THEMES and size_id != "outpost":
		map_theme = id
		_refresh()


func choose_enemy(id: String) -> void:
	if id in DB.SKIRMISH_ENEMIES:
		enemy = id
		_refresh()


func choose_difficulty(id: String) -> void:
	if id in DB.DIFFICULTIES:
		difficulty = id
		_refresh()


## New map: another seed.
func new_map() -> void:
	var before := map_seed
	while map_seed == before:
		map_seed = randi_range(1, MAX_SEED)
	seed_edit.text = ""
	_refresh()


## A typed seed: any whole number (anything else is ignored until it is one).
func type_seed(text: String) -> void:
	var t := text.strip_edges()
	if t.is_valid_int() and int(t) > 0:
		map_seed = int(t)
		_refresh()


## Start: straight away, unless a battle is in progress, when the button asks once first.
func start_pressed() -> void:
	if _saves().has_battle() and not _confirming:
		_confirming = true
		_label_start()
		return
	start_requested.emit(settings())


func _refresh() -> void:
	if not is_node_ready():
		return
	var outpost := size_id == "outpost"
	for id: String in size_buttons:
		_mark(size_buttons[id], id == size_id)
	for id: String in style_buttons:
		_mark(style_buttons[id], id == style)
	for id: String in commander_buttons:
		_mark(commander_buttons[id], id == commander)
	for id: String in difficulty_buttons:
		_mark(difficulty_buttons[id], id == difficulty)
	for id: String in theme_buttons:
		_mark(theme_buttons[id], id == map_theme)
	for id: String in enemy_buttons:
		_mark(enemy_buttons[id], id == enemy)
	for part: Control in _style_parts + _seed_parts + [_theme_row]:
		part.visible = not outpost
	for part: Control in _outpost_parts:
		part.visible = outpost
	_seed_label.text = str(map_seed)
	var c := DB.commander(commander)
	_commander_about.text = "%s, rank %d. %s: %s" % [str(c.get("name", commander)), _saves().rank(commander), str(c.get("ability_name", "")), str(c.get("about", ""))]
	var e := DB.commander(enemy)
	_enemy_about.text = "%s, rank %d. %s: %s" % [str(e.get("name", enemy)), int(DB.difficulty(difficulty).rank), str(e.get("ability_name", "")), str(e.get("about", ""))]
	_factor_label.text = "  Scores × %s" % str(DB.difficulty(difficulty).factor)
	for id: String in difficulty_buttons:
		difficulty_buttons[id].tooltip_text = _difficulty_text(id, str(e.get("name", enemy)))
	_top_title.text = "Top five: %s" % ("Outpost" if outpost else size_id.capitalize() + " maps")
	for child in _top_box.get_children():
		child.queue_free()
	_top_box.add_child(top_table(_saves().top_scores(size_id), 0))
	_label_start()
	_show_preview()
	_map_title.text = "%s  ·  %d × %d" % [DB.skirmish_title(settings()), preview.battle.width, preview.battle.height]


## A choice button, marked when picked.
func _mark(b: Button, on: bool) -> void:
	if on:
		b.add_theme_stylebox_override("normal", Style.box(Style.PANEL_LIGHT, 10, Style.ACCENT, 3, 12))
		b.add_theme_stylebox_override("hover", Style.box(Style.PANEL_LIGHT.lightened(0.15), 10, Style.ACCENT, 3, 12))
	else:
		b.remove_theme_stylebox_override("normal")
		b.remove_theme_stylebox_override("hover")


func _label_start() -> void:
	if _confirming:
		start_button.text = "Yes, start over"
		start_button.tooltip_text = "Your battle in progress will be replaced"
		_note.text = "Your battle in progress will be replaced."
	else:
		start_button.text = "Start"
		start_button.tooltip_text = "Begin this battle"
		_note.text = ""


## The chosen map, drawn small, with the chosen commander.
func _show_preview() -> void:
	var s := settings()
	var key := "%s|%s|%d|%s|%s|%s" % [s.size, s.style, int(s.seed), commander, s.theme, s.enemy]
	if key == _preview_key:
		return
	_preview_key = key
	var b := Battle.new()
	b.setup(DB.skirmish_map(int(s.seed), str(s.size), str(s.style), str(s.theme)), DB.rules(), {"commanders": [commander, str(s.enemy)]})
	preview.battle = b
	preview.reset_battle()
	_fit_preview()


func _fit_preview() -> void:
	if preview != null and preview.battle != null and _preview_frame.size.x > 0.0:
		preview.fit(Rect2(Vector2.ZERO, _preview_frame.size))


## A labelled row of the grid: the label, then a flowing row of buttons (returned).
func _row(grid: GridContainer, title: String) -> HFlowContainer:
	var l := Style.label(title, 20, Style.GOLD, true)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	grid.add_child(l)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_child(row)
	return row


func _choice(row: Control, text: String, tip: String) -> Button:
	var b := Style.button(text, Vector2(116, 52))
	b.tooltip_text = tip
	row.add_child(b)
	return b


## A commander's choice button, with their portrait in `side`'s colours.
func _leader(row: Control, id: String, side: int) -> Button:
	var c := DB.commander(id)
	var b := _choice(row, str(c.get("name", id)), "%s: %s" % [str(c.get("ability_name", "")), str(c.get("about", ""))])
	# Four commanders fit on one row at 1280 x 720 (all of the campaign's unlocked).
	b.custom_minimum_size.x = 132
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var icon := portrait(id, side)
	if icon != null:
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)
	return b


func _paragraph(text: String, size: int, colour: Color) -> Label:
	var l := Style.label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(300, 0)
	return l


static func _size_tip(id: String) -> String:
	if id == "outpost":
		return "The classic map: a river camp, the same every time"
	var dims := int(DB.SKIRMISH_DIMS[id])
	return "%d × %d, par %d rounds" % [dims, dims, int(DB.SKIRMISH_PAR[id])]


## "Grist holds back, at rank 1. Scores × 0.6.": a difficulty for the enemy `who`.
static func _difficulty_text(id: String, who := "Grist") -> String:
	return "%s %s." % [who, _difficulty_how(id)]


## "holds back, at rank 1. Scores × 0.6" (without the full stop).
static func _difficulty_how(id: String) -> String:
	var d := DB.difficulty(id)
	var how: String = {"calm": "holds back", "standard": "fights as in the campaign", "hard": "presses hard"}.get(id, "")
	return "%s, at rank %d. Scores × %s" % [how, int(d.rank), str(d.factor)]


## A commander's portrait in `side`'s colours: their own robot, else the plain commander
## (null without art).
static func portrait(id: String, side := 0) -> Texture2D:
	var icon := Art.unit_icon("commander_" + id, side)
	return icon if icon != null else Art.unit_icon("commander", side)


## A top-five table: place, score, rounds, difficulty, map style (hover a row for its
## seed, theme, enemy commander, commander and date); row `highlight` (1-5, 0 for none) picked out in gold. Also on the
## end card.
static func top_table(entries: Array, highlight := 0) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	if entries.is_empty():
		box.add_child(Style.label("No scores yet: win one to set the first.", 18, Style.MUTED))
		return box
	var widths := [30, 78, 86, 106, 80]
	box.add_child(_table_row(["", "Score", "Rounds", "Difficulty", "Map"], widths, Style.MUTED, false, ""))
	for i in entries.size():
		var e: Dictionary = entries[i]
		var map := str(e.get("style", "")).capitalize() if str(e.get("style", "")) != "" else "Outpost"
		var who := str(DB.commander(str(e.get("commander", ""))).get("name", e.get("commander", "")))
		var foe := "vs " + str(DB.commander(DB.skirmish_enemy(e.get("enemy", "grist"))).get("name", "Grist"))
		var tip := "Seed %d  ·  %s  ·  %s  ·  %s  ·  %s" % [int(e.get("seed", 0)), str(DB.THEME_NAMES[DB.skirmish_theme(e.get("theme", "rust"))]), who, foe, str(e.get("date", ""))] if str(e.get("style", "")) != "" else "%s  ·  %s  ·  %s" % [who, foe, str(e.get("date", ""))]
		var cells := ["%d" % (i + 1), Style.thousands(int(e.score)), str(int(e.get("rounds", 0))), str(DB.difficulty(str(e.get("difficulty", ""))).name), map]
		box.add_child(_table_row(cells, widths, Style.GOLD if i + 1 == highlight else Style.TEXT, i + 1 == highlight, tip))
	return box


static func _table_row(cells: Array, widths: Array, colour: Color, marked: bool, tip: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL_LIGHT if marked else Color.TRANSPARENT, 6, Style.GOLD if marked else Color.TRANSPARENT, 2, 4))
	panel.tooltip_text = tip
	panel.mouse_filter = MOUSE_FILTER_PASS if tip != "" else MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(row)
	for i in cells.size():
		var l := Style.label(str(cells[i]), 18, colour, marked or i == 1)
		l.custom_minimum_size = Vector2(widths[i], 0)
		row.add_child(l)
	return panel
