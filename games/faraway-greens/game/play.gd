extends Node3D
## One round as the player sees it: aiming, the three-click swing, the camera and the
## ball. The rules are in sim/round.gd; this turns pointing and clicking into calls to it
## and turns what happens into pictures and sound.
##
## main.gd forwards clicks to press(); tests and demos call the same functions.

signal said(text: String, small: String, colour: Color)
signal hole_finished(score: int, new_best: bool)
signal phase_changed

const Ball := preload("res://sim/ball.gd")
const CameraRig := preload("res://game/camera_rig.gd")
const Course := preload("res://sim/course.gd")
const CourseView := preload("res://game/course_view.gd")
const Defs := preload("res://sim/defs.gd")
const Fx := preload("res://game/fx.gd")
const Golfer := preload("res://game/golfer.gd")
const Levels := preload("res://sim/levels.gd")
const Look := preload("res://game/look.gd")
const Marks := preload("res://game/marks.gd")
const Round := preload("res://sim/round.gd")
const Swing := preload("res://sim/swing.gd")
const Toys := preload("res://sim/toys.gd")

enum { IDLE, INTRO, AIM, POWER, ACCURACY, DOWNSWING, WATCH, SHOW_PENALTY, OVER }

const UNDER := 0.2               # how far below the line the bar goes on, as a share of full power
const SPAN := 0.5                # this far from the line is the worst miss there is
const DOWN_TIME := 0.11
const PUTT_TIME := 0.34          # a putt has no falling bar: the stroke itself takes this long
const SWING_TIME := 0.42         # the club starts down this long before the bar meets the line
const FINISH_TIME := 0.85
const BALL_SIZE := 0.72          # drawn smaller than it plays, beside a person
const WHITE := Color(1, 1, 1)
const GOLD := Color(1.0, 0.84, 0.35)
const BLUE := Color(0.6, 0.88, 1.0)

var round_: Round
var level: Dictionary = Levels.LEVELS[Levels.EASY]      # how quick, how strict and how helpful
var view: CourseView
var rig: CameraRig
var fx: Fx
var marks: Marks
var phase := IDLE
var overview := false
var paused := false

var target := Vector3.ZERO       # where the marker is
var club := 0
var picked_club := false         # the player chose it, so leave it alone this shot
var lie := 0
var needed := 0.0                # the power that lands on the marker
var meter := 0.0                 # the power needle, 0..1
var power := 0.0
var mark := 0.0                  # the falling end of the bar: full 1, the line 0, the end -UNDER
var needle := -1.0               # what a click would score now: -1 early, 0 on the line, 1 late
var miss := 0.0
var hurry := false               # the mouse is held down while the ball is away

var _meter_time := 0.0
var _wait := 0.0
var _ball: MeshInstance3D
var golfer: Golfer
var _before := Vector3.ZERO      # where the ball was a tick ago, for smooth drawing
var _last_mouse := Vector2(-1, -1)
var _last_view := Transform3D()
var _share := 0.0                # how far down the club is, 0..1
var _share_from := 0.0
var _roll_axis := Vector3.RIGHT


func _ready() -> void:
	rig = CameraRig.new()
	add_child(rig)
	fx = Fx.new()
	add_child(fx)
	marks = Marks.new()
	add_child(marks)
	_ball = MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = Defs.BALL_R
	shape.height = Defs.BALL_R * 2.0
	shape.radial_segments = 32
	shape.rings = 16
	_ball.mesh = shape
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.9, 0.9)
	m.roughness = 0.35
	m.emission_enabled = true          # a little of its own light, so it's never lost in shade
	m.emission = Color(0.12, 0.12, 0.12)
	m.normal_enabled = true
	m.normal_texture = _dimples()
	m.normal_scale = 0.7
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.4
	_ball.material_override = m
	add_child(_ball)
	golfer = Golfer.new()
	add_child(golfer)
	visible = false


