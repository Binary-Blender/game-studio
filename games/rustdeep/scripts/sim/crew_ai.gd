extends RefCounted
## How the crew fights when the player isn't driving it (pillar 1, docs/design.md):
## abilities first when they're clearly worth it, then a target and a spot chosen by
## the robot's stance and role. Each choice leaves a short reason in `doing`.
##
## obey() is the other half: a robot the player controls follows its order, and
## fights back on its own only when it has nothing to do.

const Unit := preload("res://scripts/sim/unit.gd")
const Abilities := preload("res://scripts/sim/abilities.gd")
const Data := preload("res://scripts/data.gd")

## How far from the crew a Defensive robot looks for enemies, and strays (m).
const GUARD_RADIUS := 7.0
const LEASH := 6.0
## A ranged robot steps away from a melee enemy closer than this (m).
const TOO_CLOSE := 2.2
## Follow keeps within this of the leader (m).
const FOLLOW_GAP := 2.5


# --- the player's robot ---------------------------------------------------------

static func obey(sim, u: Unit) -> void:
	if u.order.has("move"):
		u.goal = u.order["move"]
		u.has_goal = true
		u.target = -1
		u.doing = "moving"
		if u.pos.distance_to(u.goal) < 0.15:
			u.order = {}
			u.has_goal = false
		return
	if u.order.has("attack"):
		var t: Unit = sim.unit(u.order["attack"])
		if t == null or not t.alive():
			u.order = {}
		else:
			u.target = t.id
			u.has_goal = not sim.in_reach(u, t)
			u.goal = t.pos
			u.doing = "attacking " + t.name
			return
	# Nothing ordered: stand and shoot back at whatever is in reach.
	u.has_goal = false
	var t := _best_in_reach(sim, u)
	u.target = t.id if t else -1
	u.doing = "waiting for orders"


# --- the crew AI ----------------------------------------------------------------

static func think(sim, u: Unit) -> void:
	if _abilities(sim, u):
		return
	var leader := _anchor(sim, u)
	match u.stance:
		Unit.Stance.AGGRESSIVE:
			_aggressive(sim, u)
		Unit.Stance.HOLD:
			_hold(sim, u)
		Unit.Stance.FOLLOW:
			_follow(sim, u, leader)
		_:
			_defensive(sim, u, leader)
	_kite(sim, u, leader)


static func _aggressive(sim, u: Unit) -> void:
	var t := _weakest_near(sim, u, 10.0)
	if t == null:
		t = _nearest_enemy(sim, u.pos)
	if t == null:
		_regroup(sim, u, _centre(sim))
		return
	_engage(sim, u, t, "attacking ")


static func _defensive(sim, u: Unit, anchor: Vector2) -> void:
	if u.role == "support":
		_support(sim, u, anchor)
		return
	# Guard the most hurt ally first: hit whatever is hitting it.
	var t := _threat_to_weakest(sim, u)
	if t != null:
		_engage(sim, u, t, "guarding " + _most_hurt(sim, 0.75).name + " from ")
		return
	t = _nearest_enemy(sim, anchor, GUARD_RADIUS)
	if t == null or (u.pos.distance_to(anchor) > LEASH + 2.0 and t.pos.distance_to(anchor) > LEASH):
		_regroup(sim, u, anchor)
		return
	_engage(sim, u, t, "defending the crew from ")


static func _hold(sim, u: Unit) -> void:
	var t := _best_in_reach(sim, u)
	u.target = t.id if t else -1
	u.goal = u.hold_at
	u.has_goal = u.pos.distance_to(u.hold_at) > 0.3
	u.doing = "holding" + (": firing" if t else "")


static func _follow(sim, u: Unit, leader_at: Vector2) -> void:
	u.goal = leader_at
	u.has_goal = u.pos.distance_to(leader_at) > FOLLOW_GAP
	var t: Unit = sim.unit(u.last_hit_by)
	if t != null and t.alive() and u.since_hit < 3.0 and sim.in_reach(u, t):
		u.target = t.id
		u.doing = "following, hitting back"
	else:
		t = _best_in_reach(sim, u)
		# Follow fights only what's on top of it.
		u.target = t.id if t and t.pos.distance_to(u.pos) < 2.5 else -1
		u.doing = "following"


