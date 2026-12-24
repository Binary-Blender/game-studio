extends RefCounted
## Strokes, penalties, mulligans, rings, the ten-stroke limit and medals.

const Ball := preload("res://sim/ball.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Round := preload("res://sim/round.gd")


func _finish(r: Round) -> void:
	while not r.step():
		pass


func run(t) -> void:
	var course := Course.load_course("coral")
	var r := Round.new()
	r.setup(course)
	var tee := r.ball.pos
	t.check(r.can_swing() and r.strokes == 0 and not r.can_mulligan(), "a hole starts ready, with nothing to take back")

	# Into the sea: one stroke, one penalty, back to the same spot.
	var sea := Vector3(0.1, 0, 1).normalized()
	r.swing(Defs.IRON, sea, 0.9, 0.0)
	t.check(not r.can_swing(), "no second swing while the ball is moving")
	_finish(r)
	t.check(r.penalty == "water" and r.strokes == 2, "water costs the swing and a penalty")
	r.drop_back()
	t.check(r.ball.pos.distance_to(tee) < 0.1 and r.can_swing(), "and you play again from the same spot")

	t.check(r.can_mulligan() and r.mulligan(), "a mulligan can take that back")
	t.check(r.strokes == 0 and r.mulligans == 0 and r.ball.pos.distance_to(tee) < 0.1, "stroke, penalty and all")
	t.check(not r.can_mulligan() and not r.mulligan(), "with none left there's no other")
	r.mulligans = 1
	t.check(not r.can_mulligan(), "and never two in a row for the same shot")

	# The limit.
	while not r.hole_over:
		r.swing(Defs.IRON, sea, 0.9, 0.0)
		_finish(r)
		r.drop_back()
	t.check(r.strokes == Defs.MAX_STROKES and r.card == [Defs.MAX_STROKES], "ten strokes ends the hole at ten")
	t.check(not r.can_swing() and not r.can_mulligan(), "a finished hole stays finished")

	# A holed putt.
	r.start_hole(1)
	r.ball.place(course.on_ground(r.ball.cup.x + 3.0, r.ball.cup.z))
	r.swing(Defs.PUTTER, Vector3.LEFT, 0.14, 0.0)
	_finish(r)
	t.check(r.ball.state == Ball.HOLED and r.card == [10, 1], "holing out goes on the card")
	t.check(r.total() == 11 and r.against_par() == 11 - 7, "the total and the score against par add up")
	t.check(not r.is_last_hole(), "the second hole isn't the last")
	r.start_hole(3)
	t.check(r.course.id == "coral_karst" and r.spot == 0 and r.course.first == 3, "the fourth hole is in the next land")
	r.start_hole(8)
	t.check(r.is_last_hole() and r.spot == 2 and r.course.id == "coral_fire", "the ninth is the last, in the third")
	t.check(not r.is_whole(), "a card with holes missing isn't a whole round")

	# Starting further along counts only the holes played.
	r = Round.new()
	r.setup(Course.load_course("coral_fire"), 6)
	t.check(r.hole == 6 and r.spot == 0 and r.par() == 3, "a round can start at the seventh hole")
	r.card = [3, 5, 5]
	t.check(r.against_par() == 1 and not r.is_whole(), "and is judged on those three")

	# A ring pays once a round.
	r = Round.new()
	r.setup(course)
	for i in 2:
		r.ball.pos = r.ring_pos() - Vector3(8, 0, 0)
		r.ball.strike(Vector3(40, 2, 0))
		for k in 60:
			r.step()
		r.ball.setup(course, 0)
	t.check(r.mulligans == 2 and r.rings.size() == 1, "a gold ring gives one mulligan, once")

	t.check(Round.medal(-5) == "gold" and Round.medal(-4) == "silver" and Round.medal(0) == "silver" and Round.medal(1) == "bronze", "medals at five under, level par, and finishing")
	t.check(Defs.score_name(1, 3) == "Hole in one!" and Defs.score_name(3, 4) == "Birdie!" and Defs.score_name(4, 4) == "Par" and Defs.score_name(9, 4) == "Holed in 9", "scores have their proper names")
