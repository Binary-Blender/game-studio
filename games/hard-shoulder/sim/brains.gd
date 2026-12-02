extends RefCounted
## Raider behaviour. Each brain only picks a point to hold and drives to it;
## the guns aim and fire on their own, exactly as they do for the player.

const Defs := preload("res://sim/defs.gd")
const Driver := preload("res://sim/driver.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")


static func make(kind: String, rng: RandomNumberGenerator) -> Brain:
	var b: Brain
	match kind:
		"tail":
			b = Tail.new()
		"flank":
			b = Flank.new()
		"standoff":
			b = Standoff.new()
		"ram":
			b = Ram.new()
		"bomber":
			b = Bomber.new()
		"siege":
			b = Siege.new()
		_:
			b = Boss.new()
	b.phase = rng.randf() * TAU
	return b


class Brain:
	extends RefCounted
	var target := -1
	var phase := 0.0
	var t := 0.0
	var crashed := false
	# What the raider last noticed about its target. Raiders react late, so a sharp
	# brake or swerve makes a tailgater overshoot.
	var seen_pos := Vector2.ZERO
	var seen_vel := Vector2.ZERO
	var seen_t := -99.0
	var react := 0.5

	func tick(_sim: Sim, _v: Vehicle, _dt: float) -> void:
		pass

	func aggro(v: Vehicle) -> float:
		return float(Defs.RAIDERS[v.kind].get("aggro", 0.25))

	## A valid target, choosing a new one when needed.
	func get_target(sim: Sim, v: Vehicle) -> Vehicle:
		var tv: Vehicle = sim.by_id.get(target)
		if tv == null or tv.dead:
			target = sim.pick_target(v, aggro(v))
			tv = sim.by_id.get(target)
			seen_t = -99.0
		return tv

	## Where the raider thinks the target is now.
	func seen(sim: Sim, tv: Vehicle) -> Vector2:
		if sim.time - seen_t >= react:
			seen_pos = tv.pos
			seen_vel = tv.vel
			seen_t = sim.time
			react = sim.rng.randf_range(0.35, 0.7)
		return seen_pos + seen_vel * (sim.time - seen_t)

	## The velocity to match: never slower than a crawl down the road.
	func seen_v(sim: Sim, tv: Vehicle) -> Vector2:
		return sim.floor_v(seen_vel, tv.rs, sim.convoy_speed * 0.6)

	## Where the raider wants to be: an offset from where it thinks the target is,
	## in the road's frame there (x along the road, y across it).
	func near(sim: Sim, tv: Vehicle, off: Vector2) -> Vector2:
		return seen(sim, tv) + sim.road.rel(tv.rs, off)

	## Hurt by the player: sometimes turn on them.
	func on_hurt(sim: Sim, v: Vehicle, src: int) -> void:
		if sim.player != null and src == sim.player.id and target != src and sim.rng.randf() < 0.3:
			target = src
			seen_t = -99.0

	## Nothing to chase: cruise behind the convoy.
	func idle(sim: Sim, v: Vehicle) -> void:
		Driver.pursue(v, sim.road.to_world(sim.anchor_x - 40.0, v.rd), sim.convoy_v(sim.anchor_x - 40.0))


