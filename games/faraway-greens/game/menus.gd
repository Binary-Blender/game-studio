extends Control
## The screens around the golf: title and course choice, the scorecard, pause, settings
## and how to play. Each show_*() replaces whatever was up; main.gd decides when.

signal course_chosen(id: String, first: int)
signal next_hole
signal restart
signal resume
signal to_title
signal quit

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Look := preload("res://game/look.gd")
const Round := preload("res://sim/round.gd")
const Ui := preload("res://game/ui.gd")

var _screen: Control
var _shade: ColorRect


func _ready() -> void:
	Ui.fill(self)
	_shade = ColorRect.new()
	_shade.color = Color(0.0, 0.06, 0.09, 0.45)
	Ui.fill(_shade)
	_shade.visible = false
	add_child(_shade)


func is_open() -> bool:
	return _screen != null


func close() -> void:
	if _screen != null:
		_screen.queue_free()
		_screen = null
	_shade.visible = false


func _open(shade: bool) -> Control:
	close()
	_shade.visible = shade
	# A dim screen also stops clicks reaching the course behind it.
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP if shade else Control.MOUSE_FILTER_IGNORE
	_screen = Control.new()
	Ui.fill(_screen)
	add_child(_screen)
	return _screen


func _centred(content: Control) -> void:
	var c := CenterContainer.new()
	Ui.fill(c)
	c.add_child(content)
	_screen.add_child(c)


# --- title ---------------------------------------------------------------------------------------

