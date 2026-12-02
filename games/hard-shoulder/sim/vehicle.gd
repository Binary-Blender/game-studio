extends RefCounted
## One car, bike or truck in the simulation. Pure data plus a little geometry.
## Frame: the world plane, heading 0 = +x (the road's direction at the start line).
## rs and rd are where the car is on the road (see Road), refreshed by the sim each tick.
## In the car's own frame x is forward and y is to the right.

const Defs := preload("res://sim/defs.gd")

class Mount:
	extends RefCounted
	var weapon: String
	var side: int
	var slot: int
	var ammo: int
	var ammo_max: int
	var cool := 0.0
	var alive := true
	var target := -1
	var aim := 0.0          # last aim angle in the car's frame, for the turret look
	var fired_at := -10.0

	func _init(w: String, s: int, sl: int, a: int, amax: int) -> void:
		weapon = w
		side = s
		slot = sl
		ammo = a
		ammo_max = amax

	func def() -> Dictionary:
		return Defs.weapon(weapon)

var id := 0
var team := 0
var kind := ""          # chassis id, raider id or "rig"
var model := ""         # model file name for the view
var name := ""
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var h := 0.0
var rs := 0.0          # distance along the road
var rd := 0.0          # offset across it, positive to the right of travel
var top := 30.0
var accel := 8.0
var turn := 2.5
var grip := 1.0
var mass := 1000.0
var length := 4.5
var width := 2.0
var ram := 1.0
var armor: Array = [0.0, 0.0, 0.0, 0.0]
var armor_max: Array = [0.0, 0.0, 0.0, 0.0]
var structure := 50.0
var structure_max := 50.0
var mounts: Array = []
var dead := false
var died_at := 0.0
var burn := 0.0
var bounty := 0
var brain: RefCounted = null
var want_heading := 0.0
var want_speed := 0.0
var boost := 1.0         # top-speed multiplier this tick (ram charges)
var last_hit_by := -1
var hurt_at := -10.0
var awake := true
var slot_index := 0      # trucks: place in the column
var paint := Color(0.8, 0.8, 0.8)
var telegraph := 0.0     # > 0 while winding up a ram (the view flashes lights)


func fwd() -> Vector2:
	return Vector2(cos(h), sin(h))


func right() -> Vector2:
	return Vector2(-sin(h), cos(h))


func to_local(p: Vector2) -> Vector2:
	var d := p - pos
	return Vector2(d.dot(fwd()), d.dot(right()))


func to_world(l: Vector2) -> Vector2:
	return pos + fwd() * l.x + right() * l.y


func speed_fwd() -> float:
	return vel.dot(fwd())


func radius() -> float:
	return width * 0.5


## Collision and hit shape: a row of circles along the body.
func circle_offsets() -> Array:
	var n := maxi(1, int(ceil(length / width)))
	var out: Array = []
	if n == 1:
		out.append(0.0)
		return out
	var span := length - width
	for i in n:
		out.append(-span * 0.5 + span * float(i) / float(n - 1))
	return out


func circles() -> Array:
	var f := fwd()
	var out: Array = []
	for o in circle_offsets():
		out.append(pos + f * float(o))
	return out


## Which side a point lies on, cut by the body's corner diagonals
## (never narrower than about 30 degrees for the ends).
func side_toward(p: Vector2) -> int:
	var l := to_local(p)
	var a := atan2(l.y, l.x)
	var corner := maxf(0.5, atan2(width * 0.5, length * 0.5))
	if absf(a) <= corner:
		return Defs.FRONT
	if absf(a) >= PI - corner:
		return Defs.BACK
	return Defs.RIGHT if a > 0.0 else Defs.LEFT


## Where a mount sits on the body, in the car's frame.
func mount_local(m: Mount) -> Vector2:
	var count := 0
	for o in mounts:
		if o.side == m.side:
			count += 1
	var t := 0.0
	if count > 1:
		t = (float(m.slot) / float(count - 1)) - 0.5
	match m.side:
		Defs.FRONT:
			return Vector2(length * 0.42, t * width * 0.55)
		Defs.BACK:
			return Vector2(-length * 0.42, t * width * 0.55)
		Defs.RIGHT:
			return Vector2(t * length * 0.45, width * 0.45)
		_:
			return Vector2(t * length * 0.45, -width * 0.45)


func armor_total() -> float:
	var s := 0.0
	for a in armor:
		s += float(a)
	return s


func firepower(side: int) -> float:
	var s := 0.0
	for m in mounts:
		if m.side == side and m.alive and m.ammo > 0:
			var d: Dictionary = m.def()
			s += float(d["dmg"]) * float(d["rate"]) * minf(1.0, float(m.ammo) / 10.0)
	return s
