extends Control
## Everything over the picture while you play: the hole, the wind, the clubs, the swing
## bar, distances out in the world, and the big words when something happens.

signal menu_pressed

const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")
const Play := preload("res://game/play.gd")
const Swing := preload("res://sim/swing.gd")
const Ui := preload("res://game/ui.gd")

const BAR := Vector2(620, 34)

var play: Play
var club_buttons: Array[Button] = []
var overview_button: Button
var mulligan_button: Button
var cancel_button: Button
var swing_button: Button

var _hole: Label
var _score: Label
var _bar: Control
var _world: Control
var _wind: Control
var _hint: Label
var _big: Label
var _small: Label
var _words: Tween
var _clubs: Container
var _tools: Container
var _turning := 0.0


func setup(play_: Play) -> void:
	play = play_
	Ui.fill(self)
	_world = Control.new()
	Ui.fill(_world)
	_world.draw.connect(_draw_world)
	add_child(_world)
	_corner()
	_right_corner()
	_club_row()
	_tool_row()
	_bar = Control.new()
	Ui.fill(_bar)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	# The bar is a button too: clicking it is the same as clicking the course.
	swing_button = Button.new()
	swing_button.flat = true
	swing_button.focus_mode = Control.FOCUS_NONE
	swing_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	swing_button.set_meta("shortcut", "swing")
	swing_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	swing_button.offset_left = -BAR.x / 2.0
	swing_button.offset_right = BAR.x / 2.0
	swing_button.offset_top = -113
	swing_button.offset_bottom = -69
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		swing_button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	swing_button.pressed.connect(play.press)
	swing_button.button_up.connect(play.release)
	swing_button.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			play.cancel_swing())
	add_child(swing_button)
	_hint = Ui.label("", 24, Ui.PAPER, false)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0.08, 0.1, 0.7))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_hint)
	_big = Ui.title("", 104)
	_small = Ui.label("", 32, Ui.PAPER)
	for l: Label in [_big, _small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.modulate.a = 0.0
		add_child(l)
	_small.add_theme_color_override("font_outline_color", Color(0, 0.08, 0.1, 0.7))
	_small.add_theme_constant_override("outline_size", 8)
	_big.offset_top = 150
	_small.offset_top = 290
	play.said.connect(say)
	play.phase_changed.connect(refresh)
	refresh()


func _corner() -> void:
	var p := Ui.panel(16)
	p.position = Vector2(24, 24)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := Ui.column(0)
	_hole = Ui.label("", 30)
	_score = Ui.label("", 23, Ui.SOFT, false)
	v.add_child(_hole)
	v.add_child(_score)
	p.add_child(v)
	add_child(p)


func _right_corner() -> void:
	var h := Ui.row(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.offset_right = -24
	h.offset_top = 24
	h.mouse_filter = Control.MOUSE_FILTER_STOP      # a near miss between buttons isn't a swing
	add_child(h)
	_wind = Control.new()
	_wind.custom_minimum_size = Vector2(150, 62)
	_wind.tooltip_text = "The wind pushes the ball this way while it's in the air. The aiming arc doesn't allow for it: you do."
	_wind.draw.connect(_draw_wind)
	h.add_child(_wind)
	var menu := Ui.button("Menu", func() -> void: menu_pressed.emit())
	menu.custom_minimum_size = Vector2(104, 62)
	menu.set_meta("shortcut", "back")
	h.add_child(menu)


func _club_row() -> void:
	_clubs = Ui.row(8)
	_clubs.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_clubs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_clubs.offset_left = 24
	_clubs.offset_bottom = -24
	_clubs.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_clubs)
	for i in Defs.CLUBS.size():
		var b := Ui.button("", play.take_club.bind(i), 23)
		b.custom_minimum_size = Vector2(94, 74)
		b.tooltip_text = "The game picks a club to suit the spot you point at. Pick one yourself and it stays for this shot."
		_clubs.add_child(b)
		club_buttons.append(b)


func _tool_row() -> void:
	var v := Ui.column(8)
	_tools = v
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.offset_right = -24
	v.offset_bottom = -24
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(v)
	mulligan_button = Ui.button("Mulligan", play.use_mulligan, 24)
	mulligan_button.tooltip_text = "Take back your last shot, stroke and all. Fly through a gold ring to earn another."
	v.add_child(mulligan_button)
	overview_button = Ui.button("Overview", play.toggle_overview, 24)
	overview_button.set_meta("shortcut", "overview")
	overview_button.tooltip_text = "See the hole from above. You can aim from up there too."
	v.add_child(overview_button)
	var h := Ui.row(8)
	for side: float in [-1.0, 1.0]:
		var b := Ui.button("◀" if side < 0.0 else "▶", func() -> void: pass, 24)
		b.custom_minimum_size = Vector2(88, 52)
		b.tooltip_text = "Look round (or drag with the right mouse button; the wheel moves closer and further)."
		b.button_down.connect(func() -> void: _turning = side)
		b.button_up.connect(func() -> void: _turning = 0.0)
		h.add_child(b)
	v.add_child(h)
	cancel_button = Ui.button("Cancel", play.cancel_swing, 22)
	cancel_button.custom_minimum_size = Vector2(184, 52)
	cancel_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cancel_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cancel_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cancel_button.offset_right = -24
	cancel_button.offset_bottom = -24
	add_child(cancel_button)


## Everything that changes between shots rather than every frame.
func refresh() -> void:
	if play == null or play.round_ == null:
		return
	var r := play.round_
	var course := play.view.course
	_hole.text = "%d   %s" % [r.hole + 1, course.holes[r.hole].name]
	var so_far := "" if r.card.is_empty() else "    Round %s" % Defs.to_par(r.against_par())
	_score.text = "Par %d    Stroke %d%s" % [r.par(), r.strokes + (1 if r.can_swing() else 0), so_far]
	var aiming := play.phase == Play.AIM
	_clubs.visible = play.phase in [Play.AIM, Play.POWER, Play.ACCURACY]
	_tools.visible = aiming or play.phase == Play.SHOW_PENALTY
	cancel_button.visible = play.phase == Play.POWER
	mulligan_button.text = "Mulligan  ×%d" % r.mulligans
	mulligan_button.disabled = not r.can_mulligan()
	overview_button.disabled = not aiming
	match play.phase:
		Play.INTRO: _hint.text = "Click to skip"
		Play.POWER: _hint.text = "Click for power"
		Play.ACCURACY: _hint.text = "Click in the gold"
		Play.WATCH: _hint.text = "Hold the button to hurry"
		_: _hint.text = ""
	# Beside the bars while they're up, so it never sits on the ball.
	var beside := play.phase in [Play.POWER, Play.ACCURACY]
	_hint.grow_horizontal = Control.GROW_DIRECTION_END if beside else Control.GROW_DIRECTION_BOTH
	_hint.offset_left = 236.0 if beside else 0.0
	_hint.offset_right = _hint.offset_left
	_hint.offset_top = -178.0 if beside else -64.0
	_hint.offset_bottom = _hint.offset_top + 36.0
	if play.phase == Play.AIM:
		_hint.offset_top = -170.0
		_hint.offset_bottom = -134.0
	swing_button.visible = play.phase in [Play.AIM, Play.POWER, Play.ACCURACY]
	_wind.queue_redraw()


func _process(delta: float) -> void:
	if play == null or play.round_ == null:
		return
	if _turning != 0.0:
		play.rig.turn(_turning * delta * 1.3)
	for i in club_buttons.size():
		var b := club_buttons[i]
		var reach := Swing.reach(play.view.course, i, play.lie)
		b.text = "%s\n%d m" % [Defs.CLUBS[i].name, roundi(reach)]
		b.modulate = Color.WHITE if i == play.club else Color(1, 1, 1, 0.62)
	overview_button.text = "Back to ball" if play.overview else "Overview"
	if play.phase == Play.AIM:
		_hint.text = "Point at a spot, then click to swing" if play.round_.hole == 0 and play.round_.strokes == 0 else ""
	_world.queue_redraw()
	_bar.queue_redraw()


## Big words across the top of the picture.
func say(text: String, small: String, colour: Color) -> void:
	_big.text = text
	_big.add_theme_color_override("font_color", colour)
	_small.text = small
	if _words != null:
		_words.kill()
	_words = create_tween().set_parallel()
	_big.modulate.a = 1.0
	_small.modulate.a = 1.0
	_big.pivot_offset = _big.size / 2.0
	_big.scale = Vector2.ONE * 0.6
	_words.tween_property(_big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_words.tween_property(_big, "modulate:a", 0.0, 0.5).set_delay(1.7)
	_words.tween_property(_small, "modulate:a", 0.0, 0.5).set_delay(1.9)


# --- drawn by hand ----------------------------------------------------------------------------------

func _text(on: Control, at: Vector2, text: String, px: int, colour := Ui.PAPER, centre := true) -> void:
	var font := Look.font()
	var size_ := Ui.size(px)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var p := at - Vector2(wide / 2.0 if centre else 0.0, 0)
	on.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 7, Color(0, 0.08, 0.1, 0.75))
	on.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, colour)