func _dimples() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var p := Vector2(fmod(x + (16.0 if (y / 32) % 2 == 1 else 0.0), 32.0) - 16.0, fmod(float(y), 32.0) - 16.0) / 13.0
			var n := Vector3(p.x, p.y, 1.4).normalized() if p.length() < 1.0 else Vector3(0, 0, 1)
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if round_ == null or paused:
		return
	var ball := round_.ball
	var blend := Engine.get_physics_interpolation_fraction()
	var at := _before.lerp(ball.pos, blend) if not ball.is_done() else ball.pos
	view.animate(ball.clock, delta)
	_draw_ball(at, delta)
	match phase:
		INTRO:
			if rig.intro_done():
				begin_aim()
		AIM:
			_follow_mouse()
		POWER:
			_meter_time += delta / float(level.power_time)
			meter = _meter_time if _meter_time <= 1.0 else 2.0 - _meter_time
			if _meter_time >= 2.0:
				cancel_swing()
		ACCURACY:
			_set_mark(mark - delta * power / _fall())
			if mark <= -UNDER:
				_set_accuracy(1.0)
		DOWNSWING:
			_meter_time += delta / _strike_time()
			if _meter_time >= 1.0:
				_hit()
		SHOW_PENALTY:
			_wait -= delta
			if _wait <= 0.0:
				round_.drop_back()
				begin_aim()
	_pose_golfer(delta)
	rig.follow(at, ball.vel, delta)


func _physics_process(_delta: float) -> void:
	if round_ == null or paused or phase == IDLE:
		return
	for i in 4 if hurry and phase == WATCH else 1:
		_before = round_.ball.pos
		var ended := round_.step()
		_hear()
		if ended:
			_shot_ended()
			return


# --- starting -----------------------------------------------------------------------------------

func start(view_: CourseView, round_of: Round) -> void:
	view = view_
	round_ = round_of
	level = Levels.LEVELS[round_.level]
	rig.course = view.course
	marks.course = view.course
	visible = true


func start_hole(i: int, with_intro := true) -> void:
	round_.start_hole(i)
	_before = round_.ball.pos
	view.show_ring(round_.spot, not round_.rings.has(i))
	fx.clear_trail()
	_ball.visible = true
	hurry = false
	overview = false
	rig.face(round_.ball.pos, _look_target())
	if with_intro:
		_set_phase(INTRO)
		rig.start_intro(view.course.route(round_.spot))
	else:
		begin_aim()


## Where the player probably wants to look: the cup if it's close or in plain sight,
## else the next bit of fairway.
func _look_target() -> Vector3:
	var ball := round_.ball.pos
	var route := view.course.route(round_.spot)
	var cup := route[route.size() - 1]
	if ball.distance_to(cup) < 95.0:
		return cup
	var best := cup
	var close := 1e9
	for i in route.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(ball, route[i], route[i + 1])
		if q.distance_to(ball) < close:
			close = q.distance_to(ball)
			best = route[i + 1]
			for k in range(i + 1, route.size()):    # the furthest one in comfortable reach
				if route[k].distance_to(ball) < 125.0 * view.course.carry:
					best = route[k]
				else:
					break
	return best


## The ground a player may want to aim at from here: along the line to where the camera
## looks and the line to the cup, from a short shot to a full one.
func spots_to_see(from: Vector3, ahead: Vector3) -> PackedVector3Array:
	var course := view.course
	var most := Swing.reach(course, Defs.DRIVER, course.ground(from.x, from.z)) * 1.15
	var out := PackedVector3Array()
	for to: Vector3 in [ahead, round_.ball.cup]:
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		if flat.normalized().dot(Vector3(ahead.x - from.x, 0, ahead.z - from.z).normalized()) < 0.9:
			continue     # round a corner: it's off the screen anyway
		var far := minf(flat.length(), most)
		for i in range(4, 11):
			var p := from + flat.normalized() * far * i / 10.0
			# A cliff face isn't somewhere to aim, so it needn't be in sight.
			if not course.is_wet(p.x, p.z) and course.distance_to_play(p.x, p.z, round_.spot) < 12.0 and course.normal(p.x, p.z).y > 0.8:
				out.append(course.on_ground(p.x, p.z))
	return out