## Offsets are in the road's frame: x down the road, y across it (see Brain.near).
class Tail:
	extends Brain
	## Bikes don't camp: tail for a few seconds, then blast past alongside and pick
	## someone new. Passing exposes them to side and front guns.
	var passing := false
	var lat_side := 1.0
	var until := 0.0

	func tick(sim: Sim, v: Vehicle, _dt: float) -> void:
		var tv := get_target(sim, v)
		if tv == null:
			idle(sim, v)
			return
		if until == 0.0:
			until = sim.time + sim.rng.randf_range(3.5, 6.5)
		if sim.time > until:
			passing = not passing
			if passing:
				lat_side = 1.0 if v.rd > tv.rd else -1.0
				until = sim.time + sim.rng.randf_range(2.5, 3.5)
			else:
				target = sim.pick_target(v, aggro(v))
				seen_t = -99.0
				until = sim.time + sim.rng.randf_range(3.5, 6.5)
				tv = get_target(sim, v)
				if tv == null:
					return
		if passing:
			var p := near(sim, tv, Vector2(tv.length * 0.5 + 14.0, lat_side * (tv.width * 0.5 + 3.0)))
			Driver.pursue(v, p, seen_v(sim, tv), 1.2)
			return
		var back := tv.length * 0.5 + v.length * 0.5 + 5.0 + 2.0 * sin(sim.time * 0.4 + phase)
		var lat := sin(sim.time * 0.8 + phase) * 1.8
		Driver.pursue(v, near(sim, tv, Vector2(-back, lat)), seen_v(sim, tv), 1.0)


class Flank:
	extends Brain

	func tick(sim: Sim, v: Vehicle, _dt: float) -> void:
		var tv := get_target(sim, v)
		if tv == null:
			idle(sim, v)
			return
		var gun_right: bool = v.mounts.size() > 0 and v.mounts[0].side == Defs.RIGHT
		var s := -1.0 if gun_right else 1.0
		var d := tv.width * 0.5 + v.width * 0.5 + 3.5
		var along := sin(sim.time * 0.45 + phase) * tv.length * 0.35
		Driver.pursue(v, near(sim, tv, Vector2(along, s * d)), seen_v(sim, tv), 0.9)


class Standoff:
	extends Brain

	func tick(sim: Sim, v: Vehicle, _dt: float) -> void:
		var tv := get_target(sim, v)
		if tv == null:
			idle(sim, v)
			return
		var back := tv.length * 0.5 + 24.0 + 4.0 * sin(sim.time * 0.3 + phase)
		var lat := sin(sim.time * 0.5 + phase) * 4.0
		Driver.pursue(v, near(sim, tv, Vector2(-back, lat)), seen_v(sim, tv), 0.8)


## Line up alongside, flash the lights, swerve in, back off, repeat.
class Ram:
	extends Brain
	var state := "line"
	var side := 1.0
	var aim := Vector2.ZERO

	func tick(sim: Sim, v: Vehicle, dt: float) -> void:
		var tv := get_target(sim, v)
		v.boost = 1.0
		v.telegraph = 0.0
		if tv == null:
			idle(sim, v)
			return
		t += dt
		var gap := tv.width * 0.5 + 7.0
		match state:
			"line":
				side = 1.0 if v.rd > tv.rd else -1.0
				var p := near(sim, tv, Vector2(0.0, side * gap))
				Driver.pursue(v, p, seen_v(sim, tv), 1.0)
				if (v.pos.distance_to(p) < 3.5 and t > 1.0) or t > 7.0:
					state = "windup"
					t = 0.0
					sim.emit({"t": "telegraph", "id": v.id})
			"windup":
				v.telegraph = 0.8 - t
				Driver.pursue(v, near(sim, tv, Vector2(0.0, side * gap)), seen_v(sim, tv), 1.0)
				if t > 0.8:
					state = "charge"
					t = 0.0
					crashed = false
					# Commit to where the target is heading now; a change of speed dodges it.
					aim = tv.pos + tv.vel * 0.45
			"charge":
				v.boost = 1.3
				Driver.charge(v, aim + sim.convoy_v(v.rs) * t)
				if crashed or t > 1.8:
					state = "recover"
					t = 0.0
			"recover":
				Driver.pursue(v, near(sim, tv, Vector2(-6.0, side * (gap + 5.0))), seen_v(sim, tv), 0.7)
				if t > 2.2:
					state = "line"
					t = 0.0


