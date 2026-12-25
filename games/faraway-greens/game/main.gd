extends Node
## The game's one scene. Holds the course being shown, the round on it and the screens
## over it, and decides which is up. Nothing here knows any golf.
##
## Demo arguments, after `--` (stack/07-testing-and-qa.md): see docs/architecture.md.

const Course := preload("res://sim/course.gd")
const CourseView := preload("res://game/course_view.gd")
const Demo := preload("res://game/demo.gd")
const Hud := preload("res://game/hud.gd")
const Levels := preload("res://sim/levels.gd")
const Menus := preload("res://game/menus.gd")
const Play := preload("res://game/play.gd")
const Round := preload("res://sim/round.gd")

var play: Play
var hud: Hud
var menus: Menus
var view: CourseView
var course: Course
var round_: Round
var playing := false

var _fade: ColorRect
var _busy := false
var _best_hole := false
var _best_round := false
var _drag := false
var _layer: CanvasLayer
var _hud_text := 1.0


func _ready() -> void:
	play = Play.new()
	add_child(play)
	var layer := CanvasLayer.new()
	add_child(layer)
	_layer = layer
	_new_hud()
	menus = Menus.new()
	layer.add_child(menus)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.1, 0.14, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)

	menus.course_chosen.connect(func(id: String, first: int) -> void: start_course(id, first))
	menus.next_hole.connect(_next_hole)
	menus.restart.connect(func() -> void: start_course(course.course_id, round_.from, round_.level))
	menus.resume.connect(_resume)
	menus.to_title.connect(show_title)
	menus.quit.connect(Audio.quit_game)
	play.hole_finished.connect(_hole_finished)
	Settings.changed.connect(_apply_picture)
	Settings.apply()
	Audio.play_music("title")

	var demo := Demo.new()
	if demo.wanted(OS.get_cmdline_user_args()):
		add_child(demo)
		demo.run(self)
	else:
		demo.free()
		show_title()


## The words over the course are laid out for one text size, so a new size means a new set.
func _new_hud() -> void:
	var old := hud
	hud = Hud.new()
	hud.visible = old != null and old.visible
	_layer.add_child(hud)
	_layer.move_child(hud, 0)
	hud.menu_pressed.connect(pause)
	_hud_text = Settings.text_scale
	if old != null:
		if old.play != null:
			hud.setup(play)
		old.queue_free()


# --- screens -------------------------------------------------------------------------------------

func show_title() -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0)
	playing = false
	play.paused = false
	play.phase = Play.IDLE
	play.round_ = null
	play.visible = false
	hud.visible = false
	if course == null:
		_load(Course.land_names()[int(Time.get_unix_time_from_system() / 86400.0) % 9])     # a new view each day
	menus.show_title()
	_tour()
	Audio.play_music("title")
	_ambience()
	await _fade_to(0.0)
	_busy = false


func _tour() -> void:
	play.rig.course = course
	play.rig.start_tour(Vector3(0, 14, 0), 250.0)
	view.ring.visible = false


## level: -1 is the one chosen on the title.
func start_course(id: String, first := 0, level := -1) -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0)
	menus.close()
	_load(Course.land_of(id, first))
	round_ = Round.new()
	round_.setup(course, first, Settings.level if level < 0 else level)
	play.paused = false
	play.start(view, round_)
	if hud.play == null:
		hud.setup(play)
	hud.visible = true
	playing = true
	play.start_hole(first)
	Audio.play_music(id)
	_ambience()
	await _fade_to(0.0)
	_busy = false
	_welcome()


func _ambience() -> void:
	Audio.ambience(course.spec.get("ambience", course.spec.theme))


## Where you are, as each land opens.
func _welcome() -> void:
	var holes := "Holes %d to %d, %s" % [course.first + 1, course.first + Course.PER_LAND, Levels.LEVELS[round_.level].name]
	play.said.emit(course.spec.get("land", course.spec.name), holes, Play.WHITE)


func _load(id: String) -> void:
	if course != null and course.id == id:
		return
	if view != null:
		view.queue_free()
		remove_child(view)
	course = Course.load_course(id)
	view = CourseView.new()
	add_child(view)
	view.build(course)
	_apply_picture()


func _fade_to(a: float) -> void:
	if DisplayServer.get_name() == "headless":
		_fade.color.a = a
		await get_tree().process_frame
		return
	var t := create_tween()
	t.tween_property(_fade, "color:a", a, 0.28)
	await t.finished


func _apply_picture() -> void:
	if hud != null and not is_equal_approx(_hud_text, Settings.text_scale):
		_new_hud()
	if view != null:
		view.set_picture(Settings.picture)


# --- the round --------------------------------------------------------------------------------------

func _hole_finished(_score: int, best: bool) -> void:
	_best_hole = best
	_best_round = false
	if round_.is_last_hole():
		if round_.is_whole():
			_best_round = Records.round_done(course.course_id, round_.card, round_.level)
	# Let the moment land before the card comes up.
	await get_tree().create_timer(2.3, false).timeout
	while play.paused:                  # paused meanwhile: the card waits its turn
		await get_tree().process_frame
	if playing and play.phase == Play.OVER:
		menus.show_card(round_, _best_hole, _best_round)
		if _best_round or round_.is_last_hole():
			Audio.play("fanfare")


func _next_hole() -> void:
	if _busy or not playing or play.phase != Play.OVER or round_.is_last_hole():
		return
	_busy = true
	await _fade_to(1.0)
	menus.close()
	var next := Course.land_of(course.course_id, round_.hole + 1)
	var moved := next != course.id
	if moved:                           # on to the next land
		await get_tree().process_frame
		_load(next)
		round_.enter(course)
		play.start(view, round_)
		_ambience()
	play.start_hole(round_.hole + 1)
	await _fade_to(0.0)
	_busy = false
	if moved:
		_welcome()


func pause() -> void:
	if playing and not _busy and not menus.is_open():
		_let_go()
		play.paused = true
		menus.show_pause("%s, %s" % [Course.read_spec(Course.land_of(course.course_id, 0)).name, Levels.LEVELS[round_.level].name])


## A button let go while a menu is up is never heard, so nothing may stay held into one.
func _let_go() -> void:
	_drag = false
	play.release()


func _resume() -> void:
	menus.close()
	play.paused = false


# --- input: only translating ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed("back"):
		if play.paused:
			_resume()
		elif play.phase == Play.POWER:
			play.cancel_swing()
		else:
			pause()
	if not playing or menus.is_open() or _busy:
		return
	if event.is_action_pressed("overview"):
		play.toggle_overview()
	elif event.is_action_pressed("swing") and not event.is_echo():
		play.press()
	elif event.is_action_released("swing"):
		play.release()
	elif event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion and _drag:
		play.rig.turn(event.relative.x * 0.0045, event.relative.y * 0.003)


func _mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				play.press()
			else:
				play.release()
		MOUSE_BUTTON_RIGHT:
			_drag = event.pressed and play.phase == Play.AIM
			if event.pressed:
				play.cancel_swing()
		MOUSE_BUTTON_WHEEL_UP:
			play.rig.zoom(0.9)
		MOUSE_BUTTON_WHEEL_DOWN:
			play.rig.zoom(1.1)