func begin_aim() -> void:
	var ball := round_.ball
	_before = ball.pos
	lie = ball.lie()
	picked_club = false
	overview = false
	hurry = false
	meter = 0.0
	_set_mark(0.0)
	var ahead := _look_target()
	rig.start_aim(ball.pos, ahead, lie == Defs.GREEN, spots_to_see(ball.pos, ahead))
	target = ahead
	_last_mouse = Vector2(-1, -1)
	_choose_club()
	golfer.take(club)
	golfer.to(0.0)
	golfer.visible = true
	marks.show_slope(ball.cup, lie == Defs.GREEN and level.slope)
	_set_phase(AIM)


func _set_phase(p: int) -> void:
	phase = p
	marks.visible = p in [AIM, POWER, ACCURACY]
	phase_changed.emit()


# --- aiming ---------------------------------------------------------------------------------------

func _follow_mouse() -> void:
	var mouse := get_viewport().get_mouse_position()
	var cam := rig.camera.global_transform
	if mouse == _last_mouse and cam.is_equal_approx(_last_view):
		return
	_last_view = cam
	if _last_mouse == Vector2(-1, -1):
		# A fresh shot starts aimed down the hole, until the player moves the mouse.
		_last_mouse = mouse
		_aim_changed()
		return
	if mouse != _last_mouse or overview:
		_last_mouse = mouse
		var over := get_viewport().gui_get_hovered_control()
		if over == null or over.has_meta("see_through"):
			point_at(mouse)


## Aims at whatever ground is under a spot on the screen.
func point_at(screen: Vector2) -> void:
	var hit := ground_at(screen)
	if hit != Vector3.INF:
		aim_at(hit)


func aim_at(spot: Vector3) -> void:
	if phase != AIM:
		return
	var flat := Vector2(spot.x - round_.ball.pos.x, spot.z - round_.ball.pos.z)
	if flat.length() < 1.0:
		return
	target = Vector3(spot.x, _top(spot.x, spot.z, spot.y), spot.z)
	_choose_club()


func _choose_club() -> void:
	if not picked_club:
		club = Swing.pick(view.course, lie, round_.ball.pos, target)
	_aim_changed()


func take_club(i: int) -> void:
	if phase == AIM:
		club = i
		picked_club = true
		_aim_changed()


func aim_dir() -> Vector3:
	var ball := round_.ball.pos
	return Vector3(target.x - ball.x, 0, target.z - ball.z).normalized()


func too_far() -> bool:
	return needed > 1.0


func _aim_changed() -> void:
	needed = Swing.power_for(view.course, club, lie, round_.ball.pos, target)
	var p := minf(needed, 1.0)
	if club == Defs.PUTTER:
		var from := round_.ball.pos
		var end := from + aim_dir() * minf(from.distance_to(target), Swing.reach(view.course, club, lie))
		marks.show_putt(from, view.course.on_ground(end.x, end.z), too_far())
	else:
		var v := Swing.velocity(view.course, club, lie, aim_dir(), p)
		marks.show_arc(Swing.arc(view.course, round_.ball.toys, round_.ball.pos, v), too_far(), level.arc)


## The first thing a ball coming down from `y` meets: a deck, the ground or the water.
func _top(x: float, z: float, y: float) -> float:
	return maxf(maxf(view.course.height(x, z), view.course.surface(x, z)), Toys.deck(round_.ball.toys, x, z, y))


## The ground under a point on the screen, or INF for the sky.
func ground_at(screen: Vector2) -> Vector3:
	var cam := rig.camera
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var course := view.course
	var t := 0.5
	var last := 0.0
	while t < 700.0:
		var p := from + dir * t
		if not course.inside(p.x, p.z, 2.0):
			return Vector3.INF
		var ground := _top(p.x, p.z, p.y)
		if p.y <= ground:
			for i in 12:
				var mid := (last + t) / 2.0
				p = from + dir * mid
				if p.y <= _top(p.x, p.z, p.y):
					t = mid
				else:
					last = mid
			return from + dir * t
		last = t
		t += maxf(0.4, (p.y - ground) * 0.45)
	return Vector3.INF


