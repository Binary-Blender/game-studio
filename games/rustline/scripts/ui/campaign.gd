extends Control
## The campaign screen (docs/campaign.md): the act's title and line, its missions in order
## as cards (locked, open, or won with the best grade and rounds), and the picked
## mission's title, briefing and commander (or a choice among those unlocked, each with
## portrait, rank and ability), Start and Back. The picked mission's map lies behind,
## dimmed. Missions open in order; a won one can be replayed.

## Start pressed on an open or won mission, with the commander to lead it.
signal start_requested(mission: String, commander: String)
signal back_requested

const Battle := preload("res://scripts/rules/battle.gd")
const Board := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")

## The picked mission's id ("" when none) and the commander chosen for it.
var mission := ""
var commander := ""
var act := 0
var start_button: Button
var back_button: Button
## Mission id -> its card.
var cards := {}
## Commander id -> its button (a mission that lets the player choose).
var commander_buttons := {}

var _board: Board
var _act_title: Label
var _act_about: Label
var _act_progress: Label
var _act_prev: Button
var _act_next: Button
var _list: VBoxContainer
var _detail: VBoxContainer
var _note: Label
var _confirming := false


func _ready() -> void:
	theme = Style.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_fit)
	mouse_filter = MOUSE_FILTER_IGNORE
	var table := ColorRect.new()
	table.color = Style.TABLE
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(table)
	_board = Board.new()
	_board.interactive = false
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_board)
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.04, 0.05, 0.72)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)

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

	# The act: its title and line (and arrows when there's more than one act).
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	page.add_child(header)
	_act_prev = Style.button("‹", Vector2(48, 48), 26)
	_act_prev.tooltip_text = "The act before"
	_act_prev.pressed.connect(func() -> void: show_act(act - 1))
	header.add_child(_act_prev)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(titles)
	_act_title = Style.label("", 40, Style.ACCENT, true)
	titles.add_child(_act_title)
	_act_about = Style.label("", 20, Style.MUTED)
	_act_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_act_about)
	# The act's place and how far the player has got in it.
	_act_progress = Style.label("", 18, Style.MUTED)
	_act_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_act_progress.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(_act_progress)
	_act_next = Style.button("›", Vector2(48, 48), 26)
	_act_next.tooltip_text = "The next act"
	_act_next.pressed.connect(func() -> void: show_act(act + 1))
	header.add_child(_act_next)

	# The missions on the left, the picked one's briefing on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(body)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.custom_minimum_size = Vector2(400, 0)
	body.add_child(_list)
	var panel := Style.panel(Color(Style.PANEL, 0.94), 14, 24)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(panel)
	# Scrolls (the mouse wheel) when large text makes a long briefing taller than the screen.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_detail)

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

	var furthest := _furthest()
	if furthest == "":
		show_act(0)
	else:
		select(furthest)


func _saves() -> Node:
	return get_tree().root.get_node("Saves")


## The mission to offer first: the first open one not yet won, else the last won.
func _furthest() -> String:
	var last := ""
	for entry: Dictionary in DB.missions():
		var id := str(entry.mission.id)
		match _saves().mission_state(id):
			"open":
				return id
			"won":
				last = id
	return last


## Shows act `index` and picks its furthest open mission (or none, when it's all locked).
func show_act(index: int) -> void:
	var acts: Array = DB.campaign().acts
	act = clampi(index, 0, maxi(0, acts.size() - 1))
	var pick := ""
	if not acts.is_empty():
		for m: Dictionary in acts[act].get("missions", []):
			var state: String = _saves().mission_state(str(m.id))
			if state == "open":
				pick = str(m.id)
				break
			if state == "won":
				pick = str(m.id)
	mission = ""
	if pick != "":
		select(pick)
	else:
		_refresh()


## Picks a mission (a locked one can't be picked).
func select(id: String) -> void:
	if DB.mission(id).is_empty() or _saves().mission_state(id) == "locked":
		return
	if id != mission:
		_confirming = false
	mission = id
	act = DB.act_index(id)
	var m := DB.mission(id)
	var choices: Array = _saves().unlocked_commanders()
	if m.get("commander") != null:
		commander = str(m.commander)
	elif not commander in choices:
		commander = str(choices[0]) if not choices.is_empty() else "vell"
	_refresh()


