extends PanelContainer
## Settings: music and sound volume, text speed, fullscreen, screen shake.
## Every change is applied and saved at once. Emits `closed` on Back (or
## cancel, when handle_cancel is on).

signal closed

const UI := preload("res://scripts/ui/theme.gd")
const Settings := preload("res://scripts/ui/settings.gd")

## Inside another menu: no frame of its own, and that menu handles cancel.
var embedded := false
var handle_cancel := true
var first_focus: Control


func _ready() -> void:
	theme = UI.build()
	if embedded:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	col.add_child(UI.label("SETTINGS", 30, UI.RUST, true))
	first_focus = _slider_row(col, "Music", "music_volume", 0.0, 1.0, 0.05)
	_slider_row(col, "Sound effects", "sfx_volume", 0.0, 1.0, 0.05)
	_slider_row(col, "Text speed", "text_speed", 0.5, 2.0, 0.25)
	_toggle_row(col, "Fullscreen", "fullscreen")
	_toggle_row(col, "Screen shake", "screen_shake")
	var back := UI.button("Back", 20, 160)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_close)
	col.add_child(back)
	if not embedded:
		first_focus.grab_focus.call_deferred()


func _slider_row(col: Container, text: String, key: String, lo: float, hi: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var name_label := UI.label(text, 20)
	name_label.custom_minimum_size.x = 200
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = float(Settings.value(key))
	slider.custom_minimum_size = Vector2(300, 30)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var shown := UI.label(_format(key, slider.value), 18, UI.INK_SOFT)
	shown.custom_minimum_size.x = 64
	row.add_child(shown)
	slider.value_changed.connect(func(v: float):
		Settings.set_value(key, v)
		Settings.apply()
		Settings.save_file()
		shown.text = _format(key, v)
		Audio.sfx("cursor"))
	return slider


func _toggle_row(col: Container, text: String, key: String) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var name_label := UI.label(text, 20)
	name_label.custom_minimum_size.x = 200
	row.add_child(name_label)
	var toggle := UI.button("On" if Settings.value(key) else "Off", 18, 110)
	toggle.pressed.connect(func():
		var on := not bool(Settings.value(key))
		Settings.set_value(key, on)
		Settings.apply()
		Settings.save_file()
		toggle.text = "On" if on else "Off"
		Audio.sfx("confirm"))
	row.add_child(toggle)
	return toggle


func _format(key: String, v: float) -> String:
	if key == "text_speed":
		return "%sx" % str(snappedf(v, 0.01))
	return "%d%%" % roundi(v * 100.0)


func _unhandled_input(event: InputEvent) -> void:
	if handle_cancel and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Audio.sfx("cancel")
	closed.emit()