## Bomb bike: close in off the target's rear quarter, flash, then a committed dash.
## Touching anything hostile sets it off (see Sim._bomb_contact).
class Bomber:
	extends Brain
	var state := "close"
	var side := 1.0
	var aim := Vector2.ZERO

	func tick(sim: Sim, v: Vehicle, dt: float) -> void:
		var tv := get_target(sim, v)
		v.boost = 1.0
		v.telegraph = 0.0
		if tv == null:
			idle(sim, v)
			return
		t += dt
		match state:
			"close":
				side = 1.0 if v.rd > tv.rd else -1.0
				var p := near(sim, tv, Vector2(-tv.length * 0.5 - 6.0, side * (tv.width * 0.5 + 5.0)))
				Driver.pursue(v, p, seen_v(sim, tv), 1.1)
				if (v.pos.distance_to(p) < 4.0 and t > 0.8) or t > 9.0:
					state = "windup"
					t = 0.0
					sim.emit({"t": "telegraph", "id": v.id})
			"windup":
				v.telegraph = 0.6 - t
				Driver.pursue(v, near(sim, tv, Vector2(-tv.length * 0.5 - 6.0, side * (tv.width * 0.5 + 5.0))), seen_v(sim, tv), 1.1)
				if t > 0.6:
					state = "charge"
					t = 0.0
					aim = tv.pos + tv.vel * 0.4
			"charge":
				v.boost = 1.35
				Driver.charge(v, aim + sim.convoy_v(v.rs) * t)
				if t > 1.3:
					state = "close"
					t = 0.0


## Rocket truck: hangs back off a rig's rear quarter, locks on (lights flash for
## LOCK seconds), then fires a salvo at that rig only. A car in the way eats the rockets.
class Siege:
	extends Brain
	const LOCK := 2.4
	const SALVO := 3
	var state := "stalk"
	var side := 0.0
	var start_ammo := 0

	func tick(sim: Sim, v: Vehicle, dt: float) -> void:
		var tv := get_target(sim, v)
		v.telegraph = 0.0
		if tv == null:
			idle(sim, v)
			return
		if side == 0.0:
			side = 1.0 if v.rd >= tv.rd else -1.0
		t += dt
		var p := near(sim, tv, Vector2(-tv.length * 0.5 - 24.0 + 5.0 * sin(sim.time * 0.3 + phase), side * 10.0))
		Driver.pursue(v, p, seen_v(sim, tv), 0.8)
		if v.mounts.is_empty():
			return
		var m: Vehicle.Mount = v.mounts[0]
		if not m.alive:
			return
		match state:
			"stalk":
				m.cool = maxf(m.cool, 0.3)
				if t > 5.0 and v.pos.distance_to(tv.pos) < 60.0:
					state = "lock"
					t = 0.0
					sim.emit({"t": "lock", "id": v.id, "target": tv.id})
			"lock":
				v.telegraph = LOCK - t
				m.cool = maxf(m.cool, 0.3)
				if t > LOCK:
					state = "salvo"
					t = 0.0
					m.cool = 0.0
					start_ammo = m.ammo
			"salvo":
				if start_ammo - m.ammo >= SALVO or t > 3.5:
					state = "stalk"
					t = 0.0
					m.cool = maxf(m.cool, 0.3)

	## Only a truck will do; the player just gets in the way.
	func on_hurt(_sim: Sim, _v: Vehicle, _src: int) -> void:
		pass


## The war rig: settles beside a truck and pounds it with both broadsides.
class Boss:
	extends Brain

	func tick(sim: Sim, v: Vehicle, _dt: float) -> void:
		var tv := get_target(sim, v)
		if tv == null:
			idle(sim, v)
			return
		var s := 1.0 if v.rd > tv.rd else -1.0
		var along := sin(sim.time * 0.25 + phase) * 4.0
		Driver.pursue(v, near(sim, tv, Vector2(along, s * (tv.width * 0.5 + v.width * 0.5 + 4.0))), seen_v(sim, tv), 0.6)
