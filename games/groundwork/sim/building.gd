extends RefCounted
## A building as pieces that hold each other up. A piece stands while it can be traced back to
## the ground through its neighbours without too long an overhang; take away what's under it
## and it comes down, and what it lands on may break too.
##
## A chimney ("stack") is different: undercut it and all of it goes over at once, the way it's
## pushed. The pieces come from data/<model>.json (assets/blender/build_motel.py, build_cannery.py).

const Defs := preload("res://sim/defs.gd")

const STANDING := 0
const LOOSE := 1                 # on its way down
const DOWN := 2                  # part of the rubble

## kind: [strength, the longest overhang it bears (m)]
const KINDS := {
	"wall": [1.0, 2.5], "slab": [1.25, 3.1], "steel": [0.7, 1.5], "fit": [0.35, 4.2], "loose": [0.4, 4.2], "base": [1e9, 1e9],
	"stack": [0.8, 1.6],
}

## Doors, windows, railings and beds hold up nothing but each other.
const WEAK := ["fit", "loose"]

var name := ""
var model := ""                  # the file its meshes are in
var wide := Vector2(12, 8)       # half the ground it covers, with room round it
var at := Vector2.ZERO
var yaw := 0.0
var meshes: Array = []
var pieces: Array = []           # {m, p (local), s, v, k, c, g, n}
var state := PackedByteArray()
var strength := PackedFloat32Array()
var where := PackedVector3Array()    # in the world
var reach := PackedVector3Array()    # half-size, in the world
var standing := 0                # pieces, not counting the base
var whole := 0
## Pieces let go this tick, for the site: [[piece, seconds until it falls]]
var released: Array = []
var changed := false             # something came down, so the paths past it may be open

const LOW := 3.4                 # a chimney is cut near its foot, not bitten half way up
## Which way a chimney goes over: away from the bucket or the blade.
var lean := Vector2.RIGHT

var tough := 1.0                 # how many times stronger than the motel

var _check := false


func setup(name_: String, meshes_: Array, pieces_: Array, at_: Vector2, yaw_: float, ground_y: float) -> void:
	name = name_
	meshes = meshes_
	pieces = pieces_
	at = at_
	yaw = yaw_
	state.resize(pieces.size())
	strength.resize(pieces.size())
	where.resize(pieces.size())
	reach.resize(pieces.size())
	var turn := Basis(Vector3.UP, yaw)
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		where[i] = turn * Vector3(p.p[0], p.p[1], p.p[2]) + Vector3(at.x, ground_y, at.y)
		var s := turn * Vector3(p.s[0], 0, p.s[2]) * 0.5
		reach[i] = Vector3(absf(s.x), float(p.s[1]) * 0.5, absf(s.z))
		if absf(sin(yaw * 2.0)) > 0.1:                     # turned off the grid: a round guess
			reach[i] = Vector3(maxf(p.s[0], p.s[2]) * 0.4, float(p.s[1]) * 0.5, maxf(p.s[0], p.s[2]) * 0.4)
		strength[i] = KINDS[p.k][0]
		if not p.k in ["base", "stack"]:
			strength[i] *= tough
		if p.k != "base":
			standing += 1
	whole = standing


func gone() -> bool:
	return standing == 0


## How far a point is from a piece's box.
func distance(i: int, p: Vector3) -> float:
	var d := (p - where[i]).abs() - reach[i]
	return Vector3(maxf(d.x, 0), maxf(d.y, 0), maxf(d.z, 0)).length()


## Is anything still standing within r of a point?
func touches(p: Vector3, r: float) -> bool:
	for i in pieces.size():
		if state[i] == STANDING and pieces[i].k != "base" and distance(i, p) < r:
			return true
	return false


## A blow at a point: everything within r loses strength, most at the middle.
func hit(p: Vector3, r: float, force: float) -> int:
	var broke := 0
	for i in pieces.size():
		if state[i] != STANDING or pieces[i].k == "base" or pieces[i].k == "stack" and where[i].y > LOW:
			continue
		var d := distance(i, p)
		if d < r:
			strength[i] -= force * (1.0 - 0.6 * d / r)
			if strength[i] <= 0.0:
				_let_go(i, 0.0)
				broke += 1
	return broke


## Where a piece of a falling chimney comes down.
func thrown(i: int) -> Vector2:
	return Vector2(where[i].x, where[i].z) + lean * maxf(where[i].y - 0.5, 0.0) * 1.02


## Something of this many cubic metres lands on whatever stands below it.
func land_on(i: int) -> void:
	var v: float = pieces[i].v
	var p := where[i]
	for j in pieces.size():
		if state[j] != STANDING or j == i or pieces[j].k == "base":
			continue
		var gap := p.y - reach[i].y - (where[j].y + reach[j].y)
		if gap > -0.3 and gap < 3.4 and absf(p.x - where[j].x) < reach[i].x + reach[j].x and absf(p.z - where[j].z) < reach[i].z + reach[j].z:
			strength[j] -= v * (0.55 + 0.4 * maxf(gap, 0.0))
			if strength[j] <= 0.0:
				_let_go(j, 0.05)


func _let_go(i: int, wait: float) -> void:
	state[i] = LOOSE
	standing -= 1
	released.append([i, wait])
	changed = true
	_check = true
	if pieces[i].k == "stack":
		for j in pieces.size():
			if state[j] == STANDING and pieces[j].k == "stack" and where[j].y > where[i].y - 0.1:
				state[j] = LOOSE
				standing -= 1
				released.append([j, 0.0])


## Finds everything that has lost its footing. Call once a tick.
func settle() -> void:
	if not _check:
		return
	_check = false
	var cost := PackedFloat32Array()
	cost.resize(pieces.size())
	cost.fill(1e9)
	var buckets: Array = []          # pieces waiting to pass their footing on, nearest first
	buckets.resize(64)
	for b in 64:
		buckets[b] = PackedInt32Array()
	for i in pieces.size():
		if state[i] == STANDING and pieces[i].g:
			cost[i] = 0.0
			buckets[0].append(i)
	var b := 0
	while b < 64:
		var line: PackedInt32Array = buckets[b]
		if line.is_empty():
			b += 1
			continue
		buckets[b] = PackedInt32Array()
		for i in line:
			if int(cost[i] * 8.0) < b:
				continue
			var holds: bool = not pieces[i].k in WEAK
			for j: int in pieces[i].n:
				if state[j] != STANDING or not (holds or pieces[j].k in WEAK):
					continue
				var d := where[j] - where[i]
				var flat := Vector2(d.x, d.z).length()
				var c := cost[i]
				if d.y > 0.3:
					c += flat * 0.45
				elif d.y < -0.3:
					c += flat * 0.7 + 1.1
				else:
					c += flat
				var most: float = KINDS[pieces[j].k][1]
				if c < cost[j] - 0.001 and c <= most:
					cost[j] = c
					buckets[clampi(int(c * 8.0), b, 63)].append(j)
	for i in pieces.size():
		if state[i] == STANDING and cost[i] > 1e8:
			# The higher parts hang on a moment longer.
			_let_go(i, 0.05 + fposmod(i * 0.618, 1.0) * 0.28 + where[i].y * 0.03)
	_check = false


## The solid parts low enough to stop a machine: [centre, half size] on the ground.
func footprint() -> Array:
	var out: Array = []
	for i in pieces.size():
		if state[i] == STANDING and pieces[i].k != "base" and where[i].y - reach[i].y < 2.6 + where[0].y:
			out.append([Vector2(where[i].x, where[i].z), Vector2(reach[i].x, reach[i].z)])
	return out