# --- the swing ---------------------------------------------------------------------------------------

## The one button: starts the swing, sets the power, sets the accuracy.
func press() -> void:
	if paused:
		return
	match phase:
		INTRO:
			rig.skip_intro()
		AIM:
			if round_.can_swing():
				_meter_time = 0.0
				meter = 0.0
				overview = false
				rig.end_overview()
				rig.turn_to(aim_dir())
				Audio.play("tick")
				_set_phase(POWER)
		POWER:
			set_power(meter)
		ACCURACY:
			_set_accuracy(needle)
		WATCH:
			hurry = true


func release() -> void:
	hurry = false


func set_power(p: float) -> void:
	power = clampf(p, 0.02, 1.0)
	meter = power
	_meter_time = 0.0
	Audio.play("tick", 1.2)
	golfer.start_down(power)
	_share = 0.0
	_share_from = 0.0
	if not judged():
		miss = 0.0
		_set_phase(DOWNSWING)
	else:
		_set_mark(power)
		_set_phase(ACCURACY)


## Whether this shot has an accuracy click: every one but a putt, and from Hard on, putts too.
func judged() -> bool:
	return club != Defs.PUTTER or float(level.putt_angle) > 0.0


## Seconds for the bar to fall from the power to the line. A short shot's falls slower, so
## there's always time to get ready.
func _fall() -> float:
	return maxf(level.fall_least, float(level.fall_time) * power)


func _set_mark(m: float) -> void:
	mark = m
	needle = clampf(-mark / SPAN, -1.0, 1.0)


## From the last click to the ball: a moment, or longer if the club is still high.
func _strike_time() -> float:
	return PUTT_TIME if not judged() else lerpf(DOWN_TIME * 2.4, DOWN_TIME, _share_from)


func _set_accuracy(m: float) -> void:
	miss = clampf(m, -1.0, 1.0)
	_meter_time = 0.0
	_share_from = _share
	_set_phase(DOWNSWING)


## Back out before the power is set. Free: nothing has been hit.
func cancel_swing() -> void:
	if phase == POWER:
		meter = 0.0
		_set_phase(AIM)


func _hit() -> void:
	var dir := aim_dir()
	var ground := lie
	round_.swing(club, dir, power, miss)
	_before = round_.ball.pos
	marks.show_slope(Vector3.ZERO, false)
	if club == Defs.PUTTER:
		Audio.play("putt")
	else:
		Audio.play("hit" if ground != Defs.SAND else "sand", 0.94 + power * 0.12)
		if club != Defs.DRIVER or ground == Defs.SAND:
			fx.burst(_dirt(ground), round_.ball.pos - Vector3(0, 0.3, 0), (dir + Vector3.UP).normalized(), 0.6 + power * 0.5)
		if absf(miss) <= float(level.perfect):
			Audio.play("perfect")
			said.emit("Perfect!", "", GOLD)
			fx.burst("spark", round_.ball.pos)
	rig.start_watch(dir)
	_set_phase(WATCH)


func _dirt(ground: int) -> String:
	if view.course.spec.theme == "desert" and ground != Defs.GREEN and ground != Defs.FAIRWAY:
		return "dust"
	return "sand" if ground == Defs.SAND else "turf"


# --- what happened -------------------------------------------------------------------------------------

