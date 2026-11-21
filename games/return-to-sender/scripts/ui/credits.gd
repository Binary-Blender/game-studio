extends Control
## Credits: a slow roll over the dusk sky, then back to the title. Any confirm
## or back press skips ahead. Reached from the title menu and, after the
## Chapter 2 finale, by changing to res://scenes/ui/credits.tscn.

signal finished

const UI := preload("res://scripts/ui/theme.gd")
const Logo := preload("res://scripts/ui/logo.gd")
const SPEED := 46.0   # px per second

var roll: VBoxContainer

var _done := false


func _ready() -> void:
	theme = UI.build()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Audio.music("title")
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("161b22"))
	grad.set_color(1, Color("6b4a38"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 128
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var halo := TextureRect.new()
	halo.texture = UI.art_texture("halo", "res://art/halo.svg")
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.modulate = Color(1, 1, 1, 0.55)
	halo.anchor_left = -0.1
	halo.anchor_right = 1.1
	halo.anchor_top = 0.15
	halo.anchor_bottom = 0.75
	add_child(halo)

	roll = VBoxContainer.new()
	roll.add_theme_constant_override("separation", 10)
	roll.alignment = BoxContainer.ALIGNMENT_BEGIN
	roll.anchor_left = 0.5
	roll.anchor_right = 0.5
	roll.offset_left = -360
	roll.offset_right = 360
	add_child(roll)
	_fill_roll()
	roll.position.y = get_viewport_rect().size.y + 20


func _fill_roll() -> void:
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(0, 300)
	holder.add_child(Logo.new())
	roll.add_child(holder)
	_line("A Binary Blender game", 26, true)
	_gap(60)
	_heading("THE ROUTE SO FAR")
	_line("Chapter One: The Last Parcel")
	_line("Chapter Two: Ashfall Suburbs")
	_gap(40)
	_heading("ON THE ROUTE")
	for id in DB.party:
		var data: Dictionary = DB.party[id]
		_line("%s, %s" % [UI.name_of(str(id)).capitalize(), str(data.get("title", data.get("class", "")))])
	_line("and everyone still waiting in the ash")
	_gap(40)
	_heading("MADE BY")
	_line("Binary Blender")
	_gap(40)
	_heading("MADE WITH")
	_line("Godot Engine 4.7")
	_line("Blender 5.2")
	_line("Music and sound synthesized in-house")
	_gap(30)
	_small("Godot Engine is (c) the Godot Engine contributors, released under the MIT license.")
	_gap(80)
	_line("The parcel is still sealed.", 24, true)
	_line("The route goes on.", 24, true)
	_gap(50)
	_heading("THANK YOU FOR PLAYING")
	_gap(200)


func _heading(text: String) -> void:
	var l := UI.label(text, 20, UI.BRASS, true)
	_outline(l)
	roll.add_child(l)


func _line(text: String, size := 22, is_bold := false) -> void:
	var l := UI.label(text, size, UI.PAPER, is_bold)
	_outline(l)
	roll.add_child(l)


func _small(text: String) -> void:
	var l := UI.label(text, 14, Color(UI.PAPER, 0.75))
	_outline(l)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roll.add_child(l)


func _gap(px: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	roll.add_child(c)


func _outline(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", UI.INK)
	l.add_theme_constant_override("outline_size", 6)


func _process(delta: float) -> void:
	if _done:
		return
	roll.position.y -= SPEED * delta
	if roll.position.y + roll.size.y < 0.0:
		finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	get_tree().change_scene_to_file.call_deferred(Game.TITLE_SCENE)
