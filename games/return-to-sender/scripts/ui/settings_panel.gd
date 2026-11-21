extends PanelContainer
## Settings: volumes, text speed and size, hold-to-skip, fullscreen, screen
## shake, and a Controls / How to play page. Every change is applied and saved
## at once. Emits `closed` on Back (or cancel, when handle_cancel is on).

signal closed

const UI := preload("res://scripts/ui/theme.gd")
const Settings := preload("res://scripts/ui/settings.gd")
const CONTROLS := [
	["Move", "WASD / arrow keys", "Left stick / D-pad"],
	["Talk, read, confirm", "E / Enter / Space", "A"],
	["Field ability", "Q / F", "X"],
	["Sync (battle timing)", "E / Enter / Space", "A"],
	["Choose in battle", "Arrow keys", "D-pad"],
	["Back", "Esc", "B"],
	["Pause menu", "Esc / P", "Start"],
	["Menu tabs", "Q / E", "LB / RB"],
	["Fullscreen", "F11", ""],
]
const HOW_TO := [
	"SYNC. Press confirm just as your attack lands for extra damage, and just as a hit lands on you to guard it.",
	"CHARGE AND HEAT. Skills spend the party's shared battery. Each robot heats up as it uses them; overheat and it vents for a turn, then hits harder.",
	"PARTS AND CHIPS. Fit parts to each robot's slots. Every enemy carries a chip; install chips into your Memory to change the rules.",
	"FIELD ABILITIES. Stamp flat-packs through slots, Howie smashes rubble, Mercy scans for what's hidden. Switch the leader to use theirs.",
]

## Inside another menu: no frame of its own, and that menu handles cancel.
var embedded := false
var handle_cancel := true
var first_focus: Control

var _main: VBoxContainer
var _controls: VBoxContainer
var _controls_button: Button


func _ready() -> void:
	theme = UI.build()
	if embedded:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 10)
	add_child(_main)

	_main.add_child(UI.label("SETTINGS", 30, UI.RUST, true))
	first_focus = _slider_row("Music", "music_volume", 0.0, 1.0, 0.05)
	_slider_row("Sound effects", "sfx_volume", 0.0, 1.0, 0.05)
	_slider_row("Text speed", "text_speed", 0.5, 2.0, 0.25)
	_choice_row("Text size", "text_size", ["normal", "large"])
	_choice_row("Hold to skip text", "hold_to_skip", [false, true])
	_choice_row("Fullscreen", "fullscreen", [false, true])
	_choice_row("Screen shake", "screen_shake", [true, false])
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_main.add_child(buttons)
	_controls_button = UI.button("Controls & how to play", 18, 260)
	_controls_button.pressed.connect(_show_controls)
	buttons.add_child(_controls_button)
	var back := UI.button("Back", 18, 140)
	back.pressed.connect(_close)
	buttons.add_child(back)

	_build_controls()
	if not embedded:
		first_focus.grab_focus.call_deferred()


func _slider_row(text: String, key: String, lo: float, hi: float, step: float) -> HSlider:
	var row := _row(text)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = float(Settings.value(key))
	slider.custom_minimum_size = Vector2(280, 30)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var shown := UI.label(_format(key, slider.value), 18, UI.INK_SOFT)
	shown.custom_minimum_size.x = 64
	row.add_child(shown)
	slider.value_changed.connect(func(v: float):
		_store(key, v)
		shown.text = _format(key, v)
		Audio.sfx("cursor"))
	return slider


## A button that cycles through `options` (the stored values).
func _choice_row(text: String, key: String, options: Array) -> Button:
	var row := _row(text)
	var button := UI.button(_choice_text(Settings.value(key)), 18, 130)
	button.pressed.connect(func():
		var i := options.find(Settings.value(key))
		var v = options[(i + 1) % options.size()]
		_store(key, v)
		button.text = _choice_text(v)
		Audio.sfx("confirm"))
	row.add_child(button)
	return button


func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_main.add_child(row)
	var name_label := UI.label(text, 19)
	name_label.custom_minimum_size.x = 220
	row.add_child(name_label)
	return row


func _store(key: String, v) -> void:
	Settings.set_value(key, v)
	Settings.apply()
	Settings.save_file()


func _choice_text(v) -> String:
	if v is bool:
		return "On" if v else "Off"
	return str(v).capitalize()


func _format(key: String, v: float) -> String:
	if key == "text_speed":
		return "%sx" % str(snappedf(v, 0.01))
	return "%d%%" % roundi(v * 100.0)


func _build_controls() -> void:
	_controls = VBoxContainer.new()
	_controls.add_theme_constant_override("separation", 8)
	_controls.visible = false
	add_child(_controls)
	_controls.add_child(UI.label("CONTROLS", 30, UI.RUST, true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 4)
	_controls.add_child(grid)
	for heading in ["", "KEYBOARD", "GAMEPAD"]:
		grid.add_child(UI.label(heading, 15, UI.POSTAL, true))
	for row in CONTROLS:
		grid.add_child(UI.label(row[0], 17, UI.INK, true))
		grid.add_child(UI.label(row[1], 17, UI.INK_SOFT))
		grid.add_child(UI.label(row[2], 17, UI.INK_SOFT))
	_controls.add_child(UI.label("HOW TO PLAY", 22, UI.RUST, true))
	for line in HOW_TO:
		var l := UI.label(line, 16, UI.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 560
		_controls.add_child(l)
	var back := UI.button("Back", 18, 140)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_hide_controls)
	_controls.add_child(back)


func showing_controls() -> bool:
	return _controls.visible


func show_controls() -> void:
	Audio.sfx("confirm")
	_main.visible = false
	_controls.visible = true
	_controls.get_child(_controls.get_child_count() - 1).grab_focus.call_deferred()


func _show_controls() -> void:
	show_controls()


func _hide_controls() -> void:
	Audio.sfx("cancel")
	_controls.visible = false
	_main.visible = true
	_controls_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	if _controls.visible:   # always ours, even inside another menu
		get_viewport().set_input_as_handled()
		_hide_controls()
	elif handle_cancel:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Audio.sfx("cancel")
	closed.emit()
