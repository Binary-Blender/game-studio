extends RefCounted
## Dirt and rubble are never made or lost, heaps slump to a natural slope, and a blade cuts
## what's high and fills what's low.

const Defs := preload("res://sim/defs.gd")
const Ground := preload("res://sim/ground.gd")


func run(t) -> void:
	var g := Ground.new()
	g.add(40, 40, Vector3(30, 0, 0), 1.0)
	g.add(60, 40, Vector3(0, 20, 0), 1.0)
	_rest(g)
	t.check(g.total().is_equal_approx(Vector3(30, 20, 0)), "tipping keeps every cubic metre (%s)" % g.total())
	t.check(_steepest(g, 40, 40) < Defs.REPOSE_DIRT + 0.12, "a heap of dirt slumps until it can stand (%.2f)" % _steepest(g, 40, 40))
	t.check(g.height(40, 40) > 1.2 and g.height(40, 40) < 3.5, "and is still a heap (%.1f m)" % g.height(40, 40))
	var got := g.take(40, 40, 1.25, Defs.BUCKET)
	t.check(absf(got.x + got.y - Defs.BUCKET) < 0.05, "a bucket comes up full from a deep heap (%.2f)" % (got.x + got.y))
	_rest(g)
	t.check((g.total() + got).distance_to(Vector3(30, 20, 0)) < 0.01, "and the heap is short by just that")
	t.check(g.take(90, 90, 1.25, Defs.BUCKET) == Vector3.ZERO, "nothing comes up from bare ground")
	# A blade held level: shaves a bump and drops it in a dip.
	var load_ := Vector3.ZERO
	var bump := g.index(100, 50)
	var dip := g.index(103, 50)
	g.dirt[bump] = 1.0
	g.base[dip] = -0.6
	load_ = g.grade(bump, 0.2, load_, 8.0)
	t.check(absf(load_.x - 0.8 * Ground.AREA) < 0.001 and absf(g.dirt[bump] - 0.2) < 0.001, "the blade shaves down to its line")
	load_ = g.grade(dip, 0.0, load_, 8.0)
	t.check(load_.x < 0.06 and g.dirt[dip] > 0.55, "and fills up to it")


func _rest(g: Ground) -> void:
	for k in 4000:
		if g.resting():
			return
		g.settle()


func _steepest(g: Ground, x: float, z: float) -> float:
	var most := 0.0
	for dx in range(-12, 13):
		for dz in range(-12, 13):
			var i := g.index(x + dx * 0.5, z + dz * 0.5)
			var h := g.base[i] + g.dirt[i] + g.rub[i]
			if g.dirt[i] > 0.01:
				most = maxf(most, (h - g.base[i + 1] - g.dirt[i + 1] - g.rub[i + 1]) / Ground.CELL)
	return most
