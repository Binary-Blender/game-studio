extends RefCounted
## Turns "be at this point, moving with this velocity" into a heading and a speed.
## Everyone drives through this: the mouse, the raiders and the trucks.

const Vehicle := preload("res://sim/vehicle.gd")

const REVERSE_TOP := 6.0


## Hold a point that may itself be moving (a spot beside the convoy, behind a raider).
## gain: how hard to close the gap. Never turns round while escorting something moving:
## a point behind you just means "ease off and let it come back to you".
static func pursue(v: Vehicle, target: Vector2, tvel: Vector2, gain := 0.85) -> void:
	var err := target - v.pos
	var desired := tvel + Vector2(err.x * gain, err.y * gain * 0.8)
	var tspeed := tvel.length()
	if tspeed > 3.0:
		var dir := tvel / tspeed
		var along := desired.dot(dir)
		var floor_speed := tspeed * 0.3
		if along < floor_speed:
			desired += dir * (floor_speed - along)
	var top := v.top * v.boost
	if desired.length() > top:
		desired = desired.normalized() * top
	var sp := desired.length()
	if sp < 0.5:
		v.want_speed = 0.0
		v.want_heading = v.h
		return
	var hd := desired.angle()
	var herr := wrapf(hd - v.h, -PI, PI)
	var dist := err.length()
	# A close point behind a car that has stopped: back up to it instead of looping round.
	if tspeed < 3.0 and absf(herr) > 2.2 and dist < 7.0:
		v.want_heading = wrapf(hd + PI, -PI, PI)
		v.want_speed = -minf(REVERSE_TOP, dist * 1.5)
		return
	var turn_slow := clampf(1.0 - (absf(herr) - 0.45) / 1.8, 0.4, 1.0)
	v.want_heading = hd
	v.want_speed = sp * turn_slow


## Drive straight at a point at full chat (ram charges).
static func charge(v: Vehicle, target: Vector2) -> void:
	v.want_heading = (target - v.pos).angle()
	v.want_speed = v.top * v.boost
