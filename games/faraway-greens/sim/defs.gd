extends RefCounted
## The numbers behind the game: clubs, kinds of ground, and the sizes everything shares.
## Metres and seconds throughout. No graphics in sim/ (stack/13-3d-games.md).

const BALL_R := 0.42
const CUP_R := 1.05
const TICK := 1.0 / 120.0

enum { ROUGH, FAIRWAY, GREEN, SAND, STONE }

## roll: how hard the ground slows a rolling ball (m/s each second).
## bounce: how much of the drop comes back up. keep: how much forward speed survives a
## landing. lie: how much of a club's reach is left when you hit from it.
## soft: turf that gives way: what bounce and keep fall to when the ball comes in hard
## (HARD_FROM to HARD_AT, m/s straight down), so a drive bounds on down an ordinary fairway
## (it lands at about 21) while a plunge off First Light's ledge (35) digs in. Greens check more.
const GROUND := {
	ROUGH: {"name": "Rough", "roll": 5.0, "bounce": 0.38, "keep": 0.62, "lie": 0.85, "soft": [0.14, 0.32]},
	FAIRWAY: {"name": "Fairway", "roll": 2.3, "bounce": 0.55, "keep": 0.8, "lie": 1.0, "soft": [0.17, 0.32]},
	GREEN: {"name": "Green", "roll": 1.15, "bounce": 0.48, "keep": 0.64, "lie": 1.0, "soft": [0.13, 0.12]},
	SAND: {"name": "Sand", "roll": 11.0, "bounce": 0.04, "keep": 0.28, "lie": 0.65},
	STONE: {"name": "Stone", "roll": 2.0, "bounce": 0.55, "keep": 0.85, "lie": 0.9},
}

const HARD_FROM := 3.0
const HARD_AT := 34.0
## Coming down at this speed or faster, a landing takes its full share of the forward speed.
const BITE := 8.0
const TURF_BITE := 3.5

## carry: how far it flies in still air at full power, before the course's own multiplier.
## A putter's carry is its longest roll on a green. loft: degrees.
const CLUBS := [
	{"id": "driver", "name": "Driver", "carry": 130.0, "loft": 33.0, "grip": 1.0},
	{"id": "iron", "name": "Iron", "carry": 80.0, "loft": 42.0, "grip": 0.85},
	{"id": "wedge", "name": "Wedge", "carry": 40.0, "loft": 56.0, "grip": 0.55},
	{"id": "putter", "name": "Putter", "carry": 42.0, "loft": 0.0, "grip": 1.0},
]
const DRIVER := 0
const IRON := 1
const WEDGE := 2
const PUTTER := 3

## A missed accuracy click: degrees off line, and sideways push while it flies.
const MISS_ANGLE := 6.0
const MISS_CURVE := 2.2
## Inside this, the swing counts as dead straight.
const PERFECT := 0.09

const MAX_STROKES := 10
const LOST_DISTANCE := 80.0


## The unit direction on the ground for an angle in degrees (from +x towards +z).
static func heading(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a), 0.0, sin(a))


static func score_name(strokes: int, par: int) -> String:
	if strokes == 1:
		return "Hole in one!"
	match strokes - par:
		-3: return "Albatross!"
		-2: return "Eagle!"
		-1: return "Birdie!"
		0: return "Par"
		1: return "Bogey"
		2: return "Double bogey"
	return "Holed in %d" % strokes if strokes > par else "Under par!"


static func to_par(n: int) -> String:
	return "Even" if n == 0 else "%+d" % n