## Support on Defensive: stay behind the crew, away from the enemy, and shoot what's
## in reach when nobody needs repairs.
static func _support(sim, u: Unit, anchor: Vector2) -> void:
	var wreck := _wreck(sim)
	if wreck != null and u.cooldowns.get("field", 99.0) <= 2.0 and "field" in u.abilities:
		u.goal = wreck.pos
		u.has_goal = u.pos.distance_to(wreck.pos) > 3.0
		u.target = -1
		u.doing = "going to rebuild " + wreck.name
		return
	var hurt := _most_hurt(sim, 0.65)
	if hurt != null and hurt != u and u.cooldowns.get("mend", 99.0) <= 1.0:
		u.goal = hurt.pos
		u.has_goal = u.pos.distance_to(hurt.pos) > Data.ability("mend")["range"] - 1.0
		u.doing = "going to repair " + hurt.name
	else:
		var foes := _enemy_centre(sim)
		var spot := anchor
		if foes != Vector2.INF:
			spot = anchor + (anchor - foes).normalized() * 2.5
		u.goal = sim.clamp_to_room(spot, u.radius)
		u.has_goal = u.pos.distance_to(u.goal) > 1.5
		u.doing = "staying behind the crew"
	var t := _best_in_reach(sim, u)
	u.target = t.id if t else -1


## Into reach of `t`: melee walks up to it; ranged stops once it has a clear shot.
static func _engage(sim, u: Unit, t: Unit, why: String) -> void:
	u.target = t.id
	u.goal = t.pos
	u.has_goal = not sim.in_reach(u, t)
	if u.is_ranged() and sim.in_reach(u, t) and u.pos.distance_to(t.pos) < u.attack_range * 0.5:
		u.has_goal = false
	u.doing = why + t.name


## Ranged robots step away from a melee enemy on top of them (not on Hold).
static func _kite(sim, u: Unit, anchor: Vector2) -> void:
	if not u.is_ranged() or u.stance == Unit.Stance.HOLD:
		return
	for e: Unit in sim.enemies():
		if e.is_ranged() or e.target != u.id:
			continue
		if e.pos.distance_to(u.pos) < TOO_CLOSE + e.radius:
			var away := (u.pos - e.pos).normalized()
			var to_crew := (anchor - u.pos).normalized() if anchor.distance_to(u.pos) > 0.5 else Vector2.ZERO
			u.goal = sim.clamp_to_room(u.pos + (away * 2.0 + to_crew).normalized() * 2.5, u.radius)
			u.has_goal = true
			u.doing = "backing away from " + e.name
			return


static func _regroup(sim, u: Unit, anchor: Vector2) -> void:
	var crew: Array = sim.crew()
	var i := crew.find(u)
	var spot := anchor + Vector2(-1.2, (i - 1) * 1.4)
	u.goal = sim.clamp_to_room(spot, u.radius)
	u.has_goal = u.pos.distance_to(u.goal) > 1.0
	u.target = -1
	u.doing = "regrouping" if u.has_goal else "watching"


# --- abilities ------------------------------------------------------------------

