extends RefCounted
## The four levels of difficulty. The courses, clubs and rules are the same at every one; what
## changes is how quick the swing bar is, what a miss costs, the wind, how firm the ground is and
## how much the game tells you. Easy is the game as it was up to 0.3 (the owner: "perfect for a
## beginner"), so its row stays as it is.

const Defs := preload("res://sim/defs.gd")

## power_time, fall_time, fall_least: seconds for the bar to climb to full, to fall from full,
##   and the least it takes to fall from a short shot.
## perfect: how close to the line counts as dead straight (-1..1 is the whole miss).
## miss_angle, miss_curve: the worst miss, degrees off line and sideways push in the air.
## putt_angle: the same for a putt. 0 means a putt has no accuracy click at all.
## wind: times the hole's own.
## firm: how much of what a landing takes away the ball keeps after all, 0..1. Greens firm up
##   only a little: they still have to hold a long shot over water.
## roll, green: times how hard the ground and the greens slow a rolling ball.
## arc: how much of the flight is drawn. marker: whether the bar shows the power that lands on
##   your spot. slope: the drifting dots on a green. mulligans: how many you start with.
const LEVELS := [
	{"id": "easy", "name": "Easy", "blurb": "A gentle swing bar, light wind and soft turf.",
		"power_time": 1.25, "fall_time": 1.1, "fall_least": 0.6, "perfect": 0.09, "miss_angle": 6.0, "miss_curve": 2.2, "putt_angle": 0.0,
		"wind": 1.0, "firm": 0.0, "roll": 1.0, "green": 1.0, "arc": 1.0, "marker": true, "slope": true, "mulligans": 1},
	{"id": "normal", "name": "Normal", "blurb": "A quicker bar, more wind, and a ball that runs on.",
		"power_time": 1.0, "fall_time": 0.88, "fall_least": 0.5, "perfect": 0.07, "miss_angle": 8.0, "miss_curve": 2.9, "putt_angle": 0.0,
		"wind": 1.3, "firm": 0.11, "roll": 0.86, "green": 0.92, "arc": 1.0, "marker": true, "slope": true, "mulligans": 1},
	{"id": "hard", "name": "Hard", "blurb": "A fast bar, firm ground, half the aiming arc, and putts need a straight click.",
		"power_time": 0.8, "fall_time": 0.7, "fall_least": 0.42, "perfect": 0.06, "miss_angle": 10.0, "miss_curve": 3.7, "putt_angle": 3.0,
		"wind": 1.6, "firm": 0.2, "roll": 0.74, "green": 0.84, "arc": 0.5, "marker": true, "slope": true, "mulligans": 0},
	{"id": "nightmare", "name": "Nightmare", "blurb": "Blistering bar, twice the wind, ground like iron. No arc, no power marker, no mercy.",
		"power_time": 0.64, "fall_time": 0.56, "fall_least": 0.36, "perfect": 0.05, "miss_angle": 13.0, "miss_curve": 4.6, "putt_angle": 4.0,
		"wind": 2.0, "firm": 0.3, "roll": 0.62, "green": 0.76, "arc": 0.0, "marker": false, "slope": false, "mulligans": 0},
]
const GREEN_FIRM := 0.25
const EASY := 0
const NORMAL := 1
const HARD := 2
const NIGHTMARE := 3

static var _ground := {}


## Defs.GROUND as it plays at this level. Sand is sand. holds: a hole that's a string of small
## landing places ("holds" in its json), whose fairways firm up only as much as greens do, or
## every drive would run off the far side.
static func ground(level: int, holds := false) -> Dictionary:
	if level == EASY:
		return Defs.GROUND
	var key := level + (10 if holds else 0)
	if not _ground.has(key):
		var l: Dictionary = LEVELS[level]
		var firm := float(l.firm)
		var out := {}
		for kind: int in Defs.GROUND:
			var g: Dictionary = Defs.GROUND[kind].duplicate(true)
			var f := firm * (GREEN_FIRM if kind == Defs.GREEN or (holds and kind == Defs.FAIRWAY) else 1.0)
			if kind != Defs.SAND:
				g.roll *= float(l.green if kind == Defs.GREEN or (holds and kind == Defs.FAIRWAY) else l.roll)
				g.bounce *= 1.0 + f * 0.6
				g.keep = lerpf(g.keep, 1.0, f)
				if g.has("soft"):
					g.soft = [float(g.soft[0]) * (1.0 + f), lerpf(g.soft[1], 1.0, f * 0.6)]
			out[kind] = g
		_ground[key] = out
	return _ground[key]


## The level with this id, or Easy.
static func find(id: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].id == id:
			return i
	return EASY
