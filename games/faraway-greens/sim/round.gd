extends RefCounted
## A round of one course: whose lie it is, strokes, penalties, mulligans, rings and the
## card. The screens and the bot both play through here.

const Ball := preload("res://sim/ball.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Swing := preload("res://sim/swing.gd")

const RING_R := 6.0

var course: Course
var hole := 0
var ball: Ball
var strokes := 0
var card: Array = []            # strokes for each finished hole
var mulligans := 1
var used_mulligans := 0
var rings := {}                 # hole -> true once taken (pays once a round)
var hole_over := false
## What the last shot cost: "", "wet" or "lost" (one penalty stroke either way).
var penalty := ""

var _lie := Vector3.ZERO        # where the last shot was played from
var _before := 0                # strokes before it
var _can_undo := false


func setup(course_: Course) -> void:
	course = course_
	card = []
	mulligans = 1
	used_mulligans = 0
	rings = {}
	start_hole(0)


func start_hole(i: int) -> void:
	hole = i
	strokes = 0
	hole_over = false
	penalty = ""
	_can_undo = false
	ball = Ball.new()
	ball.setup(course, hole)
	_lie = ball.pos


func par() -> int:
	return int(course.holes[hole].par)


func ring_pos() -> Vector3:
	var r: Array = course.holes[hole].ring
	return Vector3(r[0], r[1], r[2])


func can_swing() -> bool:
	return not hole_over and ball.state == Ball.RESTING


func swing(club: int, dir: Vector3, power: float, miss: float) -> void:
	if not can_swing():
		return
	_lie = ball.pos
	_before = strokes
	_can_undo = true
	penalty = ""
	strokes += 1
	Swing.strike(ball, club, dir, power, miss)


## One tick. Returns true on the tick a shot ends.
func step(dt := Defs.TICK) -> bool:
	var was_going := not ball.is_done()
	var from := ball.pos
	ball.step(dt)
	if was_going and not rings.has(hole):
		var near := Geometry3D.get_closest_point_to_segment(ring_pos(), from, ball.pos)
		if near.distance_to(ring_pos()) < RING_R:
			rings[hole] = true
			mulligans += 1
			ball.events.append(["ring", ring_pos(), 1.0])
	if was_going and ball.is_done():
		_settle()
		return true
	return false


func _settle() -> void:
	match ball.state:
		Ball.HOLED:
			_finish(strokes)
		Ball.WET, Ball.LOST:
			penalty = "wet" if ball.state == Ball.WET else "lost"
			strokes += 1
			if strokes >= Defs.MAX_STROKES:
				_finish(Defs.MAX_STROKES)
	if not hole_over and strokes >= Defs.MAX_STROKES:
		_finish(Defs.MAX_STROKES)


## After a penalty has been shown: back to where the shot was played from.
func drop_back() -> void:
	if penalty != "" and not hole_over:
		var clock := ball.clock
		ball.setup(course, hole)
		ball.clock = clock
		ball.place(_lie)
		ball.pos = _lie


func _finish(score: int) -> void:
	strokes = score
	hole_over = true
	_can_undo = false       # a finished hole stays finished
	card.append(score)


func can_mulligan() -> bool:
	return _can_undo and mulligans > 0 and not hole_over and (ball.state == Ball.RESTING or penalty != "")


## Takes the last shot back, stroke, penalty and all. One shot only: not two in a row.
func mulligan() -> bool:
	if not can_mulligan():
		return false
	mulligans -= 1
	used_mulligans += 1
	strokes = _before
	penalty = ""
	_can_undo = false
	var clock := ball.clock
	ball.setup(course, hole)
	ball.clock = clock
	ball.pos = _lie
	return true


func is_last_hole() -> bool:
	return hole == course.holes.size() - 1


func total() -> int:
	return card.reduce(func(a: int, b: int) -> int: return a + b, 0)


## Over or under par for the holes finished so far.
func against_par() -> int:
	var p := 0
	for i in card.size():
		p += int(course.holes[i].par)
	return total() - p


## gold: three under or better. silver: par or better. bronze: finished.
static func medal(over: int) -> String:
	return "gold" if over <= -3 else "silver" if over <= 0 else "bronze"
