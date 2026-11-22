extends ColorRect
## The Settings card: Master, Music and Effects volume sliders, and fullscreen. Opened
## from the title and from the pause menu; it dims what's behind it and closes with
## Done. Changes are heard at once and saved on close.

signal closed

const Style := preload("res://scripts/ui/style.gd")
const ROWS := [["volume", "Master volume"], ["music", "Music"], ["effects", "Sound effects"]]

var sliders := {}
var fullscreen_button: Button


func _ready() -> void:
	color = Color(0.05, 0.07, 0.1, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var settings: Node = get_tree().root.get_node("Settings")
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	card.add_child(column)
	column.add_child(Style.label("Settings", 36, Style.TEXT, true))
	for row: Array in ROWS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		column.add_child(line)
		var name := Style.label(row[1], 20)
		name.custom_minimum_size = Vector2(190, 0)
		line.add_child(name)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(300, 40)
		slider.focus_mode = FOCUS_NONE
		slider.value = float(settings.get(row[0]))
		slider.value_changed.connect(_on_slider.bind(row[0]))
		slider.drag_ended.connect(func(_changed: bool) -> void: _audio_click())
		line.add_child(slider)
		sliders[row[0]] = slider
	fullscreen_button = Style.button("", Vector2(300, 52))
	fullscreen_button.pressed.connect(func() -> void:
		settings.toggle_fullscreen()
		_label_fullscreen())
	column.add_child(fullscreen_button)
	_label_fullscreen()
	var done := Style.primary("Done")
	done.pressed.connect(close)
	column.add_child(done)


func close() -> void:
	get_tree().root.get_node("Settings").save_settings()
	closed.emit()
	queue_free()


func _on_slider(value: float, setting: String) -> void:
	var settings: Node = get_tree().root.get_node("Settings")
	settings.set(setting, value)
	settings.apply()


func _label_fullscreen() -> void:
	fullscreen_button.text = "Fullscreen: %s" % ("on" if get_tree().root.get_node("Settings").fullscreen else "off")


## A click after letting go of a slider, so the new effects volume can be heard.
func _audio_click() -> void:
	get_tree().root.get_node("Audio").play("click")
