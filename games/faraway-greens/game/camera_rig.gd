extends Node3D
## The camera: behind the ball to aim, chasing it in the air, high above for the
## overview, down the hole for the opening, and round the cup at the end. Every move is
## eased, and it never goes underground.

const Course := preload("res://sim/course.gd")

enum { STILL, INTRO, AIM, OVERVIEW, WATCH, ORBIT, TOUR }

const INTRO_SPEED := 52.0
## [pitch, distance] to try when aiming, lowest first.
const VIEWS := [Vector2(0.36, 11), Vector2(0.45, 12), Vector2(0.55, 13), Vector2(0.65, 15),
	Vector2(0.75, 17), Vector2(0.85, 19), Vector2(0.95, 22), Vector2(1.05, 26), Vector2(1.12, 31), Vector2(1.18, 37)]

var course: Course
var camera: Camera3D
var mode := STILL
var yaw := 0.0                  # which way the aiming view faces
var pitch := 0.36
var away := 10.0

var _pos := Vector3.ZERO
var _look := Vector3.FORWARD
var _ball := Vector3.ZERO
var _putting := false
var _dir := Vector3.RIGHT
var _centre := Vector3.ZERO
var _span := 100.0
var _time := 0.0
var _path: Curve3D
var _shake := 0.0
var _settle := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.near = 0.15
	camera.far = 6000.0
	add_child(camera)
	camera.make_current()


func face(from: Vector3, to: Vector3) -> void:
	yaw = atan2(to.z - from.z, to.x - from.x)


func turn_to(dir: Vector3) -> void:
	var want := atan2(dir.z, dir.x)
	yaw += clampf(wrapf(want - yaw, -PI, PI), -0.35, 0.35)


func turn(by: float, tilt := 0.0) -> void:
	yaw += by
	pitch = clampf(pitch + tilt, 0.1, 1.1)


func zoom(by: float) -> void:
	away = clampf(away * by, 6.0, 26.0)


func start_aim(ball: Vector3, towards: Vector3, putting: bool, spots := PackedVector3Array()) -> void:
	mode = AIM
	_ball = ball
	_putting = putting
	pitch = 0.5 if putting else 0.36
	away = 9.0 if putting else 11.0
	_settle = 0.0
	face(ball, towards)
	if not putting:
		_rise_to_see(spots)


## Aiming means pointing at the ground, so ground hidden by the brow of a hill can't be
## aimed at. Rises, and backs off, only as far as it takes to see every spot (or most).
func _rise_to_see(spots: PackedVector3Array) -> void:
	var fewest := spots.size() + 1
	for view: Vector2 in VIEWS:
		var hidden := hidden_from(_aim_pos_at(_ball, view.x, view.y), spots)
		if hidden < fewest:
			fewest = hidden
			pitch = view.x
			away = view.y
		# The last two views are nearly straight down: only for a tee that needs them.
		if fewest == 0 or view.x > 1.0 and fewest * 8 <= spots.size():
			return


## How many of these spots on the ground are behind a hill, seen from `eye`.
func hidden_from(eye: Vector3, spots: PackedVector3Array) -> int:
	var hidden := 0
	for spot in spots:
		var to := spot + Vector3(0, 0.3, 0)
		var steps := int(eye.distance_to(to))
		for i in range(1, steps - 1):
			var p := eye.lerp(to, float(i) / steps)
			if course.height(p.x, p.z) > p.y:
				hidden += 1
				break
	return hidden


func start_overview(ball: Vector3, to: Vector3) -> void:
	mode = OVERVIEW
	face(ball, to)
	_centre = (ball + to) / 2.0
	_span = maxf(30.0, ball.distance_to(to))


func end_overview() -> void:
	if mode == OVERVIEW:
		mode = AIM


func start_watch(dir: Vector3) -> void:
	mode = WATCH
	_dir = dir
	_time = 0.0


func start_orbit(cup: Vector3) -> void:
	mode = ORBIT
	_centre = cup
	_time = atan2(_pos.z - cup.z, _pos.x - cup.x) / 0.35     # start round from where it is


## A slow circle over a course, behind the title.
func start_tour(centre: Vector3, span: float) -> void:
	mode = TOUR
	_centre = centre
	_span = span
	_time = 0.6
	_pose(0.0, true)


func shake(amount: float) -> void:
	if not Settings.calm:
		_shake = maxf(_shake, minf(amount, 0.6))


# --- the opening flight: from beyond the green back to the tee --------------------------------

func start_intro(route: PackedVector3Array) -> void:
	mode = INTRO
	_time = 0.0
	_path = Curve3D.new()
	var tee := route[0]
	var pts := PackedVector3Array()
	var cup := route[route.size() - 1]
	var back := (cup - route[route.size() - 2])
	back = Vector3(back.x, 0, back.z).normalized()
	pts.append(cup + back * 34.0 + Vector3(0, 20, 0))
	for i in range(route.size() - 1, 0, -2):
		pts.append(route[i] + Vector3(0, 24, 0))
	pts.append(_aim_pos(tee))
	for i in pts.size():
		var p := pts[i]
		p.y = maxf(p.y, course.height(p.x, p.z) + 12.0) if i < pts.size() - 1 else p.y
		var tan_ := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0
		_path.add_point(p, -tan_, tan_)
	_ball = tee
	_pose(0.0, true)


