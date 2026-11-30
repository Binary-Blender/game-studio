extends RefCounted
## A fight in one room, in real time on a fixed tick (docs/design.md, "Rules"). It holds
## every robot, steps them TICK seconds at a time, and records what happened as events
## for the view (shots, hits, repairs, abilities). Nothing here draws or reads input:
## the game (scripts/game.gd) turns clicks into orders, and the tests run fights headless.

const Unit := preload("res://scripts/sim/unit.gd")
const CrewAI := preload("res://scripts/sim/crew_ai.gd")
const EnemyAI := preload("res://scripts/sim/enemy_ai.gd")
const Abilities := preload("res://scripts/sim/abilities.gd")
const Data := preload("res://scripts/data.gd")

const TICK := 1.0 / 30.0
## Seconds between a cleared wave and the next.
const WAVE_GAP := 2.5
## The AI thinks this often (seconds); movement and attacks run every tick.
const THINK_EVERY := 0.2

var room := {}
var size := Vector2(24, 16)
## Rect2s that block movement and shots
var pillars: Array[Rect2] = []
var units: Array = []
var time := 0.0
var wave := 0          # waves started so far
var wave_count := 0
var wave_wait := 1.0   # seconds until the next wave starts
var result := ""       # "", "won" or "lost"
## What happened since the view last took them: dictionaries with a "type".
var events: Array = []
## Crew robots wrecked so far (for tests and the end card).
var events_seen_down := 0
var rng := RandomNumberGenerator.new()
var _next_id := 1
var _think_left := 0.0
var _by_id := {}


## A fight in room `room_id` with the crew `chassis` (ids), from seed `seed`.
func setup(room_id: String, chassis: Array, seed: int) -> void:
	rng.seed = seed
	room = Data.room(room_id)
	size = Vector2(room["size"][0], room["size"][1])
	for p: Array in room["pillars"]:
		pillars.append(Rect2(p[0], p[1], p[2], p[3]))
	wave_count = room["waves"].size()
	var start := Vector2(room["crew_start"][0], room["crew_start"][1])
	for i in chassis.size():
		var u := add_unit(Unit.CREW, chassis[i], start + Vector2(0, (i - 1) * 1.6))
		u.hold_at = u.pos


func add_unit(side: int, kind: String, at: Vector2) -> Unit:
	var d: Dictionary = Data.chassis(kind) if side == Unit.CREW else Data.enemy(kind)
	var u := Unit.new()
	u.id = _next_id
	_next_id += 1
	u.side = side
	u.kind = kind
	u.name = d["name"]
	u.role = d.get("role", "")
	u.pos = at
	u.radius = d["radius"]
	u.max_hp = d["hp"]
	u.hp = u.max_hp
	u.armour = d["armour"]
	u.speed = d["speed"]
	u.damage = d["attack"]["damage"]
	u.attack_range = d["attack"]["range"]
	u.attack_cooldown = d["attack"]["cooldown"]
	u.keep = d.get("keep", 0.0)
	u.abilities = d.get("abilities", [])
	for a: String in u.abilities:
		u.cooldowns[a] = 0.0
	u.facing = Vector2.RIGHT if side == Unit.CREW else Vector2.LEFT
	units.append(u)
	_by_id[u.id] = u
	return u


func unit(id: int) -> Unit:
	return _by_id.get(id)


func crew() -> Array:
	return units.filter(func(u: Unit) -> bool: return u.side == Unit.CREW)


func enemies(alive_only := true) -> Array:
	return units.filter(func(u: Unit) -> bool: return u.side == Unit.ENEMY and (u.alive() or not alive_only))


func controlled() -> Unit:
	for u: Unit in units:
		if u.controlled:
			return u
	return null


## Runs `seconds` of fight (whole ticks), stopping early when it's decided.
func run_for(seconds: float) -> void:
	var n := int(round(seconds / TICK))
	for i in n:
		if result != "":
			return
		step()