## Picks the commander for a mission that lets the player choose.
func choose(id: String) -> void:
	var m := DB.mission(mission)
	if m.is_empty() or m.get("commander") != null or not _saves().is_unlocked(id):
		return
	commander = id
	_refresh()


## Start: straight away, unless a battle is in progress, when the button asks once first.
func start_pressed() -> void:
	if mission == "" or _saves().mission_state(mission) == "locked":
		return
	if _saves().has_battle() and not _confirming:
		_confirming = true
		_label_start()
		return
	start_requested.emit(mission, commander)


## "Act 2 of 3" with the act's wins and S grades ("3 of 5 won · 2 at S"), or "" without acts.
func progress_text() -> String:
	var acts: Array = DB.campaign().acts
	if acts.is_empty():
		return ""
	var missions: Array = acts[act].get("missions", [])
	var won := 0
	var top := 0
	for m: Dictionary in missions:
		if _saves().is_won(str(m.id)):
			won += 1
			if str(_saves().best(str(m.id)).get("grade", "")) == "S":
				top += 1
	var lines := "Act %d of %d" % [act + 1, acts.size()] if acts.size() > 1 else ""
	var tally := "%d of %d won" % [won, missions.size()]
	if top > 0:
		tally += "  ·  %d at S" % top
	return (lines + "\n" + tally) if lines != "" else tally


func _refresh() -> void:
	var acts: Array = DB.campaign().acts
	_act_prev.visible = acts.size() > 1
	_act_next.visible = acts.size() > 1
	_act_prev.disabled = act <= 0
	_act_next.disabled = act >= acts.size() - 1
	if acts.is_empty():
		_act_title.text = "Campaign"
		_act_about.text = "The campaign isn't here yet."
	else:
		_act_title.text = str(acts[act].get("title", ""))
		_act_about.text = str(acts[act].get("about", ""))
	_act_progress.text = progress_text()
	_build_cards()
	_build_detail()
	_label_start()
	_show_map()


func _build_cards() -> void:
	for child in _list.get_children():
		child.queue_free()
	cards = {}
	var acts: Array = DB.campaign().acts
	if acts.is_empty():
		return
	var number := 0
	for entry: Dictionary in DB.missions():
		if int(entry.act) < act:
			number += 1
	for m: Dictionary in acts[act].get("missions", []):
		number += 1
		var id := str(m.id)
		var state: String = _saves().mission_state(id)
		var card := Style.button("", Vector2(400, 76))
		card.disabled = state == "locked"
		card.tooltip_text = "Win the mission before to open this one" if state == "locked" else str(m.get("title", ""))
		if id == mission:
			card.add_theme_stylebox_override("normal", Style.box(Style.PANEL_LIGHT, 10, Style.ACCENT, 3, 12))
			card.add_theme_stylebox_override("hover", Style.box(Style.PANEL_LIGHT.lightened(0.15), 10, Style.ACCENT, 3, 12))
		card.pressed.connect(select.bind(id))
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.offset_left = 16
		row.offset_right = -16
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		words.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(words)
		var dim := state == "locked"
		var title := Style.label("%d  ·  %s" % [number, str(m.get("title", id))], 22, Style.MUTED if dim else Style.TEXT, true)
		# A long title at large text ends in "…" rather than pushing the grade off the card.
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.clip_text = true
		words.add_child(title)
		var status := "Locked"
		var colour := Style.MUTED
		if state == "open":
			status = "Open: not yet won"
			colour = Style.TEAM[0]
		elif state == "won":
			var best: Dictionary = _saves().best(id)
			status = "Won in %d rounds" % int(best.rounds)
			colour = Style.GOOD
		words.add_child(Style.label(status, 18, colour, state != "locked"))
		if state == "won":
			var grade := Style.label(str(_saves().best(id).grade), 40, Style.GOLD, true)
			grade.size_flags_vertical = SIZE_SHRINK_CENTER
			grade.tooltip_text = "Best grade"
			row.add_child(grade)
		_list.add_child(card)
		cards[id] = card


