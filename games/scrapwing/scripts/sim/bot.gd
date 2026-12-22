extends RefCounted
## A pilot for tests and demo recordings: it lines up under the nearest enemy, collects
## pick-ups of its weapon's colour, and dodges by trying a ring of moves and picking the
## one whose path stays furthest from every bullet over the next 0.4 seconds. Not a good
## player, a steady one: it proves a stage can be flown, and that a pattern can be dodged.
##
##   var bot := Bot.new(world)
##   world.step(bot.aim())

const World := preload("res://scripts/sim/world.gd")

var world
## Use a bomb when a hit can't be dodged.
var use_bombs := true
## Collect weapon pick-ups only of this colour (-1: of the current weapon's).
var favourite := -1
## The y the bot likes to sit at.
var home_y := 600.0


func _init(w) -> void:
	world = w


func aim() -> Vector2:
	var p: Vector2 = world.player
	var goal := Vector2(_goal_x(), home_y)
	var best := goal
	var best_cost := INF
	var speed := float(world.tuning.player.speed) * 0.55
	var candidates := [Vector2.ZERO]
	for k in 16:
		var dir := Vector2.from_angle(TAU * k / 16.0)
		candidates.append(dir * 0.5)
		candidates.append(dir)
	var any_danger := false
	for c: Vector2 in candidates:
		var danger := _danger(p, c * speed)
		if danger > 0.0:
			any_danger = true
		var end := (p + c * speed * 0.3).clamp(Vector2(20, 40), world.field - Vector2(20, 20))
		var cost := danger * 1000.0 + end.distance_to(goal) * 0.4
		if cost < best_cost:
			best_cost = cost
			best = end
	if not any_danger:
		return goal
	if use_bombs and best_cost >= 1000.0 * 40.0 and world.bombs > 0:
		world.use_bomb()
	return best


## How close bullets (and ramming aircraft) come to a ship moving at `vel` from `from`.
func _danger(from: Vector2, vel: Vector2) -> float:
	var total := 0.0
	var reach := float(world.tuning.player.radius) + 12.0
	for b in world.bullets:
		if b.pos.distance_squared_to(from) > 160.0 * 160.0:
			continue
		for k in range(1, 6):
			var t := k * 0.08
			var d: float = (b.pos + b.vel * t).distance_to(from + vel * t)
			var r: float = reach + b.radius
			if d < r:
				total += (r - d) * (r - d) / (k * 0.5)
	for e in world.enemies:
		if e.ground:
			continue
		var r2: float = e.radius + 30.0
		for k in range(1, 5):
			var t := k * 0.1
			var d2: float = (e.pos + e.vel * t).distance_to(from + vel * t)
			if d2 < r2:
				total += (r2 - d2) * (r2 - d2) * 0.5
	return total


func _goal_x() -> float:
	var p: Vector2 = world.player
	# A pick-up worth having, if one is up.
	var want := favourite if favourite >= 0 else World.WEAPONS.find(world.weapon)
	for pk in world.pickups:
		if pk.kind == "weapon" and world.pickup_colour(pk) != want:
			continue
		if pk.pos.y > 80:
			home_y = clampf(pk.pos.y + 10.0, 300.0, 640.0)
			return pk.pos.x
	home_y = 600.0
	if world.weapon == "arc":
		# The arc reaches only so far: close in on the nearest aircraft (or the boss).
		var reach := float(world.tuning.weapons.arc.range[world.level - 1])
		var top := 0.0
		for e in world.enemies:
			if not e.ground and e.pos.y > 0.0:
				top = maxf(top, e.pos.y)
		if top > 0.0:
			home_y = clampf(top + reach * 0.75, 320.0, 620.0)
	var best_x := p.x
	var best_d := INF
	for e in world.enemies:
		if e.pos.y < 0 or e.pos.y > p.y - 60:
			continue
		var d: float = absf(e.pos.x - p.x) + (0.0 if not e.ground else 120.0) - (300.0 if e.big else 0.0)
		if d < best_d:
			best_d = d
			best_x = e.pos.x
	return clampf(best_x, 30.0, world.field.x - 30.0)