## Labels pinned to places in the world: the flag, the marker, the ring.
func _draw_world() -> void:
	if play.phase == Play.IDLE or play.phase == Play.OVER or play.phase == Play.INTRO:
		return
	var cam := play.rig.camera
	var ball := play.round_.ball
	var view := _world.size
	var top := ball.cup + Vector3(0, 9.6, 0)
	var flat := Vector2(ball.cup.x - ball.pos.x, ball.cup.z - ball.pos.z).length()
	if not cam.is_position_behind(top):
		var p := cam.unproject_position(top)
		var corner := p.x < _hole.size.x + 110.0 or p.x > view.x - 330.0
		p = p.clamp(Vector2(60, 156 if corner else 40), view - Vector2(60, 240))
		_text(_world, p, "%d m" % roundi(flat), 24)
		_world.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 9), p + Vector2(7, 9), p + Vector2(0, 19)]), Color(1.0, 0.3, 0.22))
	if play.phase != Play.AIM:
		return
	var land := play.marks.landing
	if not cam.is_position_behind(land):
		var p := cam.unproject_position(land)
		if Rect2(Vector2.ZERO, view).has_point(p):
			var d := Vector2(land.x - ball.pos.x, land.z - ball.pos.z).length()
			var rise := roundi(land.y - ball.pos.y + Defs.BALL_R)
			var where := "Water" if play.view.course.is_wet(land.x, land.z) else str(Defs.GROUND[Defs.STONE if land.y > play.view.course.height(land.x, land.z) + 0.5 else play.view.course.ground(land.x, land.z)].name)
			var text := "%d m   %s" % [roundi(d), where]
			if absi(rise) >= 2:
				text += "   %s%d m" % ["▲" if rise > 0 else "▼", absi(rise)]
			_text(_world, p + Vector2(0, 46), text, 24, Color(1.0, 0.62, 0.45) if play.too_far() or where == "Water" else Ui.PAPER)
			if play.too_far():
				_text(_world, p + Vector2(0, 74), "As far as it goes", 20, Color(1.0, 0.62, 0.45))