func step() -> void:
	if result != "":
		return
	time += TICK
	_waves()
	_think_left -= TICK
	var think := _think_left <= 0.0
	if think:
		_think_left = THINK_EVERY
	for u: Unit in units:
		if not u.alive():
			continue
		_tick_timers(u)
		if u.side == Unit.CREW:
			if u.controlled:
				CrewAI.obey(self, u)
			elif think:
				CrewAI.think(self, u)
		elif think:
			EnemyAI.think(self, u)
		_move(u)
		_try_attack(u)
	_separate()
	_check_end()


func _tick_timers(u: Unit) -> void:
	u.attack_wait = maxf(0.0, u.attack_wait - TICK)
	u.since_hit += TICK
	for a: String in u.cooldowns:
		u.cooldowns[a] = maxf(0.0, u.cooldowns[a] - TICK)
	if u.taunt_left > 0.0:
		u.taunt_left -= TICK
		var by := unit(u.taunted_by)
		if u.taunt_left <= 0.0 or by == null or not by.alive():
			u.taunted_by = -1
			u.taunt_left = 0.0
	if u.brace_left > 0.0:
		u.brace_left -= TICK
		if u.brace_left <= 0.0:
			u.brace_factor = 1.0


func _waves() -> void:
	if wave > 0 and not enemies().is_empty():
		return
	if wave >= wave_count:
		return
	wave_wait -= TICK
	if wave_wait > 0.0:
		return
	var spawns: Array = room["spawns"]
	var k := 0
	for entry: Array in room["waves"][wave]:
		for i in int(entry[1]):
			var p: Array = spawns[(k + rng.randi_range(0, spawns.size() - 1)) % spawns.size()]
			var at := Vector2(p[0], p[1]) + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
			add_unit(Unit.ENEMY, entry[0], clamp_to_room(at, 0.4))
			k += 1
	wave += 1
	wave_wait = WAVE_GAP
	events.append({"type": "wave", "wave": wave})


func _check_end() -> void:
	if crew().all(func(u: Unit) -> bool: return not u.alive()):
		result = "lost"
		events.append({"type": "end", "result": result})
	elif wave >= wave_count and enemies().is_empty():
		result = "won"
		events.append({"type": "end", "result": result})


# --- movement -------------------------------------------------------------------

func _move(u: Unit) -> void:
	u.moving = false
	if not u.has_goal:
		return
	var to := u.goal - u.pos
	var dist := to.length()
	if dist < 0.05:
		u.has_goal = false
		return
	var step_len := minf(dist, u.speed * TICK)
	var dir := _steer(u, to / dist)
	u.pos = clamp_to_room(u.pos + dir * step_len, u.radius)
	u.pos = _out_of_pillars(u.pos, u.radius)
	u.facing = dir
	u.moving = true


## Heads around a pillar in the way instead of into it: if the straight line ahead is
## blocked, aim for the nearer side of the pillar's inflated box.
func _steer(u: Unit, dir: Vector2) -> Vector2:
	var look := minf(2.5, u.pos.distance_to(u.goal))
	for r: Rect2 in pillars:
		var box := r.grow(u.radius + 0.1)
		if not _segment_hits_rect(u.pos, u.pos + dir * look, box):
			continue
		var c := box.get_center()
		var side := Vector2(-dir.y, dir.x)
		var s := 1.0 if side.dot(u.pos - c) + side.dot(u.goal - c) * 0.5 >= 0.0 else -1.0
		return (dir + side * s * 1.6).normalized()
	return dir


func _separate() -> void:
	var live := units.filter(func(u: Unit) -> bool: return u.alive())
	for i in live.size():
		var a: Unit = live[i]
		for j in range(i + 1, live.size()):
			var b: Unit = live[j]
			var d := b.pos - a.pos
			var min_d := a.radius + b.radius
			var len := d.length()
			if len >= min_d or len < 0.0001:
				continue
			var push := d / len * (min_d - len) * 0.5
			a.pos = _out_of_pillars(clamp_to_room(a.pos - push, a.radius), a.radius)
			b.pos = _out_of_pillars(clamp_to_room(b.pos + push, b.radius), b.radius)


func clamp_to_room(p: Vector2, r: float) -> Vector2:
	return p.clamp(Vector2(r, r), size - Vector2(r, r))


