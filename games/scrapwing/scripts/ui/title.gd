extends Control
## The title: Stage 1 playing itself behind a dark glass (attract mode), the logo, the
## difficulty, and Fly, High scores, Settings, Fullscreen and Quit.

signal fly(difficulty: String)
signal quit_pressed

const Style := preload("res://scripts/ui/style.gd")
const Game := preload("res://scripts/game.gd")
const DB := preload("res://scripts/db.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var attract: Game
var difficulty := "normal"
var scores_card: Control = null
var _diff_buttons := {}
var _fullscreen: Button
var _logo: Label
var _glass: ColorRect
var _column: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Style.theme()
	var records := get_tree().root.get_node_or_null("Records")
	if records != null:
		difficulty = records.difficulty
	attract = Game.new()
	add_child(attract)
	attract.start("scrap_coast", "normal", {"attract": true, "seed": 7})
	var glass := ColorRect.new()
	_glass = glass
	glass.color = Color(0.03, 0.04, 0.06, 0.62)
	glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glass.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(glass)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_child(column)
	_column = column
	var logo := Style.label("SCRAPWING", 96, Style.ACCENT, true)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_outline_color", Color("1a0d04"))
	logo.add_theme_constant_override("outline_size", 14)
	column.add_child(logo)
	_logo = logo
	var tag := Style.label("Fly up the valley. Shut the war down.", 24, Style.TEXT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tag)
	column.add_child(Control.new())

	var diffs := HBoxContainer.new()
	diffs.alignment = BoxContainer.ALIGNMENT_CENTER
	diffs.add_theme_constant_override("separation", 10)
	for id in ["easy", "normal", "hard"]:
		var b := Style.button(str(DB.difficulty(id).name), Vector2(140, 52))
		b.toggle_mode = true
		b.pressed.connect(set_difficulty.bind(id))
		diffs.add_child(b)
		_diff_buttons[id] = b
	column.add_child(diffs)
	var go := Style.primary("Fly", Vector2(300, 68))
	go.pressed.connect(func() -> void: fly.emit(difficulty))
	column.add_child(_centred(go))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var scores := Style.button("High scores", Vector2(170, 52))
	scores.pressed.connect(show_scores)
	var settings := Style.button("Settings", Vector2(150, 52))
	settings.pressed.connect(func() -> void: add_child(SettingsPanel.new()))
	_fullscreen = Style.button("Fullscreen", Vector2(150, 52))
	_fullscreen.set_meta("shortcut", "toggle_fullscreen")
	_fullscreen.pressed.connect(func() -> void: get_tree().root.get_node("Settings").toggle_fullscreen())
	var quit := Style.button("Quit", Vector2(120, 52))
	quit.set_meta("shortcut", "back")
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	for b in [scores, settings, _fullscreen, quit]:
		row.add_child(b)
	column.add_child(row)
	var best := Style.label("", 20, Style.GOLD)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if records != null and records.best() > 0:
		best.text = "High score  %s" % Style.thousands(records.best())
	column.add_child(best)
	var version := Style.label("Version %s · mouse only" % ProjectSettings.get_setting("application/config/version", ""), 18, Style.MUTED)
	version.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	version.position = Vector2(-300, -40)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.size = Vector2(280, 30)
	add_child(version)
	set_difficulty(difficulty)


## The Arcade cover (main.gd, --demo-screen=cover): the logo big over the stage in play,
## nothing else.
func cover_mode() -> void:
	for node: Node in _column.get_children():
		if node != _logo:
			node.visible = false
	for node: Node in get_children():
		if node is Label:
			node.visible = false
	_logo.text = "SCRAP\nWING"
	_logo.add_theme_font_size_override("font_size", 230)
	_logo.add_theme_constant_override("line_spacing", -50)
	_glass.color.a = 0.18
	var centre := _column.get_parent() as Control
	centre.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	centre.offset_top = 120
	attract.fast_forward(64.0)
	# The ship holds still in the middle, under the logo, firing.
	attract.bot = null
	attract.world.invincible = true
	attract.world.player = Vector2(270, 600)
	attract.aim = Vector2(270, 600)


func _centred(c: Control) -> Control:
	var box := CenterContainer.new()
	box.add_child(c)
	return box


func set_difficulty(id: String) -> void:
	difficulty = id
	for key: String in _diff_buttons:
		_diff_buttons[key].button_pressed = key == id
	var records := get_tree().root.get_node_or_null("Records")
	if records != null and records.difficulty != id:
		records.difficulty = id
		records.save_records()


## Esc: closes the high scores if they're up. True if it did.
func back_pressed() -> bool:
	if scores_card != null:
		scores_card.queue_free()
		scores_card = null
		return true
	return false


func show_scores() -> void:
	if scores_card != null:
		return
	var records := get_tree().root.get_node_or_null("Records")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	scores_card = dim
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(_centred(Style.label("High scores", 36, Style.TEXT, true)))
	var scores: Array = records.scores if records != null else []
	if scores.is_empty():
		column.add_child(_centred(Style.label("No scores yet. Go and fly!", 22, Style.MUTED)))
	else:
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 34)
		grid.add_theme_constant_override("v_separation", 4)
		for h in ["", "Score", "Difficulty", "Reached", "Date"]:
			grid.add_child(Style.label(h, 18, Style.MUTED))
		for i in scores.size():
			var s: Dictionary = scores[i]
			grid.add_child(Style.label("%d." % (i + 1), 20, Style.MUTED))
			var score := Style.label(Style.thousands(int(s.score)), 20, Style.GOLD if i == 0 else Style.TEXT, true)
			score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(score)
			grid.add_child(Style.label(str(DB.difficulty(str(s.difficulty)).name), 20))
			grid.add_child(Style.label("Stage %d%s" % [int(s.stage), " clear" if s.cleared else ""], 20))
			grid.add_child(Style.label(str(s.date), 20, Style.MUTED))
		column.add_child(grid)
	var done := Style.primary("Done")
	done.pressed.connect(back_pressed)
	column.add_child(_centred(done))
