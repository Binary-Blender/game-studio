extends RefCounted
## How enemies fight: a taunted enemy goes for its taunter; otherwise each keeps its
## target unless another robot is much nearer. Melee enemies charge; ranged ones keep
## their distance and back off when crowded.

const Unit := preload("res://scripts/sim/unit.gd")

## A nearer robot steals an enemy's attention only when it's this much (m) nearer.
const STICKY := 3.0


static func think(sim, e: Unit) -> void:
	var t: Unit = sim.unit(e.target)
	if e.taunted_by >= 0:
		t = sim.unit(e.taunted_by)
	else:
		var nearest := _nearest_crew(sim, e)
		if t == null or not t.alive() or t.side != Unit.CREW:
			t = nearest
		elif nearest != null and e.pos.distance_to(nearest.pos) + STICKY < e.pos.distance_to(t.pos):
			t = nearest
	if t == null:
		e.target = -1
		e.has_goal = false
		return
	e.target = t.id
	var d := e.pos.distance_to(t.pos)
	if e.is_ranged():
		if d < e.keep - 1.0:
			e.goal = sim.clamp_to_room(e.pos + (e.pos - t.pos).normalized() * 2.0, e.radius)
			e.has_goal = true
		elif not sim.in_reach(e, t):
			e.goal = t.pos
			e.has_goal = true
		else:
			e.has_goal = false
	else:
		e.has_goal = not sim.in_reach(e, t)
		e.goal = t.pos


static func _nearest_crew(sim, e: Unit) -> Unit:
	var best: Unit = null
	var best_d := INF
	for c: Unit in sim.crew():
		if not c.alive():
			continue
		var d := e.pos.distance_to(c.pos)
		if d < best_d:
			best_d = d
			best = c
	return best