func _draw_wind() -> void:
	var s := _wind.size
	_wind.draw_style_box(Ui.box(), Rect2(Vector2.ZERO, s))
	var w: Array = play.view.course.holes[play.round_.hole].wind
	var force := Vector2(w[0], w[1])
	if force.length() < 0.05:
		_text(_wind, Vector2(s.x / 2.0, 40), "No wind", 23, Ui.SOFT)
		return
	# Up is the way the camera faces.
	var a := force.angle() - play.rig.yaw - PI / 2.0
	var c := Vector2(36, s.y / 2.0)
	var tip := Vector2(cos(a), sin(a))
	var side := Vector2(-tip.y, tip.x)
	_wind.draw_line(c - tip * 17.0, c + tip * 8.0, Ui.GOLD, 5.0, true)
	_wind.draw_colored_polygon(PackedVector2Array([c + tip * 20.0, c + tip * 5.0 + side * 10.0, c + tip * 5.0 - side * 10.0]), Ui.GOLD)
	var words := ["Breeze", "Wind", "Strong"]
	_text(_wind, Vector2(100, 39), words[clampi(int(force.length() / 0.9), 0, 2)], 23, Ui.PAPER)


func _draw_bar() -> void:
	_wind.queue_redraw()
	if not play.phase in [Play.AIM, Play.POWER, Play.ACCURACY, Play.DOWNSWING]:
		return
	var view := _bar.size
	var at := Vector2((view.x - BAR.x) / 2.0, view.y - 108.0)
	var live := play.phase != Play.AIM
	var dim := 1.0 if live else 0.72
	_bar.draw_style_box(Ui.box(Color(0.03, 0.1, 0.13, 0.85 * dim), 17, 0, Color(1, 1, 1, 0.3 * dim)), Rect2(at - Vector2(5, 5), BAR + Vector2(10, 10)))
	var reach := Swing.reach(play.view.course, play.club, play.lie)
	if live:
		var fill := maxf(BAR.y, BAR.x * play.meter)
		var c := Color(0.35, 0.85, 0.4).lerp(Color(1.0, 0.8, 0.2), clampf(play.meter * 2.0 - 0.6, 0.0, 1.0)).lerp(Color(1.0, 0.35, 0.2), clampf(play.meter * 3.0 - 2.0, 0.0, 1.0))
		_bar.draw_style_box(Ui.box(c, 14, 0, Color(1, 1, 1, 0)), Rect2(at, Vector2(fill, BAR.y)))
	for i in range(1, 5):
		var x := at.x + BAR.x * i / 4.0
		if i < 4:
			_bar.draw_line(Vector2(x, at.y + 3), Vector2(x, at.y + BAR.y - 3), Color(1, 1, 1, 0.35 * dim), 2.0)
		_text(_bar, Vector2(x - (12 if i == 4 else 0), at.y + BAR.y + 30), "%d m" % roundi(reach * i / 4.0), 19, Color(Ui.SOFT, dim))
	# The power that lands on the marker.
	if not play.too_far():
		var x := at.x + BAR.x * play.needed
		_bar.draw_rect(Rect2(x - 2.5, at.y - 5, 5, BAR.y + 10), Ui.PAPER)
		_bar.draw_colored_polygon(PackedVector2Array([Vector2(x - 11, at.y - 21), Vector2(x + 11, at.y - 21), Vector2(x, at.y - 6)]), Ui.PAPER)
	if play.phase == Play.POWER or (play.phase == Play.DOWNSWING and play.club == Defs.PUTTER):
		var x := at.x + BAR.x * play.meter
		_bar.draw_rect(Rect2(x - 3, at.y - 9, 6, BAR.y + 18), Ui.GOLD)
	elif live:
		_draw_accuracy(Vector2(view.x / 2.0, at.y - 52.0))


func _draw_accuracy(mid: Vector2) -> void:
	var half := 210.0
	_bar.draw_style_box(Ui.box(Color(0.03, 0.1, 0.13, 0.9), 14, 0, Color(1, 1, 1, 0.3)), Rect2(mid.x - half - 6, mid.y - 15, half * 2 + 12, 30))
	var ok := half * 0.32
	_bar.draw_style_box(Ui.box(Color(0.3, 0.75, 0.35, 0.75), 8, 0, Color(1, 1, 1, 0)), Rect2(mid.x - ok, mid.y - 10, ok * 2, 20))
	var best := half * Defs.PERFECT
	_bar.draw_rect(Rect2(mid.x - best, mid.y - 12, best * 2, 24), Ui.GOLD)
	var x := mid.x + half * play.needle
	_bar.draw_rect(Rect2(x - 3, mid.y - 21, 6, 42), Ui.PAPER)