func intro_done() -> bool:
	return mode == INTRO and _time * INTRO_SPEED >= _path.get_baked_length() + 25.0


func skip_intro() -> void:
	_time = 1000.0


# --- every frame ---------------------------------------------------------------------------------

func follow(ball: Vector3, vel: Vector3, delta: float) -> void:
	if mode == WATCH or mode == AIM:
		_ball = ball
	if mode == WATCH:
		var flat := Vector3(vel.x, 0, vel.z)
		if flat.length() > 3.0:
			_dir = _dir.slerp(flat.normalized(), minf(1.0, delta * 1.6)) if _dir.dot(flat.normalized()) > -0.98 else _dir
	_pose(delta, false)


func _process(delta: float) -> void:
	if mode == TOUR:
		_pose(delta, false)


func _aim_pos(ball: Vector3) -> Vector3:
	return _aim_pos_at(ball, pitch, away)


func _aim_pos_at(ball: Vector3, tilt: float, back: float) -> Vector3:
	var pos := ball + (Vector3(cos(yaw), 0, sin(yaw)) * -cos(tilt) + Vector3.UP * sin(tilt)) * back + Vector3(0, 1.0, 0)
	pos.y = maxf(pos.y, maxf(course.height(pos.x, pos.z), course.surface(pos.x, pos.z)) + 2.0)
	return pos


func _pose(delta: float, now: bool) -> void:
	_time += delta
	_settle += delta
	var pos := _pos
	var look := _look
	var follow_rate := 5.0
	var look_rate := 7.0
	var ahead := Vector3(cos(yaw), 0, sin(yaw))
	match mode:
		AIM:
			pos = _aim_pos(_ball)
			look = _ball + ahead * (5.0 if _putting else 14.0) + Vector3(0, 1.2, 0)
			follow_rate = 4.0 + _settle * 3.0      # ease in after a shot, then keep up with a drag
			look_rate = follow_rate + 1.0
		OVERVIEW:
			pos = _centre - ahead * _span * 0.62 + Vector3(0, _span * 0.72 + 14.0, 0)
			look = _centre + ahead * _span * 0.04
		WATCH:
			var high := maxf(4.5, minf(9.0, (_ball.y - course.height(_ball.x, _ball.z)) * 0.3 + 4.5))
			pos = _ball - _dir * 13.0 + Vector3(0, high, 0)
			look = _ball + _dir * 3.0
			follow_rate = minf(3.2, 0.7 + _time * 2.2)     # let it get away first
			look_rate = 12.0
		ORBIT:
			var a := _time * 0.35
			pos = _centre + Vector3(cos(a) * 15.0, 6.5, sin(a) * 15.0)
			look = _centre + Vector3(0, 2.0, 0)
			follow_rate = 1.6
			look_rate = 4.0
		TOUR:
			var a := _time * 0.05
			pos = _centre + Vector3(cos(a) * _span, _span * 0.34, sin(a) * _span)
			look = _centre + Vector3(-sin(a), 0, cos(a)) * _span * 0.35 + Vector3(0, _span * 0.08, 0)
		INTRO:
			var s := minf(_time * INTRO_SPEED, _path.get_baked_length())
			var ease_ := s / _path.get_baked_length()
			pos = _path.sample_baked(s, true)
			var end := _ball + ahead * 14.0 + Vector3(0, 1.2, 0)
			var down := _path.sample_baked(minf(s + 45.0, _path.get_baked_length()), true) - Vector3(0, 22.0, 0)
			# Look back towards the green at first, then down the line, then settle on the aim.
			look = down.lerp(end, smoothstep(0.72, 1.0, ease_))
			follow_rate = 6.0
			look_rate = 3.5
	if course != null:
		pos.y = maxf(pos.y, maxf(course.height(pos.x, pos.z), course.surface(pos.x, pos.z)) + 2.0)
	_pos = pos if now else _pos.lerp(pos, 1.0 - exp(-follow_rate * delta))
	_look = look if now else _look.lerp(look, 1.0 - exp(-look_rate * delta))
	if course != null:
		_pos.y = maxf(_pos.y, course.height(_pos.x, _pos.z) + 1.2)
	_shake = maxf(0.0, _shake - delta * 1.4)
	var jolt := Vector3(sin(_time * 61.0), sin(_time * 47.0 + 1.0), sin(_time * 53.0 + 2.0)) * _shake
	if _pos.distance_to(_look) > 0.1:
		camera.look_at_from_position(_pos + jolt, _look + jolt * 0.5)
