extends RefCounted
## The real game scene, driven as a player drives it: choose a course, skip the fly-over,
## three clicks to swing, pause at awkward moments, and the card at the end of a hole.

const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Look := preload("res://game/look.gd")
const Play := preload("res://game/play.gd")


func _until(t, what: Callable, most := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(most * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func _middle(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / maxi(1, points.size())


func _click(t, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		t.get_viewport().push_input(e, true)


func run(t) -> void:
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	records.path = "user://tests/play.json"
	records.reset()
	var settings: Node = t.get_tree().root.get_node("Settings")
	var level_was: int = settings.level     # whatever the player likes, this is tested on Easy
	settings.level = Levels.EASY
	var main: Node = load("res://game/main.tscn").instantiate()
	t.add_child(main)
	t.check(await _until(t, func() -> bool: return not main._busy and main.menus.is_open()), "the title comes up")
	var card: Button = main.menus.find_child("Course_cloudpine", true, false)
	t.check(card != null, "with a card for each course")
	card.pressed.emit()
	t.check(await _until(t, func() -> bool: return main.playing and not main._busy), "clicking one starts it")
	var play: Play = main.play
	t.check(play.phase == Play.INTRO and not main.menus.is_open(), "with a fly-over")
	play.press()
	t.check(await _until(t, func() -> bool: return play.phase == Play.AIM), "a click skips it")

	# Only imported fonts reach the exported game (0.1.0 went out without its own).
	for f: Font in [Look.font(), Look.font(false), Look.title_font()]:
		t.check(f != null and f.resource_path.begins_with("res://assets/fonts/"), "the game's fonts are loaded the way an exported game can")

	# The realistic ground: six layers of each, and trees and grass to stand on it.
	for colour: bool in [true, false]:
		t.check(Look.ground(colour) != null and Look.ground(colour).get_layers() == 6, "the photographed ground has its six layers")
	for kind: String in ["fir_a", "fir_b"]:
		var fir := Look.mesh(kind)
		for i in fir.get_surface_count():
			t.check(fir.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV] != null, "%s part %d can wear its needles" % [kind, i])
	t.check(play.view.get_node_or_null("Grass") != null, "Cloudpine has standing grass")
	# The painted backdrop meets the land the ball rolls on, all the way round.
	var backdrop: Image = (play.view.get_meta("far_height") as Texture2D).get_image()
	var n := backdrop.get_width()
	var worst := 0.0
	for k in range(-31, 32):
		for p: Vector2 in [Vector2(k, -32), Vector2(k, 32), Vector2(-32, k), Vector2(32, k)]:
			var there := backdrop.get_pixel(int(p.x) + (n - 1) / 2, int(p.y) + (n - 1) / 2).r
			worst = maxf(worst, absf(there - play.view.course.height(p.x * 9.99, p.y * 9.99)))
	t.check(worst < 1.5, "the backdrop meets the course (worst %.2f m apart)" % worst)

	# The golfer stands beside the ball with the right club, and swings it through the ball.
	var golfer: Node3D = play.golfer
	var ahead := play.aim_dir()
	var away := ahead.cross(Vector3.UP)
	for kind: int in [Defs.DRIVER, Defs.IRON, Defs.WEDGE, Defs.PUTTER]:
		golfer.take(kind)
		golfer.stand(play.round_.ball.pos, ahead, Vector3.UP)
		for moment: float in [0.0, 1.0, 2.0]:
			golfer.to(moment)
			var points: Dictionary = golfer.club_points()
			var head := _middle(points.head) - play.round_.ball.pos
			var hands := _middle(points.grip) - play.round_.ball.pos
			var which := "%s at %d" % [Defs.CLUBS[kind].name, int(moment)]
			t.check(hands.dot(away) < -0.8, "%s: the hands are on the golfer's side (%.2f)" % [which, hands.dot(away)])
			if moment == 1.0:
				t.check(head.length() > 1.5, "%s: the club is drawn back (%.2f)" % [which, head.length()])
			else:
				t.check(absf(head.dot(away)) < 0.45 and head.dot(ahead) < (0.25 if moment == 2.0 else 0.0) and head.dot(ahead) > -1.0 and absf(head.y) < 0.6, "%s: the head is at the ball (%.2f along, %.2f across, %.2f up)" % [which, head.dot(ahead), head.dot(away), head.y])
	golfer.take(play.club)

	# In a bunker the feet are on the sand, not in it.
	var pit: Array = play.view.course.spec.holes[0].sand[0]
	for turn in 8:
		var spot := Vector3(pit[0], 0, pit[1]) + Vector3(float(pit[2]) * 0.5, 0, 0).rotated(Vector3.UP, turn * TAU / 8.0)
		spot.y = play.view.course.height(spot.x, spot.z) + Defs.BALL_R
		golfer.stand(spot, ahead, play._footing(spot))
		var feet: Vector3 = golfer.global_transform * Vector3(0, 0, -golfer.REACH / golfer.TALL)
		var off: float = feet.y - play.view.course.height(feet.x, feet.z)
		t.check(absf(off) < 0.25, "side %d of the bunker: feet on the ground (%.2f m off)" % [turn, off])

	# Aiming picks clubs, and a chosen club stays.
	var ball := play.round_.ball.pos
	play.aim_at(ball + ahead * 30.0)
	t.check(play.club == Defs.WEDGE, "a near spot gets the wedge")
	play.aim_at(ball + ahead * 118.0)
	t.check(play.club != Defs.WEDGE, "a far one doesn't")
	play.take_club(Defs.IRON)
	play.aim_at(ball + ahead * 30.0)
	t.check(play.club == Defs.IRON, "a club picked by hand stays picked")

	# Backing out is free; so is letting the bar run out.
	play.press()
	t.check(play.phase == Play.POWER, "the first click starts the bar")
	play.cancel_swing()
	t.check(play.phase == Play.AIM and play.round_.strokes == 0, "cancelling costs nothing")
	main.hud.swing_button.pressed.emit()
	t.check(play.phase == Play.POWER, "clicking the bar swings too")

	play.cancel_swing()

	# The same with real clicks, through the window: on the course, on the bar, on a button.
	var middle := Vector2(main.hud.size.x * 0.5, main.hud.size.y * 0.3)
	_click(t, middle)
	t.check(play.phase == Play.POWER, "a click on the course starts the swing")
	_click(t, middle, MOUSE_BUTTON_RIGHT)
	t.check(play.phase == Play.AIM, "a right click backs out")
	_click(t, main.hud.swing_button.get_global_rect().get_center())
	t.check(play.phase == Play.POWER, "a click on the bar is one click, not two")
	_click(t, main.hud.swing_button.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	t.check(play.phase == Play.AIM, "and a right click there backs out too")
	var a: Rect2 = main.hud.club_buttons[0].get_global_rect()
	_click(t, Vector2(a.end.x + 4.0, a.get_center().y))
	t.check(play.phase == Play.AIM, "a click between two buttons does nothing")
	await t.get_tree().process_frame
	_click(t, main.hud.club_buttons[Defs.DRIVER].get_global_rect().get_center())
	t.check(play.phase == Play.AIM and play.club == Defs.DRIVER, "a click on a club takes it, and doesn't swing")
	_click(t, middle)

	# Pausing in the middle of the bar stops it dead.
	await t.get_tree().process_frame
	main.pause()
	var held := play.meter
	for i in 10:
		await t.get_tree().process_frame
	t.check(play.paused and is_equal_approx(play.meter, held) and main.menus.is_open(), "pausing freezes the swing")
	play.press()
	t.check(play.phase == Play.POWER, "and clicks do nothing while paused")
	main._resume()
	t.check(not play.paused and not main.menus.is_open(), "carrying on carries on")

	# The bar climbs, then falls from the power that was set to the line at its foot.
	t.check(await _until(t, func() -> bool: return play.meter > 0.3), "the bar climbs")
	play.press()
	var set_ := play.power
	t.check(play.phase == Play.ACCURACY and is_equal_approx(play.mark, set_) and play.needle < 0.0, "the second click sets the power, and the bar starts down from there")
	t.check(await _until(t, func() -> bool: return play.mark < set_ * 0.5), "the bar falls")
	t.check(is_equal_approx(play.meter, set_), "without changing the power")
	t.check(await _until(t, func() -> bool: return play.needle >= -play.level.perfect), "until it meets the line")
	play.press()
	t.check(absf(play.miss) <= play.level.perfect, "a click there is dead straight")
	t.check(await _until(t, func() -> bool: return play.phase == Play.WATCH), "the third hits the ball")
	t.check(play.round_.strokes == 1, "for one stroke")
	play.press()
	t.check(play.hurry, "holding the button hurries the ball")
	main.pause()
	main._resume()
	t.check(not play.hurry, "but not through a pause")

	# A new text size reaches the words over the course at once.
	var scale_was: float = settings.text_scale
	var before: int = main.hud.club_buttons[0].get_theme_font_size("font_size")
	settings.text_scale = 1.25
	settings.changed.emit()
	t.check(main.hud.club_buttons[0].get_theme_font_size("font_size") > before and main.hud.visible, "large text reaches the clubs straight away")
	settings.text_scale = scale_was
	settings.changed.emit()
	t.check(await _until(t, func() -> bool: return play.phase in [Play.AIM, Play.SHOW_PENALTY, Play.OVER]), "until it stops")

	# Never clicking at all is the worst late click; a tiny shot still leaves time to get ready.
	t.check(await _until(t, func() -> bool: return play.phase == Play.AIM), "ready to swing again")
	play.take_club(Defs.WEDGE)
	play.press()
	play.set_power(0.05)
	var began := Time.get_ticks_msec()
	t.check(await _until(t, func() -> bool: return play.needle >= 0.0) and Time.get_ticks_msec() - began > 400, "a short shot's bar doesn't rush")
	t.check(await _until(t, func() -> bool: return play.phase == Play.WATCH) and is_equal_approx(play.miss, 1.0), "missing the line altogether is as late as it gets")

	# Hole out with a putt, and pause while the cheering is still going on.
	t.check(await _until(t, func() -> bool: return play.phase == Play.AIM), "ready for the next shot")
	var cup := play.round_.ball.cup
	play.round_.ball.place(main.course.on_ground(cup.x + 2.5, cup.z))
	play.begin_aim()
	play.aim_at(cup)
	t.check(play.club == Defs.PUTTER, "on the green it's the putter")
	play.press()
	play.set_power(0.13)
	t.check(await _until(t, func() -> bool: return play.phase == Play.OVER), "a putt drops")
	main.pause()
	t.check(play.paused, "the game can pause before the card")
	await t.get_tree().create_timer(2.8).timeout
	t.check(play.paused and main.menus.is_open(), "and stays paused")
	main._resume()
	t.check(await _until(t, func() -> bool: return main.menus.is_open()), "then the card comes up")
	t.check(records.of("cloudpine").holes[0] == play.round_.card[0], "and the score is remembered")
	main._next_hole()
	t.check(await _until(t, func() -> bool: return play.round_.hole == 1 and not main._busy), "on to the second hole")
	t.check(play.phase == Play.INTRO and not play.paused, "with its own fly-over")
	play.press()

	main.pause()
	main.show_title()
	t.check(await _until(t, func() -> bool: return not main._busy and not main.playing and main.menus.is_open()), "leaving goes back to the title")
	await _levels(t, main)

	# Over the pass: the fourth hole is in the next land, and the card comes along.
	await main.start_course("cloudpine")
	play = main.play
	play.round_.card = [3, 4, 5]
	play.round_.hole = 2
	play.phase = Play.OVER
	var left := Time.get_ticks_msec()
	await main._next_hole()
	print("NOTE on to the next land in %d ms, fades and all" % (Time.get_ticks_msec() - left))
	t.check(main.course.id == "cloudpine_lake" and play.round_.hole == 3 and play.round_.spot == 0, "after the third hole comes the next land")
	t.check(play.round_.card == [3, 4, 5] and play.view.course == main.course and play.phase == Play.INTRO, "with the card so far, and its own fly-over")
	# Straight to the seventh, and Play it again goes back there, not to the first.
	await main.start_course("ember", 6)
	t.check(main.course.id == "ember_dunes" and main.round_.hole == 6 and main.round_.from == 6, "a round can start at the seventh")

	for id: String in ["coral", "ember"]:
		await main.start_course(id)
		t.check(main.course.id == id and play.phase == Play.INTRO, "%s opens too" % id)
	main.queue_free()
	await t.get_tree().process_frame
	settings.level = level_was
	records.path = real
	records.load_records()


## The level chosen on the title is the one you play, it changes what the bar asks and shows,
## and its scores are kept apart.
func _levels(t, main: Node) -> void:
	var settings: Node = t.get_tree().root.get_node("Settings")
	var records: Node = t.get_tree().root.get_node("Records")
	var was := [settings.path, settings.level]
	settings.path = "user://tests/levels.cfg"
	var play: Play = main.play
	var buttons: Array = main.menus.find_child("Levels", true, false).find_children("*", "Button", true, false)
	t.check(buttons.map(func(b: Button) -> String: return b.text) == ["Easy", "Normal", "Hard", "Nightmare"], "the title offers four levels")
	buttons[Levels.NIGHTMARE].pressed.emit()
	t.check(settings.level == Levels.NIGHTMARE and main.menus.is_open(), "choosing one stays on the title")
	settings.level = 0
	settings.load_settings()
	t.check(settings.level == Levels.NIGHTMARE, "and is remembered")
	for level in Levels.LEVELS.size():
		settings.level = level
		await main.start_course("cloudpine")
		var l: Dictionary = Levels.LEVELS[level]
		t.check(play.round_.level == level and play.level == l and play.round_.ball.level == level and play.round_.mulligans == l.mulligans, "%s: the round is played at it" % l.name)
		play.press()
		t.check(await _until(t, func() -> bool: return play.phase == Play.AIM), "%s: ready" % l.name)
		play.press()
		play.set_power(1.0)
		var began := Time.get_ticks_msec()
		t.check(await _until(t, func() -> bool: return play.needle >= 0.0), "%s: the bar falls" % l.name)
		var took := (Time.get_ticks_msec() - began) / 1000.0
		t.check(absf(took - float(l.fall_time)) < 0.15, "%s: in %.2f s (%.2f)" % [l.name, l.fall_time, took])
		t.check(await _until(t, func() -> bool: return play.phase == Play.AIM, 60.0), "%s: and the ball comes to rest" % l.name)
		var cup := play.round_.ball.cup
		play.round_.ball.place(main.course.on_ground(cup.x + 2.5, cup.z))
		play.begin_aim()
		play.aim_at(cup)
		t.check(play.club == Defs.PUTTER and play.marks._slope.visible == l.slope, "%s: the slope dots %s" % [l.name, "show" if l.slope else "don't"])
		play.press()
		play.set_power(0.13)
		t.check((play.phase == Play.ACCURACY) == (level >= Levels.HARD), "%s: a putt %s an accuracy click" % [l.name, "has" if level >= Levels.HARD else "hasn't"])
		if play.phase == Play.ACCURACY:
			t.check(await _until(t, func() -> bool: return play.needle >= -l.perfect), "%s: which can be met" % l.name)
			play.press()
		t.check(await _until(t, func() -> bool: return play.phase == Play.OVER), "%s: the putt drops" % l.name)
		t.check(records.of("cloudpine", level).holes[0] == play.round_.card[0], "%s: its score is kept" % l.name)
	settings.path = was[0]
	settings.level = was[1]