## Uses an ability when it's clearly worth it. True if one was used this think.
static func _abilities(sim, u: Unit) -> bool:
	for a: String in u.abilities:
		if u.cooldowns.get(a, 0.0) > 0.0:
			continue
		match a:
			"taunt":
				var r: float = Data.ability(a)["radius"]
				var off_me := 0
				for e: Unit in sim.enemies():
					if e.pos.distance_to(u.pos) <= r and e.target != u.id:
						off_me += 1
				var ally_in_trouble := _most_hurt(sim, 0.45)
				if off_me >= 2 or (ally_in_trouble != null and ally_in_trouble != u and off_me >= 1):
					u.doing = "taunting"
					return sim.use_ability(u, a)
			"brace":
				var close := _count_near(sim, u.pos, 2.5)
				if (u.hp_frac() < 0.5 and close >= 1) or close >= 3:
					return sim.use_ability(u, a)
			"volley":
				var best := Vector2.INF
				var best_n := 2
				var reach: float = Data.ability(a)["range"]
				var r: float = Data.ability(a)["radius"]
				for e: Unit in sim.enemies():
					if e.pos.distance_to(u.pos) > reach:
						continue
					var n := _count_near(sim, e.pos, r)
					if n > best_n:
						best_n = n
						best = e.pos
				if best != Vector2.INF:
					u.doing = "firing a volley"
					return sim.use_ability(u, a, best)
			"roll":
				if u.hp_frac() < 0.6 and u.stance != Unit.Stance.HOLD:
					for e: Unit in sim.enemies():
						if not e.is_ranged() and e.pos.distance_to(u.pos) < 1.8:
							var away := (u.pos - e.pos).normalized()
							return sim.use_ability(u, a, u.pos + away * 4.5)
			"mend":
				var hurt := _most_hurt(sim, 0.65, u.pos, Data.ability(a)["range"])
				if hurt != null:
					u.doing = "repairing " + hurt.name
					return sim.use_ability(u, a, hurt.pos, hurt.id)
			"field":
				var r: float = Data.ability(a)["radius"]
				var wreck := _wreck(sim)
				var hurt_near := 0
				for c: Unit in sim.crew():
					if c.alive() and c.pos.distance_to(u.pos) <= r and c.hp_frac() < 0.7:
						hurt_near += 1
				if (wreck != null and wreck.pos.distance_to(u.pos) <= r) or hurt_near >= 2:
					u.doing = "repair field"
					return sim.use_ability(u, a)
	return false


# --- looking around -------------------------------------------------------------

## Where the crew gathers: the controlled robot, or the middle of the working crew.
static func _anchor(sim, u: Unit) -> Vector2:
	var c: Unit = sim.controlled()
	if c != null and c != u and c.alive():
		return c.pos
	return _centre(sim)


static func _centre(sim) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for c: Unit in sim.crew():
		if c.alive():
			sum += c.pos
			n += 1
	return sum / n if n else Vector2.ZERO


static func _enemy_centre(sim) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for e: Unit in sim.enemies():
		sum += e.pos
		n += 1
	return sum / n if n else Vector2.INF


static func _nearest_enemy(sim, from: Vector2, within := INF) -> Unit:
	var best: Unit = null
	var best_d := within
	for e: Unit in sim.enemies():
		var d := from.distance_to(e.pos)
		if d < best_d:
			best_d = d
			best = e
	return best


static func _weakest_near(sim, u: Unit, within: float) -> Unit:
	var best: Unit = null
	for e: Unit in sim.enemies():
		if e.pos.distance_to(u.pos) > within:
			continue
		if best == null or e.hp < best.hp:
			best = e
	return best


## The enemy in reach to hit now: one already targeted, else the weakest.
static func _best_in_reach(sim, u: Unit) -> Unit:
	var cur: Unit = sim.unit(u.target)
	if cur != null and cur.alive() and cur.side == Unit.ENEMY and sim.in_reach(u, cur):
		return cur
	var best: Unit = null
	for e: Unit in sim.enemies():
		if sim.in_reach(u, e) and (best == null or e.hp < best.hp):
			best = e
	return best


## The working crew robot below `below` of its health, most hurt first (optionally
## within `within` of `from`).
static func _most_hurt(sim, below := 0.999, from := Vector2.ZERO, within := INF) -> Unit:
	var best: Unit = null
	for c: Unit in sim.crew():
		if not c.alive() or c.hp_frac() >= below or c.pos.distance_to(from) > within:
			continue
		if best == null or c.hp_frac() < best.hp_frac():
			best = c
	return best


## The nearest enemy hitting the most hurt ally (other than this robot).
static func _threat_to_weakest(sim, u: Unit) -> Unit:
	var hurt := _most_hurt(sim, 0.75)
	if hurt == null or hurt == u:
		return null
	var best: Unit = null
	var best_d := INF
	for e: Unit in sim.enemies():
		if e.target != hurt.id:
			continue
		var d := e.pos.distance_to(hurt.pos)
		if d < best_d:
			best_d = d
			best = e
	return best


static func _wreck(sim) -> Unit:
	for c: Unit in sim.crew():
		if not c.alive():
			return c
	return null


static func _count_near(sim, p: Vector2, r: float) -> int:
	var n := 0
	for e: Unit in sim.enemies():
		if e.pos.distance_to(p) <= r:
			n += 1
	return n