func _out_of_pillars(p: Vector2, r: float) -> Vector2:
	for rect: Rect2 in pillars:
		var box := rect.grow(r)
		if not box.has_point(p):
			continue
		var left := p.x - box.position.x
		var right := box.end.x - p.x
		var top := p.y - box.position.y
		var bottom := box.end.y - p.y
		var m := minf(minf(left, right), minf(top, bottom))
		if m == left: p.x = box.position.x
		elif m == right: p.x = box.end.x
		elif m == top: p.y = box.position.y
		else: p.y = box.end.y
	return p


static func _segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


## True when nothing blocks a shot from a to b.
func clear_shot(a: Vector2, b: Vector2) -> bool:
	for r: Rect2 in pillars:
		if _segment_hits_rect(a, b, r):
			return false
	return true


# --- combat ---------------------------------------------------------------------

func _try_attack(u: Unit) -> void:
	if u.target < 0 or u.attack_wait > 0.0:
		return
	var t := unit(u.target)
	if t == null or not t.alive():
		u.target = -1
		return
	if not in_reach(u, t):
		return
	u.facing = (t.pos - u.pos).normalized()
	u.attack_wait = u.attack_cooldown
	events.append({"type": "shot" if u.is_ranged() else "swing", "from": u.id, "to": t.id})
	hurt(t, u.damage, u)


## Close enough to hit with a basic attack, with a clear line for ranged attacks.
func in_reach(u: Unit, t: Unit) -> bool:
	var reach := u.attack_range + u.radius + t.radius
	if u.pos.distance_to(t.pos) > reach:
		return false
	return not u.is_ranged() or clear_shot(u.pos, t.pos)


## Deals damage (less armour, at least 1; halved while braced); returns what was dealt.
func hurt(t: Unit, amount: float, by: Unit) -> float:
	if not t.alive():
		return 0.0
	var dealt := maxf(1.0, amount - t.armour) * t.brace_factor
	dealt = minf(dealt, t.hp)
	t.hp -= dealt
	t.since_hit = 0.0
	if by != null:
		t.last_hit_by = by.id
	events.append({"type": "hit", "to": t.id, "amount": dealt, "by": by.id if by else -1})
	if not t.alive():
		t.hp = 0.0
		t.has_goal = false
		t.target = -1
		# A wreck can't be driven: the player's hands come off it.
		t.controlled = false
		t.order = {}
		events.append({"type": "down", "unit": t.id})
	return dealt


func repair(t: Unit, amount: float, by: Unit) -> float:
	var was_down := not t.alive()
	var healed := minf(amount, t.max_hp - t.hp)
	if healed <= 0.0:
		return 0.0
	t.hp += healed
	events.append({"type": "repair", "to": t.id, "amount": healed, "by": by.id if by else -1})
	if was_down:
		events.append({"type": "up", "unit": t.id})
	return healed


## Uses an ability now if it's ready; `at` is a point or an ally's position.
func use_ability(u: Unit, ability: String, at := Vector2.ZERO, ally := -1) -> bool:
	return Abilities.use(self, u, ability, at, ally)


# --- player orders --------------------------------------------------------------

## Hands a crew robot to the player (or back to its AI with `on` false). Only one at a time.
func set_controlled(u: Unit, on: bool) -> void:
	for other: Unit in crew():
		other.controlled = false
		other.order = {}
	if on and u != null and u.alive():
		u.controlled = true
		u.doing = "waiting for orders"
		u.has_goal = false
		u.target = -1


func order_move(u: Unit, at: Vector2) -> void:
	u.order = {"move": clamp_to_room(at, u.radius)}
	u.target = -1


func order_attack(u: Unit, enemy: Unit) -> void:
	u.order = {"attack": enemy.id}


func set_stance(u: Unit, stance: int) -> void:
	u.stance = stance
	u.hold_at = u.pos


## The live unit nearest to a point within `within` metres, of a side (or any with -1).
func unit_at(p: Vector2, side := -1, within := 1.0) -> Unit:
	var best: Unit = null
	var best_d := within
	for u: Unit in units:
		if side >= 0 and u.side != side:
			continue
		if not u.alive() and u.side == Unit.ENEMY:
			continue
		var d := u.pos.distance_to(p) - u.radius * 0.5
		if d < best_d:
			best_d = d
			best = u
	return best
