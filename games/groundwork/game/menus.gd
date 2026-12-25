extends CanvasLayer
## The title, how to play, settings, the pause menu and the end of a site. One panel at a time
## over the live site.

const Ui := preload("res://game/ui.gd")

signal start(timed: bool)
signal resume
signal leave

const HOW := [
	["The job", "The river is coming up and there's a hole in the levee. Fill it before the water gets here."],
	["The crew", "Click a machine, then click what it should work on. It keeps at it until you say otherwise."],
	["The dirt", "The excavator digs and loads. Trucks haul and tip. The bulldozer pushes what they tip into shape."],
	["The motel", "There isn't enough dirt. Pull the motel down and haul that too."],
	["The ditch", "Trucks from the motel have to drive round the drainage ditch. Unless somebody fills it in."],
]

var open := ""

var _root: Control
var _shade: ColorRect
var _back := ""


func _ready() -> void:
	layer = 5
	_root = Ui.fill(Control.new())
	add_child(_root)


func _clear(name: String, shade := 0.45) -> void:
	open = name
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	if name == "":
		return
	_shade = ColorRect.new()
	_shade.color = Color(0.03, 0.03, 0.035, shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_shade)


func close() -> void:
	_clear("")


func _panel(width := 620) -> VBoxContainer:
	var p := Ui.panel(28)
	p.custom_minimum_size.x = width
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(p)
	var v := Ui.column(12)
	p.add_child(v)
	return v