func _hear() -> void:
	var events := round_.ball.events
	if events.is_empty():
		return
	for e: Array in events:
		var at: Vector3 = e[1]
		var hard: float = e[2]
		match e[0]:
			"land":
				var ground: int = e[3]
				if hard > 1.5:
					Audio.play("sand" if ground == Defs.SAND else "stone" if ground == Defs.STONE else "land", randf_range(0.93, 1.07))
				if hard > 4.0:
					fx.burst(_dirt(ground), at - Vector3(0, 0.3, 0), Vector3.UP, hard / 14.0)
					rig.shake(hard * (0.002 if ground == Defs.GREEN else 0.006))
			"rail", "knock": Audio.play("knock", clampf(1.2 - hard * 0.015, 0.8, 1.2))
			"swat":
				Audio.play("knock", 0.7)
				fx.burst("spark", at)
			"leaves":
				Audio.play("leaves")
				fx.burst("leaves", at)
			"drum":
				Audio.play("drum")
				fx.burst("splash", at - Vector3(0, 1.5, 0), Vector3.UP, 0.7)
				rig.shake(0.12)
			"load":
				Audio.play("load" if e[3] == "cannon" else "gurgle")
				if e[3] == "geyser":
					said.emit("Wait for it...", "", BLUE)
			"fire" when e[3] == "geyser":
				Audio.play("whoosh")
				fx.burst("splash", at, Vector3.UP, 1.6)
				rig.shake(0.3)
				said.emit("WHOOSH!", "", GOLD)
				rig.start_watch(Vector3(round_.ball.vel.x, 0, round_.ball.vel.z).normalized())
			"fire":
				Audio.play("cannon")
				fx.burst("smoke", at, round_.ball.vel.normalized(), 1.3)
				fx.burst("spark", at, round_.ball.vel.normalized(), 1.6)
				rig.shake(0.5)
				said.emit("BOOM!", "", GOLD)
				rig.start_watch(Vector3(round_.ball.vel.x, 0, round_.ball.vel.z).normalized())
			"boost":
				Audio.play("boost")
				fx.burst("spark", at)
			"ring":
				Audio.play("ring")
				fx.burst("ring", at)
				view.show_ring(round_.spot, false)
				said.emit("Gold ring!", "You've earned a mulligan", GOLD)
			"splash":
				match e[3]:
					"cloud":
						fx.burst("puff", at, Vector3.UP, 1.0)
					"lava":
						Audio.play("sizzle")
						fx.burst("spark", at, Vector3.UP, 1.6)
						fx.burst("smoke", at, Vector3.UP, 0.8)
					_:
						Audio.play("splash")
						fx.burst("splash", at, Vector3.UP, 1.2)
			"cup":
				Audio.play("cup")
	events.clear()


func _shot_ended() -> void:
	hurry = false
	if round_.hole_over:
		_hole_over()
		return
	match round_.penalty:
		"water", "cloud", "lava", "lost":
			said.emit({"water": "Splash!", "cloud": "Into the clouds", "lava": "Up in smoke!", "lost": "Lost ball"}[round_.penalty], "One penalty stroke. Play it again.", BLUE)
			if round_.penalty in ["lost", "cloud"]:
				Audio.play("oops")
			_wait = 2.0
			_set_phase(SHOW_PENALTY)
		_:
			begin_aim()


func _hole_over() -> void:
	var score: int = round_.card[round_.card.size() - 1]
	var par := round_.par()
	var cup := round_.ball.cup
	var better := Records.hole_done(view.course.course_id, round_.hole, score, round_.level)
	if round_.ball.state == Ball.HOLED:
		_ball.visible = false
		var over := score - par
		said.emit(Defs.score_name(score, par), "%d stroke%s" % [score, "" if score == 1 else "s"], GOLD if over < 0 or score == 1 else WHITE)
		Audio.play("ace" if score == 1 else "birdie" if over < 0 else "par" if over == 0 else "cup_done")
		if over <= 0 or score == 1:
			for i in 3 if over < 0 else 1:
				var a := i * TAU / 3.0
				if not Settings.calm:
					fx.burst("confetti", cup + Vector3(cos(a), 0.3, sin(a)) * 2.0, Vector3.UP, 1.0 + 0.15 * i)
	else:
		said.emit("Ten's the limit", "On to the next one", WHITE)
	rig.start_orbit(cup)
	_set_phase(OVER)
	hole_finished.emit(score, better)