func show_title() -> void:
	var s := _open(false)
	var top := Ui.column(0)
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 30 if Settings.text_scale < 1.1 else 10
	var name_ := Ui.title("FARAWAY GREENS", 118)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(name_)
	s.add_child(top)

	var cards := Ui.row(24)
	cards.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	cards.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cards.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cards.offset_bottom = -112
	s.add_child(cards)
	for id: String in Course.names():
		cards.add_child(_course_card(id))

	# How hard to make it, just above: the cards show the best at the level that's chosen.
	var levels := Ui.column(4)
	levels.name = "Levels"
	levels.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	levels.grow_horizontal = Control.GROW_DIRECTION_BOTH
	levels.grow_vertical = Control.GROW_DIRECTION_BEGIN
	levels.offset_bottom = -112 - (478 if Settings.text_scale < 1.1 else 486) - 10
	var pick := _choice(Levels.LEVELS.map(func(l: Dictionary) -> String: return l.name), Settings.level, func(i: int) -> void:
		_set_and_apply("level", i)
		show_title())
	pick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for b: Button in pick.get_children():
		b.custom_minimum_size.x = 168
	levels.add_child(pick)
	var what := Ui.label(Levels.LEVELS[Settings.level].blurb, 23)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	what.add_theme_color_override("font_outline_color", Color(0, 0.08, 0.1, 0.7))
	what.add_theme_constant_override("outline_size", 8)
	levels.add_child(what)
	s.add_child(levels)

	var row := Ui.row(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -30
	row.add_child(Ui.button("How to play", show_help.bind(show_title)))
	row.add_child(Ui.button("Settings", show_settings.bind(show_title)))
	var full := Ui.button("Fullscreen", Settings.toggle_fullscreen)
	full.set_meta("shortcut", "toggle_fullscreen")
	row.add_child(full)
	row.add_child(Ui.button("Quit", func() -> void: quit.emit()))
	s.add_child(row)


func _course_card(id: String) -> Button:
	var spec := Course.read_spec(id)
	var best := Records.of(id, Settings.level)
	var par := Course.par_of(id)
	var b := Button.new()
	b.name = "Course_" + id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(420, 478 if Settings.text_scale < 1.1 else 486)
	Ui.dress(b)
	b.pressed.connect(func() -> void: Audio.play("click"))
	b.pressed.connect(func() -> void: course_chosen.emit(id, 0))
	var v := Ui.column(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(396, 223 if Settings.text_scale < 1.1 else 185)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var path := "res://assets/cards/%s.png" % id
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	v.add_child(picture)
	v.add_child(Ui.label(spec.name, 34))
	var blurb := Ui.label(spec.blurb, 21, Ui.SOFT, false)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.y = 58 if Settings.text_scale < 1.1 else 72      # two lines, so the cards line up
	v.add_child(blurb)
	var line := Ui.row(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(Ui.label("%d holes, par %d" % [Course.HOLES, par], 22, Ui.PAPER))
	if best.best > 0:
		var medal := Round.medal(best.best - par)
		line.add_child(Ui.label("Best %d, %s" % [best.best, medal], 22, Ui.MEDALS[medal]))
	v.add_child(line)
	# Straight to a later place, for the view or for practice.
	var places := Ui.row(6)
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in Course.LANDS[id].size():
		places.add_child(_place(id, i))
	v.add_child(places)
	return b


func _place(id: String, i: int) -> Button:
	var land: String = Course.LANDS[id][i]
	var spec := Course.read_spec(land)
	var b := Button.new()
	b.name = "Place_%s" % land
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(128, 96 if Settings.text_scale < 1.1 else 104)
	b.tooltip_text = "Start at hole %d, %s" % [i * Course.PER_LAND + 1, spec.get("land", spec.name)]
	Ui.dress(b)
	b.clip_contents = true
	var v := Ui.column(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(120, 62)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var path := "res://assets/cards/%s.png" % land
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	v.add_child(picture)
	var l := Ui.label("From hole %d" % (i * Course.PER_LAND + 1), 18, Ui.SOFT, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	b.add_child(v)
	b.pressed.connect(func() -> void: Audio.play("click"))
	b.pressed.connect(func() -> void: course_chosen.emit(id, i * Course.PER_LAND))
	return b


# --- the card ------------------------------------------------------------------------------------------

## Between holes, and at the end of a round.
func show_card(r: Round, best_hole: bool, best_round: bool) -> void:
	var holes := Course.all_holes(r.course.course_id)
	var over := r.hole_over and r.is_last_hole()
	var s := _open(false)
	var p := Ui.panel(26)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -40
	s.add_child(p)
	var v := Ui.column(12)
	p.add_child(v)
	var head := Ui.title("%s, %s" % [Course.read_spec(r.course.course_id).name, Levels.LEVELS[r.level].name], 40)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var g := GridContainer.new()
	g.columns = holes.size() + 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	g.add_child(Ui.label("Hole", 23, Ui.SOFT, false))
	for i in holes.size():
		var title := _cell("%d\n%s" % [i + 1, holes[i].name], 19, Ui.PAPER if i == r.hole else Ui.SOFT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size.x = 112 if Settings.text_scale < 1.1 else 128
		title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		g.add_child(title)
	g.add_child(_cell("Total", 23, Ui.SOFT))
	g.add_child(Ui.label("Par", 23, Ui.SOFT, false))
	var par := 0
	for h: Dictionary in holes:
		par += int(h.par)
		g.add_child(_cell(str(int(h.par)), 28, Ui.SOFT))
	g.add_child(_cell(str(par), 28, Ui.SOFT))
	g.add_child(Ui.label("You", 26))
	for i in holes.size():
		var text := "–"
		var colour := Ui.SOFT
		var k := i - r.from
		if k >= 0 and k < r.card.size():
			var d := int(r.card[k]) - int(holes[i].par)
			text = str(int(r.card[k]))
			colour = Ui.GOLD if d < 0 else Ui.PAPER if d == 0 else Color(1.0, 0.72, 0.6)
			text += "" if d == 0 else " (%+d)" % d
		g.add_child(_cell(text, 34, colour))
	g.add_child(_cell("%d" % r.total(), 34, Ui.PAPER))
	var notes: Array[String] = []
	if over and not r.is_whole():
		var d := r.against_par()
		notes.append("%s for %d holes" % ["Level par" if d == 0 else "%d under par" % -d if d < 0 else "%d over par" % d, r.card.size()])
		notes.append("play all nine for a medal")
	elif over:
		var d := r.against_par()
		var medal := Round.medal(d)
		var m := Ui.title("%s medal" % medal.capitalize(), 46, Ui.MEDALS[medal])
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(m)
		notes.append("%s for the round" % ("Level par" if d == 0 else "%d under par" % -d if d < 0 else "%d over par" % d))
		if best_round:
			notes.append("your best card yet")
		if medal != "gold":
			var need := Round.GOLD + d if medal == "silver" else d
			notes.append("%d stroke%s from %s" % [need, "" if need == 1 else "s", "gold" if medal == "silver" else "silver"])
	elif best_hole:
		notes.append("Your best on this hole")
	if not notes.is_empty():
		var n := Ui.label(". ".join(notes.map(func(t: String) -> String: return t[0].to_upper() + t.substr(1))) + ".", 24, Ui.SOFT, false)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
	var row := Ui.row(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	if over:
		row.add_child(Ui.button("Play it again", func() -> void: restart.emit(), 28, true))
		row.add_child(Ui.button("Another course", func() -> void: to_title.emit(), 28))
	else:
		row.add_child(Ui.button("Next hole", func() -> void: next_hole.emit(), 30, true))
	for b: Button in row.get_children():
		b.custom_minimum_size = Vector2(220, 60)


func _cell(text: String, px: int, colour: Color) -> Label:
	var l := Ui.label(text, px, colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


# --- pause, settings, help ---------------------------------------------------------------------------------

## where: the course and the level, in words.
func show_pause(where: String) -> void:
	_open(true)
	var p := Ui.panel(30)
	var v := Ui.column(12)
	v.custom_minimum_size.x = 340
	p.add_child(v)
	var head := Ui.title("Paused", 48)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var sub := Ui.label(where, 24, Ui.SOFT, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(Ui.button("Carry on", func() -> void: resume.emit(), 28, true))
	v.add_child(Ui.button("How to play", show_help.bind(show_pause.bind(where))))
	v.add_child(Ui.button("Settings", show_settings.bind(show_pause.bind(where))))
	v.add_child(Ui.button("Start this course again", func() -> void: restart.emit()))
	v.add_child(Ui.button("Leave the course", func() -> void: to_title.emit()))
	_centred(p)


func show_help(back: Callable) -> void:
	_open(true)
	var p := Ui.panel(34)
	var v := Ui.column(12)
	v.custom_minimum_size.x = 860 if Settings.text_scale < 1.1 else 1340
	p.add_child(v)
	v.add_child(Ui.title("How to play", 46))
	for line: Array in [
		["Aim", "Point at the ground where you want the ball to land. The game picks a club to suit."],
		["Swing", "Click and the bar climbs: click again at the white marker for power. Then it falls: click as it meets the line at the bottom for a straight shot."],
		["Putt", "On the green it's two clicks: only Hard and Nightmare ask for the accuracy click too. The drifting dots show which way the ground falls."],
		["Judge it", "The arc allows for hills but not for wind, and the ball rolls on after it lands."],
		["Look round", "Drag with the right mouse button, or use the arrows. Overview shows the whole hole."],
		["Gold rings", "Fly through one for a mulligan, which takes back your last shot."],
		["Trouble", "Water, cloud, lava or a lost ball costs a stroke, and you play again from the same spot. Ten strokes is the most a hole can cost."],
		["Difficulty", "Harder levels have a faster bar, more wind, and firmer ground that lets the ball run. Each keeps its own best scores. Change it on the title screen."],
	]:
		var h := Ui.row(18)
		var a := Ui.label(line[0], 25, Ui.GOLD)
		a.custom_minimum_size.x = 130
		a.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var b := Ui.label(line[1], 24, Ui.PAPER, false)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(b)
		v.add_child(h)
	v.add_child(Ui.button("Back", back, 26, true))
	_centred(p)


func show_settings(back: Callable) -> void:
	_open(true)
	var p := Ui.panel(34)
	var v := Ui.column(14)
	v.custom_minimum_size.x = 640
	p.add_child(v)
	v.add_child(Ui.title("Settings", 46))
	for item: Array in [["volume", "Everything"], ["music", "Music"], ["effects", "Sounds"]]:
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.get(item[0])
		slider.custom_minimum_size = Vector2(340, 40)
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(x: float) -> void:
			Settings.set(item[0], x)
			Settings.apply()
			Settings.save_settings())
		v.add_child(_setting(item[1], slider))
	v.add_child(_setting("Picture", _choice(["Fast", "Balanced", "Best"], Settings.picture, func(i: int) -> void: _set_and_apply("picture", i))))
	v.add_child(_setting("Text size", _choice(["Normal", "Large"], 1 if Settings.text_scale > 1.1 else 0, func(i: int) -> void:
		_set_and_apply("text_scale", 1.25 if i == 1 else 1.0)
		show_settings(back))))
	v.add_child(_setting("Calm effects", _choice(["Off", "On"], 1 if Settings.calm else 0, func(i: int) -> void: _set_and_apply("calm", i == 1))))
	v.add_child(_setting("Window", _choice(["Window", "Fullscreen"], 1 if Settings.fullscreen else 0, func(i: int) -> void: _set_and_apply("fullscreen", i == 1))))
	v.add_child(Ui.button("Back", back, 26, true))
	_centred(p)


func _set_and_apply(key: String, value: Variant) -> void:
	Settings.set(key, value)
	Settings.apply()
	Settings.save_settings()


func _setting(text: String, control: Control) -> Control:
	var h := Ui.row(20)
	var l := Ui.label(text, 26)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(control)
	return h


func _choice(names: Array, now: int, chosen: Callable) -> Control:
	var h := Ui.row(6)
	var buttons: Array[Button] = []
	for i in names.size():
		var b := Ui.button(names[i], func() -> void: pass, 23, i == now)
		b.custom_minimum_size = Vector2(112, 48)
		buttons.append(b)
		b.pressed.connect(func() -> void:
			for k in buttons.size():
				Ui.dress(buttons[k], k == i)
			chosen.call(i))
		h.add_child(b)
	return h
