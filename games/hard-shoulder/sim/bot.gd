extends RefCounted
## Plays using only what the mouse can do (click a spot, click a raider),
## plus a garage routine. Used by the tests and the balance runner.

const Brains := preload("res://sim/brains.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")

var every := 15
var n := 0


func tick(sim: Sim) -> void:
	n += 1
	if n % every != 0:
		return
	var p := sim.player
	if p.dead:
		return
	# A rammer winding up on us: jump forward out of its path.
	for r: Vehicle in sim.raiders():
		if (r.brain is Brains.Ram or r.brain is Brains.Bomber) and r.brain.target == p.id \
				and (r.telegraph > 0.0 or r.brain.state == "charge") and r.pos.distance_to(p.pos) < 30.0:
			sim.set_station(p.pos - Vector2(18.0, 0.0))
			return
	# Grab a crate when it's close, or when hurt and it's not too far back.
	var hurt: bool = p.structure < p.structure_max * 0.6 or float(p.armor.min()) < 3.0
	for c: Sim.Crate in sim.crates:
		var d := c.pos.distance_to(p.pos)
		if d < 14.0 or (hurt and d < 45.0):
			sim.set_station(c.pos + Vector2(4.0, 0.0))
			return
	var threat: Vehicle = null
	var bd := INF
	for r: Vehicle in sim.raiders():
		if not r.awake:
			continue
		var d := r.pos.distance_to(p.pos) * 0.6
		for t: Vehicle in sim.trucks:
			if not t.dead:
				d = minf(d, r.pos.distance_to(t.pos))
		if d < bd:
			bd = d
			threat = r
	if threat == null:
		sim.set_station(Vector2(sim.anchor_x - 2.0, -5.5))
		return
	# Badly hurt: tuck in beside the lead rig, on the side away from the threat.
	if p.structure < p.structure_max * 0.4:
		for t: Vehicle in sim.trucks:
			if not t.dead:
				var away := 1.0 if threat.pos.y < t.pos.y else -1.0
				sim.set_station(t.pos + Vector2(2.0, away * 4.2))
				return
	# Bring the side with the most firepower left to bear, favouring the one already facing it.
	var facing := p.side_toward(threat.pos)
	var side := Defs.FRONT
	var best := -1.0
	for s in 4:
		var fp := p.firepower(s) * (0.6 + 0.4 * clampf(float(p.armor[s]) / 10.0, 0.0, 1.0))
		if s == facing:
			fp *= 1.6
		if fp > best:
			best = fp
			side = s
	if best <= 0.0:
		sim.set_station(Vector2(sim.anchor_x - 30.0, -12.0))
		return
	# A tailgater where nothing bears: stamp on the brakes so it overshoots.
	if facing == Defs.BACK and p.firepower(Defs.BACK) <= 0.0 and p.pos.distance_to(threat.pos) < 14.0:
		sim.set_station(p.pos - Vector2(25.0, 0.0))
		return
	match side:
		Defs.FRONT:
			sim.tail(threat.id)
		Defs.RIGHT:
			sim.set_station(threat.pos + Vector2(0.0, -7.0))
		Defs.LEFT:
			sim.set_station(threat.pos + Vector2(0.0, 7.0))
		_:
			if facing == Defs.BACK:
				sim.set_station(p.pos)
			else:
				sim.set_station(threat.pos + Vector2(12.0, 0.0))


## Between hauls: repair, reload, then spend on armor, guns and a bigger chassis.
static func shop(c: Career) -> void:
	c.repair()
	c.reload()
	var order := Defs.CHASSIS_ORDER
	var idx := order.find(c.chassis)
	if idx < order.size() - 1:
		var nxt := order[idx + 1]
		if c.money > c.chassis_cost(nxt) + 3500:
			c.change_chassis(nxt)
			for i in range(c.stash.size() - 1, -1, -1):
				for s in 4:
					if c.fit_from_stash(i, s) == "":
						break
			c.reload()
	# Fill empty mounts.
	for s in [Defs.FRONT, Defs.RIGHT, Defs.LEFT, Defs.BACK]:
		while c.used(s) < c.slots(s):
			var w := "cannon" if c.money > 9000 else "mg"
			if s == Defs.BACK and c.money > 4000:
				w = "mines"
			if c.load_used() + float(Defs.WEAPONS[w]["mass"]) + 60.0 > c.load_cap():
				break
			if c.buy_weapon(w, s) != "":
				break
	# Armor with what's left, keeping a reserve.
	var guard := 0
	while c.money > 1500 and guard < 200:
		guard += 1
		var low := 0
		for s in 4:
			if int(c.armor_max[s]) < int(c.armor_max[low]):
				low = s
		if c.add_armor(low, 2) != "":
			break
