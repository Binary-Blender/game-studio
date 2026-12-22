extends ColorRect
## The Settings card: Master, Music and Effects volume sliders, mouse speed, fullscreen,
## text size and calm effects. Opened from the title and from the pause menu; it dims what's behind it
## and closes with Done. Changes are heard at once and saved on close; a new text size
## rebuilds the screen behind.

## rebuild: the text size changed, so the screen behind should rebuild itself.
signal closed(rebuild: bool)

const Style := preload("res://scripts/ui/style.gd")
## [setting, label] for each volume slider (Settings.BUSES).
const ROWS := [["volume", "Master volume"], ["music", "Music"], ["effects", "Sound effects"]]

var sliders := {}
var fullscreen_button: Button
var text_button: Button
var calm_button: Button
## The text size when the panel opened: if it changed, the screen behind rebuilds on close.
var text_scale_at_open := 1.0


func _ready() -> void:
	color = Color(0.05, 0.07, 0.1, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var settings: Node = get_tree().root.get_node("Settings")
	text_scale_at_open = float(settings.text_scale)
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
	var mouse_line := HBoxContainer.new()
	mouse_line.add_theme_constant_override("separation", 16)
	column.add_child(mouse_line)
	var mouse_name := Style.label("Mouse speed", 20)
	mouse_name.custom_minimum_size = Vector2(190, 0)
	mouse_line.add_child(mouse_name)
	var mouse_slider := HSlider.new()
	mouse_slider.min_value = 0.4
	mouse_slider.max_value = 2.0
	mouse_slider.step = 0.1
	mouse_slider.custom_minimum_size = Vector2(300, 40)
	mouse_slider.focus_mode = FOCUS_NONE
	mouse_slider.value = float(settings.mouse)
	mouse_slider.value_changed.connect(func(v: float) -> void: settings.mouse = v)
	mouse_line.add_child(mouse_slider)
	sliders["mouse"] = mouse_slider
	fullscreen_button = Style.button("", Vector2(300, 52))
	fullscreen_button.pressed.connect(func() -> void:
		settings.toggle_fullscreen()
		_label_fullscreen())
	column.add_child(fullscreen_button)
	text_button = Style.button("", Vector2(300, 52))
	text_button.pressed.connect(func() -> void:
		settings.text_scale = 1.0 if settings.text_scale > 1.1 else 1.25
		_label_toggles())
	column.add_child(text_button)
	calm_button = Style.button("", Vector2(300, 52))
	calm_button.pressed.connect(func() -> void:
		settings.calm = not settings.calm
		_label_toggles())
	column.add_child(calm_button)
	_label_fullscreen()
	_label_toggles()
	var done := Style.primary("Done")
	done.pressed.connect(close)
	column.add_child(done)


## Esc closes the panel (only the panel: not the pause card under it, nor the game).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back") and not is_queued_for_deletion():
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	get_tree().root.get_node("Settings").save_settings()
	var rebuild := text_changed()
	queue_free()
	closed.emit(rebuild)


func _on_slider(value: float, setting: String) -> void:
	var settings: Node = get_tree().root.get_node("Settings")
	settings.set(setting, value)
	settings.apply()


func _label_toggles() -> void:
	var settings: Node = get_tree().root.get_node("Settings")
	text_button.text = "Text size: %s" % ("large" if settings.text_scale > 1.1 else "normal")
	calm_button.text = "Calm effects: %s" % ("on" if settings.calm else "off")


## True when the text size changed while the panel was open (the screen should rebuild).
func text_changed() -> bool:
	return not is_equal_approx(float(get_tree().root.get_node("Settings").text_scale), text_scale_at_open)


func _label_fullscreen() -> void:
	fullscreen_button.text = "Fullscreen: %s" % ("on" if get_tree().root.get_node("Settings").fullscreen else "off")


## A click after letting go of a slider, so the new effects volume can be heard.
func _audio_click() -> void:
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio != null:
		audio.play("click")
