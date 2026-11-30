extends RefCounted
## What each ability does (data/abilities.json holds the numbers). Used by the player's
## clicks and by the crew AI alike, so both follow the same rules.

const Unit := preload("res://scripts/sim/unit.gd")
const Data := preload("res://scripts/data.gd")


## Why `ability` can't be used by `u` right now ("" when it can). For the buttons' hover.
static func blocked(sim, u: Unit, ability: String, ally := -1) -> String:
	if not u.alive():
		return "Wrecked"
	if u.cooldowns.get(ability, 0.0) > 0.0:
		return "Recharging: %.0f s" % ceilf(u.cooldowns[ability])
	var d := Data.ability(ability)
	if d["target"] == "ally":
		var t: Unit = sim.unit(ally)
		if t == null or t.side != Unit.CREW or not t.alive():
			return "Pick a working crew robot"
		if t.pos.distance_to(u.pos) > d["range"]:
			return "Out of range"
		if t.hp >= t.max_hp:
			return "Not damaged"
	return ""


## Uses it now; false (and nothing happens) when blocked.
static func use(sim, u: Unit, ability: String, at: Vector2, ally := -1) -> bool:
	if not ability in u.abilities or blocked(sim, u, ability, ally) != "":
		return false
	var d := Data.ability(ability)
	match ability:
		"taunt":
			for e: Unit in sim.enemies():
				if e.pos.distance_to(u.pos) <= d["radius"]:
					e.taunted_by = u.id
					e.taunt_left = d["duration"]
					e.target = u.id
		"brace":
			u.brace_left = d["duration"]
			u.brace_factor = d["factor"]
		"volley":
			at = _within(u.pos, at, d["range"])
			for e: Unit in sim.enemies():
				if e.pos.distance_to(at) <= d["radius"] + e.radius:
					sim.hurt(e, d["damage"], u)
		"roll":
			at = _within(u.pos, at, d["range"])
			u.pos = sim._out_of_pillars(sim.clamp_to_room(at, u.radius), u.radius)
			u.has_goal = false
		"mend":
			var t: Unit = sim.unit(ally)
			sim.repair(t, d["amount"], u)
			at = t.pos
		"field":
			for c: Unit in sim.crew():
				if c.pos.distance_to(u.pos) <= d["radius"]:
					sim.repair(c, d["amount"], u)
	u.cooldowns[ability] = d["cooldown"]
	sim.events.append({"type": "ability", "unit": u.id, "ability": ability, "at": at})
	return true


static func _within(from: Vector2, to: Vector2, reach: float) -> Vector2:
	var d := to - from
	return from + d.limit_length(reach)