func _words(text: String, px := 23, colour := Ui.SOFT) -> Label:
	var l := Ui.label(text, px, colour, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func loading() -> void:
	_clear("loading", 1.0)
	var l := Ui.title("Groundwork", 64)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(l)


func title() -> void:
	_clear("title", 0.12)
	var v := Ui.column(12)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.offset_left = 90
	v.custom_minimum_size.x = 400
	_root.add_child(v)
	v.add_child(Ui.title("Groundwork", 96))
	var tag := Ui.label("Knock it down. Use every piece.", 30, Ui.ORANGE)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	v.add_child(tag)
	v.add_child(_gap(18))
	v.add_child(Ui.button("Beat the river", func() -> void: start.emit(true), 30, true))
	v.add_child(Ui.button("No clock", func() -> void: start.emit(false), 28))
	v.add_child(Ui.button("How to play", func() -> void: how("title"), 28))
	v.add_child(Ui.button("Settings", func() -> void: settings("title"), 28))
	v.add_child(Ui.button("Quit", Audio.quit_game, 28))
	var version := Ui.label("Prototype %s" % ProjectSettings.get_setting("application/config/version"), 18, Ui.SOFT, false)
	v.add_child(version)


func _gap(px: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = px
	return c


func how(back: String) -> void:
	_clear("how", 0.55)
	_back = back
	var v := _panel(760)
	v.add_child(Ui.title("How to play", 44))
	for h: Array in HOW:
		var row := Ui.row(18)
		var name := Ui.label(h[0], 24, Ui.ORANGE)
		name.custom_minimum_size.x = 120
		name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		row.add_child(name)
		var words := _words(h[1])
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		v.add_child(row)
	v.add_child(_words("Drag the ground to move the view, roll the wheel to zoom, and drag with the right button to turn.", 21))
	_back_button(v)


func _back_button(v: VBoxContainer) -> void:
	var b := Ui.button("Back", go_back, 26, true)
	b.set_meta("shortcut", "back")
	v.add_child(b)


func go_back() -> void:
	match _back:
		"title": title()
		"pause": pause()


func pause() -> void:
	_clear("pause", 0.45)
	var v := _panel(420)
	v.add_child(Ui.title("Taking five", 44))
	var b := Ui.button("Back to work", func() -> void: resume.emit(), 28, true)
	b.set_meta("shortcut", "back")
	v.add_child(b)
	v.add_child(Ui.button("How to play", func() -> void: how("pause")))
	v.add_child(Ui.button("Settings", func() -> void: settings("pause")))
	v.add_child(Ui.button("Start this site again", func() -> void: start.emit(_timed)))
	v.add_child(Ui.button("Leave the site", func() -> void: leave.emit()))


var _timed := true

func playing(timed: bool) -> void:
	_timed = timed
	close()


func settings(back: String) -> void:
	_clear("settings", 0.55)
	_back = back
	var v := _panel(620)
	v.add_child(Ui.title("Settings", 44))
	for s: Array in [["volume", "Volume"], ["effects", "Machines and noise"], ["music", "Music"]]:
		v.add_child(_slider(s[0], s[1]))
	v.add_child(_choice("Picture", ["Fast", "Balanced", "Best"], Settings.picture, func(i: int) -> void: Settings.picture = i))
	v.add_child(_choice("Words", ["Normal", "Large"], 1 if Settings.text_scale > 1.1 else 0, func(i: int) -> void:
		Settings.text_scale = 1.25 if i == 1 else 1.0
		settings.call_deferred(_back)))
	v.add_child(_choice("Camera shake", ["On", "Off"], 1 if Settings.calm else 0, func(i: int) -> void: Settings.calm = i == 1))
	var full := Ui.button("Leave full screen" if Settings.fullscreen else "Full screen", func() -> void:
		Settings.toggle_fullscreen()
		settings.call_deferred(_back))
	full.set_meta("shortcut", "toggle_fullscreen")
	v.add_child(full)
	_back_button(v)


func _slider(key: String, name: String) -> Control:
	var row := Ui.row(16)
	var l := Ui.label(name, 24)
	l.custom_minimum_size.x = 210
	row.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Settings.get(key)
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(0, 48)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(x: float) -> void:
		Settings.set(key, x)
		Settings.apply()
		Settings.save_settings())
	row.add_child(s)
	return row


func _choice(name: String, options: Array, now: int, pick: Callable) -> Control:
	var row := Ui.row(8)
	var l := Ui.label(name, 24)
	l.custom_minimum_size.x = 218
	row.add_child(l)
	var all: Array = []
	for i in options.size():
		var b := Ui.button(options[i], func() -> void:
			pick.call(i)
			Settings.apply()
			Settings.save_settings()
			for k in all.size():
				Ui.dress(all[k], k == i), 24)
		Ui.dress(b, i == now)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		all.append(b)
		row.add_child(b)
	return row


## How it went. `s` is the finished site.
func result(s) -> void:
	_clear("result", 0.4)
	var v := _panel(600)
	v.add_child(Ui.title("The levee held" if s.held else "The river got through", 48, Ui.GOOD if s.held else Ui.BAD))
	v.add_child(_words("The town never got its feet wet. There's nothing left of the motel but a line on the map." if s.held and s.buildings[0].gone() else ("The town never got its feet wet." if s.held else "Water finds the lowest spot. Watch the shortest bar on the levee, and keep every machine busy.")))
	var moved := 0.0
	var trips := 0
	var held := 0.0
	var all := 0.0
	for m in s.machines:
		held += m.held
		all += m.held + m.working
	for t in s.trucks():
		moved += t.carried
		trips += t.trips
	for row: Array in [["Hauled", "%d cubic metres in %d loads" % [moved, trips]], ["Levee", "%d%% built, %.1f m at its lowest" % [s.levee.share() * 100.0, s.levee.lowest()]], ["Time on site", "%d:%02d" % [int(s.time) / 60, int(s.time) % 60]], ["Machines busy", "%d%% of the time" % (100.0 * (1.0 - held / maxf(all, 1.0)))]]:
		var h := Ui.row(16)
		var l := Ui.label(row[0], 24, Ui.SOFT, false)
		l.custom_minimum_size.x = 190
		h.add_child(l)
		h.add_child(Ui.label(row[1], 24))
		v.add_child(h)
	v.add_child(_gap(6))
	v.add_child(Ui.button("Do it again", func() -> void: start.emit(_timed), 28, true))
	var b := Ui.button("Leave the site", func() -> void: leave.emit())
	b.set_meta("shortcut", "back")
	v.add_child(b)
