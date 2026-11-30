extends Control
## The title: the house on its hill, the name, and Continue (when there's a story to go
## back to), Begin, Settings and Quit. Beginning again over a story in progress asks
## first, since it can't be undone.

## "continue", "begin", "settings" or "quit".
signal chosen(what: String)

const Style := preload("res://scripts/ui/style.gd")

var has_story := false
var buttons := {}
## The "begin again?" card, while it's open.
var confirm: Control


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Style.INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var plate := TextureRect.new()
	plate.texture = load("res://art/scenes/title.jpg")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(plate)
	# Darken the left side, where the words go.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.04, 0.07, 0.88))
	grad.set_color(1, Color(0.03, 0.04, 0.07, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.62
	add_child(shade)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.position = Vector2(72, 90)
	add_child(column)
	column.add_child(Style.label("THE", 30, Style.GOLD.darkened(0.1), "bold"))
	column.add_child(Style.label("Wren Palace", 76, Style.GOLD, "bold"))
	column.add_child(Style.label("Save what you can of a mind that is forgetting.", 22, Style.TEXT, "italic"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	column.add_child(gap)
	for entry: Array in [["continue", "Continue"], ["begin", "Begin"], ["settings", "Settings"], ["quit", "Quit"]]:
		var b: Button = Style.primary(entry[1], Vector2(300, 56)) if entry[0] == "continue" else Style.button(entry[1], Vector2(300, 52), 20)
		var what: String = entry[0]
		b.pressed.connect(func() -> void: _pressed(what))
		column.add_child(b)
		buttons[what] = b
	buttons.quit.set_meta("shortcut", "back")
	refresh()


func refresh() -> void:
	buttons["continue"].visible = has_story
	buttons.begin.text = "Begin again" if has_story else "Begin"


func _pressed(what: String) -> void:
	if what == "begin" and has_story:
		ask_begin_again()
		return
	chosen.emit(what)


## Starting over would lose the story in progress: ask first.
func ask_begin_again() -> void:
	var made := Style.card("Begin again?", 520)
	var column: VBoxContainer = made[1]
	var text := Style.label("Your story so far will be lost, and you'll start again at the gate.", 20)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(460, 0)
	column.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var keep := Style.primary("Keep my story", Vector2(220, 54))
	keep.pressed.connect(close_confirm)
	row.add_child(keep)
	var again := Style.button("Begin again", Vector2(220, 54))
	again.pressed.connect(func() -> void:
		close_confirm()
		chosen.emit("begin"))
	row.add_child(again)
	confirm = made[0]
	add_child(confirm)


func close_confirm() -> void:
	if confirm != null:
		confirm.queue_free()
		confirm = null
