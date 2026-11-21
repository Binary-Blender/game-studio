extends Control
## Game over: a stamped "OUT OF SERVICE" card over the dark yard.
## Retry loads the newest save (or starts over when there is none); Title goes
## back to the title screen. Point Game.game_over() here: res://scenes/ui/game_over.tscn

const UI := preload("res://scripts/ui/theme.gd")

var buttons: Array = []

var _card: Control


func _ready() -> void:
	theme = UI.build()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Audio.music("none", 0.8)
	Audio.sfx("defeat")

	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("15181c"))
	grad.set_color(1, Color("3a2a22"))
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
	var ground := ColorRect.new()
	ground.color = Color("2a211c")
	ground.anchor_top = 0.86
	ground.anchor_right = 1.0
	ground.anchor_bottom = 1.0
	add_child(ground)
	var stamp := TextureRect.new()
	stamp.texture = UI.art_texture("stamp", "res://art/stamp.svg")
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.modulate = Color(0.42, 0.4, 0.4)
	stamp.anchor_left = 0.66
	stamp.anchor_right = 0.84
	stamp.anchor_top = 0.72
	stamp.anchor_bottom = 0.96
	add_child(stamp)
	UI.tilt(stamp, 82.0)   # tipped over in the dust

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 9, 34))
	center.add_child(UI.tilted(panel, -1.5))
	_card = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var stamp_box := PanelContainer.new()
	var ink := UI.card(Color.TRANSPARENT, UI.RUST, 0, 14, 5)
	ink.draw_center = false
	stamp_box.add_theme_stylebox_override("panel", ink)
	col.add_child(UI.tilted(stamp_box, -4.0))
	stamp_box.add_child(UI.label("OUT OF SERVICE", 60, UI.RUST, true))
	var line := UI.label("Stamp's lamp flickers out. The parcel is still sealed.", 20, UI.INK)
	col.add_child(line)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var has_save := UI.newest_slot() > 0
	var retry := UI.button("Retry from last save" if has_save else "Start over", 20, 260)
	retry.pressed.connect(_retry)
	row.add_child(retry)
	var title := UI.button("Title", 20, 160)
	title.pressed.connect(_to_title)
	row.add_child(title)
	buttons = [retry, title]
	retry.grab_focus.call_deferred()

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)


func _retry() -> void:
	Audio.sfx("confirm")
	var slot := UI.newest_slot()
	if slot > 0:
		Game.load_game(slot)
	else:
		Game.new_game()


func _to_title() -> void:
	Audio.sfx("cancel")
	Game.area_id = ""
	get_tree().change_scene_to_file.call_deferred(Game.TITLE_SCENE)