func use_mulligan() -> void:
	if phase in [AIM, SHOW_PENALTY] and round_.mulligan():
		Audio.play("rewind")
		fx.clear_trail()
		said.emit("Mulligan", "That one never happened", BLUE)
		begin_aim()


func toggle_overview() -> void:
	if phase != AIM:
		return
	overview = not overview
	if overview:
		rig.start_overview(round_.ball.pos, _look_target() if round_.ball.pos.distance_to(round_.ball.cup) > 210.0 else round_.ball.cup)
	else:
		rig.end_overview()


# --- drawing ----------------------------------------------------------------------------------------------

func _draw_ball(at: Vector3, delta: float) -> void:
	_ball.position = at
	var ball := round_.ball
	var speed := ball.vel.length()
	if speed > 0.1 and not ball.is_done():
		_roll_axis = Vector3.UP.cross(ball.vel).normalized() if absf(ball.vel.normalized().y) < 0.99 else _roll_axis
		_ball.rotate(_roll_axis, minf(speed / Defs.BALL_R, 25.0) * delta)
	var colour := GOLD if absf(miss) <= float(level.perfect) and club != Defs.PUTTER else WHITE
	fx.trail(at, rig.camera, colour, phase == WATCH and not ball.grounded)
	# From a long way off, a ball is a speck: let it grow a little so the eye can keep it.
	var away := rig.camera.global_position.distance_to(at)
	_ball.scale = Vector3.ONE * BALL_SIZE * clampf(away / 32.0, 1.0, 3.0)
	if away < 32.0:                     # sits on the ground, not at the height it plays
		_ball.position.y -= Defs.BALL_R * (1.0 - BALL_SIZE)


## Which way is up for the golfer: the slope from their own feet to the ball, not the one under
## the ball, or they'd sink into the side of a bunker.
func _footing(ball: Vector3) -> Vector3:
	var dir := aim_dir()
	var side := dir.cross(Vector3.UP)
	var feet := ball - side * Golfer.REACH
	var a := feet + dir * 0.9
	var b := feet - dir * 0.9
	var ahead := view.course.height(a.x, a.z)
	var behind := view.course.height(b.x, b.z)
	var across := (ball.y - Defs.BALL_R - (ahead + behind) * 0.5) / Golfer.REACH
	return Vector3.UP - dir * (ahead - behind) / 1.8 - side * across


func _pose_golfer(delta: float) -> void:
	golfer.visible = not overview and phase not in [IDLE, OVER]
	if not golfer.visible:
		return
	var clear := 1.0
	match phase:
		INTRO, AIM:
			golfer.take(club)
			var ball := round_.ball.pos
			golfer.stand(ball, aim_dir(), _footing(ball))
			golfer.idle(delta)
			if phase == AIM and golfer.covers(rig.camera, get_viewport().get_mouse_position()):
				clear = 0.3
		POWER:
			golfer.stand(round_.ball.pos, aim_dir(), _footing(round_.ball.pos))
			golfer.to(move_toward(golfer.at, meter, delta * 6.0))
		ACCURACY:
			# A held breath at the top, then down so the club meets the ball as the bar meets the line.
			var left := maxf(mark, 0.0) / power * _fall()
			_share = minf(0.94, pow(clampf(1.0 - left / minf(SWING_TIME, _fall()), 0.0, 1.0), 1.7))
			golfer.down(_share)
		DOWNSWING:
			var t := clampf(_meter_time, 0.0, 1.0)
			golfer.down(lerpf(_share_from, 1.0, t * t if club == Defs.PUTTER else t))
		WATCH, SHOW_PENALTY:
			var end := 2.0 + lerpf(0.4, 1.0, power)
			golfer.to(minf(end, golfer.at + (end - golfer.at + 0.06) * minf(1.0, delta * 3.2 / FINISH_TIME)))
	golfer.thin(clear, delta)