func _build_detail() -> void:
	for child in _detail.get_children():
		child.queue_free()
	commander_buttons = {}
	var m := DB.mission(mission)
	if m.is_empty():
		_detail.add_child(_paragraph("Win the act before to open this one." if not DB.campaign().acts.is_empty() else "Missions arrive in a later version.", 22, Style.MUTED))
		return
	_detail.add_child(Style.label(str(m.get("title", "")), 32, Style.TEXT, true))
	_detail.add_child(_paragraph(str(m.get("briefing", "")), 20, Style.TEXT))
	var par: Dictionary = m.get("par", {})
	_detail.add_child(Style.label("Grade S: win within %d rounds, losing %d units or fewer." % [int(par.get("rounds", 0)), int(par.get("lost", 0))], 18, Style.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	_detail.add_child(gap)
	if m.get("commander") == null:
		_detail.add_child(Style.label("Choose your commander", 20, Style.GOLD, true))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_detail.add_child(row)
		for id: String in _saves().unlocked_commanders():
			var c := DB.commander(id)
			var b := Style.button(str(c.get("name", id)), Vector2(170, 56), 20)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var icon := portrait(id)
			if icon != null:
				b.icon = icon
				b.expand_icon = true
				b.add_theme_constant_override("icon_max_width", 40)
			if id == commander:
				b.add_theme_stylebox_override("normal", Style.box(Style.PANEL_LIGHT, 10, Style.ACCENT, 3, 12))
				b.add_theme_stylebox_override("hover", Style.box(Style.PANEL_LIGHT.lightened(0.15), 10, Style.ACCENT, 3, 12))
			b.tooltip_text = "%s: %s" % [str(c.get("ability_name", "")), str(c.get("about", ""))]
			b.pressed.connect(choose.bind(id))
			row.add_child(b)
			commander_buttons[id] = b
	_detail.add_child(_commander_card(commander))


## The commander's portrait, name, rank and ability.
func _commander_card(id: String) -> Control:
	var c := DB.commander(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var frame := Style.panel(Style.PANEL_DARK, 12, 6)
	frame.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(frame)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(104, 104)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = portrait(id)
	frame.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	var rank: int = _saves().rank(id)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	words.add_child(name_row)
	name_row.add_child(Style.label(str(c.get("name", id)), 28, Style.TEAM[0], true))
	var stars := Style.stars(3, rank, 22.0)
	stars.size_flags_vertical = SIZE_SHRINK_CENTER
	stars.tooltip_text = "Rank %d of 3" % rank
	stars.mouse_filter = MOUSE_FILTER_PASS
	name_row.add_child(stars)
	name_row.add_child(Style.label("Rank %d" % rank, 18, Style.GOLD))
	words.add_child(Style.label(str(c.get("ability_name", "")), 22, Style.GOLD, true))
	words.add_child(_paragraph(str(c.get("about", "")), 18, Style.MUTED))
	return row


## A commander's portrait: their own robot, else the plain commander (null without art).
static func portrait(id: String) -> Texture2D:
	var icon := Art.unit_icon("commander_" + id, 0)
	return icon if icon != null else Art.unit_icon("commander", 0)


func _paragraph(text: String, size: int, colour: Color) -> Label:
	var l := Style.label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(300, 0)
	return l


func _label_start() -> void:
	var state: String = _saves().mission_state(mission) if mission != "" else "locked"
	start_button.disabled = state == "locked"
	if _confirming:
		start_button.text = "Yes, start over"
		start_button.tooltip_text = "Your battle in progress will be replaced"
		_note.text = "Your battle in progress will be replaced."
	else:
		start_button.text = "Start"
		start_button.tooltip_text = "Begin this mission"
		_note.text = ""


## The picked mission's map behind everything, dimmed.
func _show_map() -> void:
	var m := DB.mission(mission)
	var map_id := str(m.get("map", "outpost"))
	if not FileAccess.file_exists("res://data/maps/%s.json" % map_id):
		map_id = "outpost"
	if _board.battle != null and str(_board.battle.map.get("id", "")) == map_id:
		return
	var backdrop := Battle.new()
	backdrop.setup(DB.map(map_id), DB.rules())
	_board.battle = backdrop
	if _board.has_method("reset_battle"):
		_board.reset_battle()
	_fit()


func _fit() -> void:
	size = get_viewport_rect().size
	if _board != null and _board.battle != null:
		_board.fit(Rect2(Vector2.ZERO, size))
