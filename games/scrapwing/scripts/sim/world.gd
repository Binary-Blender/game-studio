extends RefCounted
## One stage of Scrapwing, as plain rules: the ship, its weapons, the enemies and their
## bullets, pick-ups, the score, lives, bombs and checkpoints. It knows nothing about
## drawing or sound: it steps at a fixed 60 per second (step()), and anything the screen
## should show or play once (an explosion, a sound, a new track) goes on `events` for
## the view to take. Seeded, so the same inputs always give the same stage, which is
## what lets the bots in tests/ play it (stack/00, principle 3).
##
## Coordinates are playfield units: 540 x 720, y down. Ground things (tanks, turrets,
## boats, medals) ride the scroll; aircraft move on their own.

const DB := preload("res://scripts/db.gd")

const STEP := 1.0 / 60.0
const WEAPONS := ["scatter", "lance", "arc"]
const SUBS := ["darts", "busters"]
## How long the boss warning shows before the boss arrives, and the pause after it dies.
const WARNING_TIME := 3.0
const CLEAR_TIME := 4.0

enum ShotKind { SHOT, DART, BUSTER }


class Shot:
	var pos: Vector2
	var vel: Vector2
	var damage := 1.0
	var kind := 0
	var life := 1.2
	var radius := 7.0
	var target = null   # a dart's Enemy or Part
	var land_y := 0.0   # where a buster comes down


class Bullet:
	var pos: Vector2
	var vel: Vector2
	var radius := 6.0
	var big := false
	var gone := false


## A boss's separately destroyable piece: a claw, a cannon.
class Part:
	var id := ""
	var sprite := ""
	var offset: Vector2
	var hp := 1.0
	var max_hp := 1.0
	var radius := 20.0
	var score := 0
	var fire: Array = []
	var timers: Array = []
	var dead := false
	var flash := 0.0
	var aim := PI / 2.0
	## The boss it belongs to, held weakly (a strong link both ways would never be freed).
	var _owner: WeakRef

	func pos() -> Vector2:
		return owner().pos + offset

	func owner():
		return _owner.get_ref()


class Enemy:
	var id := ""
	var def: Dictionary
	var sprite := ""
	var pos: Vector2
	var vel: Vector2
	var x0 := 0.0
	var hp := 1.0
	var max_hp := 1.0
	var radius := 16.0
	var score := 0
	var ground := false
	var boss := false
	var big := false
	var move := "straight"
	var params := {}
	var fire: Array = []
	var timers: Array = []
	var drop := ""
	var age := 0.0
	var flash := 0.0
	var dead := false
	var gone := false
	var aim := PI / 2.0
	var stage := 0      # hover / boss: 0 entering, 1 holding, 2 leaving
	var hold := 0.0
	var turned := 0.0
	var parts: Array = []
	var phase := 0


class Pickup:
	var kind := ""      # weapon, darts, busters, bomb, medal
	var pos: Vector2
	var vel: Vector2
	var age := 0.0
	var colour := 0     # a weapon pick-up's starting colour (0 scatter, 1 lance, 2 arc)
	var rides_ground := false


var tuning: Dictionary
var stage: Dictionary
var difficulty := "normal"
var _diff: Dictionary
var field := Vector2(540, 720)
var rng := RandomNumberGenerator.new()

## Stage clock, and how far the ground has scrolled (units).
var time := 0.0
var scroll := 0.0
var scrolling := true
## play, warning (boss coming), boss, clear (boss down, tally soon), done, over (no lives)
var state := "play"
var _state_time := 0.0
var _wave := 0

var enemies: Array = []
var shots: Array = []
var bullets: Array = []
var pickups: Array = []
var boss: Enemy = null

var player := Vector2.ZERO
var player_vel := Vector2.ZERO
## Where the mouse wants the ship (the ship chases it).
var target := Vector2.ZERO
var lives := 3
var bombs := 3
var score := 0
var weapon := "scatter"
var level := 1
var sub := ""
var sub_level := 0
var medal_index := 0
## Seconds left of safety after a respawn, and of the bomb.
var safe := 0.0
var bomb_time := 0.0
## Tests and the walkthrough bot: nothing can hit the ship.
var invincible := false
var checkpoint := 0.0
var continues := 0
var _next_extend := 0
var _extend_index := 0

## For the results card.
var kills := 0
var spawned := 0
var medals := 0
var deaths := 0
var bombs_used := 0

## Things the view shows this frame: the lance's beam and the arc's lightning.
var lance := {}
var arcs: Array = []
var events: Array = []

var _fire_cd := 0.0
var _sub_cd := 0.0


func _init(stage_id := "scrap_coast", difficulty_id := "normal", seed_value := 1) -> void:
	tuning = DB.tuning()
	stage = DB.stage(stage_id)
	difficulty = difficulty_id if tuning.difficulty.has(difficulty_id) else "normal"
	_diff = DB.difficulty(difficulty)
	field = Vector2(tuning.field[0], tuning.field[1])
	rng.seed = seed_value
	var p: Dictionary = tuning.player
	player = Vector2(p.start[0], p.start[1])
	target = player
	lives = int(p.lives)
	bombs = int(p.bombs)
	_next_extend = int(tuning.extends[0])
	safe = 1.0


# --- the stage -----------------------------------------------------------------------

func scroll_speed() -> float:
	return float(stage.get("scroll", 36.0)) if scrolling else 0.0


func boss_at() -> float:
	return float(stage.get("boss_at", 240.0))


func checkpoints() -> Array:
	return stage.get("checkpoints", [0.0])


## Takes one fixed step. `aim` is where the mouse wants the ship this step.
func step(aim := target) -> void:
	if state in ["over", "done"]:
		return
	target = aim.clamp(Vector2(16, 24), field - Vector2(16, 16))
	events_clear_frame()
	time += STEP
	_state_time += STEP
	scroll += scroll_speed() * STEP
	for cp: float in checkpoints():
		if time >= cp and cp > checkpoint:
			checkpoint = cp
			events.append({"type": "checkpoint"})
	_spawn_waves()
	_boss_timeline()
	_move_player()
	safe = maxf(0.0, safe - STEP)
	if bomb_time > 0.0:
		bomb_time = maxf(0.0, bomb_time - STEP)
		_bomb_damage()
	_fire_weapons()
	_move_shots()
	_move_enemies()
	_move_bullets()
	_move_pickups()
	_cleanup()


func events_clear_frame() -> void:
	lance = {}
	arcs = []


func _spawn_waves() -> void:
	var waves: Array = stage.get("waves", [])
	while _wave < waves.size() and float(waves[_wave].t) <= time:
		var w: Dictionary = waves[_wave]
		_wave += 1
		var count := int(w.get("count", 1))
		for i in count:
			# Later members of a wave come a little later (gap) and/or further across (dx).
			var delay := float(w.get("gap", 0.0)) * i
			var x := float(w.get("x", 0.5)) * field.x + float(w.get("dx", 0.0)) * i
			spawn(str(w.enemy), Vector2(x, float(w.get("y", -40.0)) - delay * _entry_speed(w)), w)


func _entry_speed(w: Dictionary) -> float:
	var def := DB.enemy(str(w.enemy))
	if def.get("ground", false):
		return float(stage.get("scroll", 36.0))
	return float(w.get("speed", def.get("speed", 150.0)))


func _boss_timeline() -> void:
	if state == "play" and time >= boss_at() and stage.has("boss"):
		state = "warning"
		_state_time = 0.0
		scrolling = false
		events.append({"type": "warning"})
		events.append({"type": "music", "id": str(stage.get("boss_music", "boss"))})
	elif state == "warning" and _state_time >= WARNING_TIME:
		state = "boss"
		_state_time = 0.0
		boss = spawn(str(stage.boss.enemy), Vector2(field.x / 2.0, -160.0), stage.boss)
	elif state == "clear" and _state_time >= CLEAR_TIME:
		state = "done"
		events.append({"type": "done"})


## Puts an enemy on the field. `w` is its wave entry (it may override the enemy's move,
## speed, drop and the like).
func spawn(id: String, at: Vector2, w := {}) -> Enemy:
	var def := DB.enemy(id)
	var e := Enemy.new()
	e.id = id
	e.def = def
	e.sprite = str(def.get("sprite", id))
	e.pos = at
	e.x0 = at.x
	e.hp = float(def.get("hp", 1))
	e.max_hp = e.hp
	e.radius = float(def.get("radius", 16))
	e.score = int(def.get("score", 100))
	e.ground = bool(def.get("ground", false))
	e.boss = bool(def.get("boss", false))
	e.big = bool(def.get("big", false)) or e.boss
	e.move = str(w.get("move", def.get("move", "straight")))
	e.params = def.get("params", {}).duplicate()
	for key: String in w:
		if not key in ["t", "enemy", "x", "y", "count", "gap", "dx", "move", "drop"]:
			e.params[key] = w[key]
	e.drop = str(w.get("drop", def.get("drop", "")))
	var speed := float(e.params.get("speed", def.get("speed", 150.0)))
	var angle := deg_to_rad(float(e.params.get("angle", 90.0)))
	e.vel = Vector2.from_angle(angle) * speed
	if e.ground:
		e.vel = Vector2(float(e.params.get("vx", 0.0)), float(e.params.get("vy", 0.0)))
	e.fire = def.get("fire", [])
	e.timers = _timers(e.fire)
	for pd: Dictionary in def.get("parts", []):
		var part := Part.new()
		part.id = str(pd.id)
		part.sprite = str(pd.get("sprite", pd.id))
		part.offset = Vector2(pd.offset[0], pd.offset[1])
		part.hp = float(pd.hp)
		part.max_hp = part.hp
		part.radius = float(pd.get("radius", 30))
		part.score = int(pd.get("score", 2000))
		part.fire = pd.get("fire", [])
		part.timers = _timers(part.fire)
		part._owner = weakref(e)
		e.parts.append(part)
	enemies.append(e)
	spawned += 1
	return e


func _timers(fire: Array) -> Array:
	var out := []
	for f: Dictionary in fire:
		out.append(float(f.get("start", 1.0)))
	return out


# --- the ship --------------------------------------------------------------------------

func _move_player() -> void:
	if state == "over":
		return
	var p: Dictionary = tuning.player
	# Chase the mouse: a velocity toward it, capped at the top speed, so the ship glides
	# after the pointer and can't teleport.
	var want := (target - player) * float(p.follow)
	var top := float(p.speed)
	if want.length() > top:
		want = want.normalized() * top
	player_vel = want
	player += player_vel * STEP
	player = player.clamp(Vector2(16, 24), field - Vector2(16, 16))


## Left click. False when there are no bombs (or one is already going off).
func use_bomb() -> bool:
	if bombs <= 0 or bomb_time > 0.0 or state in ["over", "done", "clear"]:
		return false
	bombs -= 1
	bombs_used += 1
	bomb_time = float(tuning.bomb.time)
	bullets.clear()
	events.append({"type": "bomb", "pos": player})
	return true


func _bomb_damage() -> void:
	for e: Enemy in enemies:
		if e.dead or not _on_screen(e.pos, e.radius):
			continue
		var dps := float(tuning.bomb.boss_dps if e.big else tuning.bomb.dps)
		_hurt(e, dps * STEP)
		for part: Part in e.parts:
			if not part.dead:
				_hurt(part, dps * STEP)
	bullets.clear()


func _hit_player() -> void:
	if invincible or safe > 0.0 or bomb_time > 0.0 or state in ["over", "done", "clear"]:
		return
	var p: Dictionary = tuning.player
	deaths += 1
	lives -= 1
	events.append({"type": "die", "pos": player})
	bullets.clear()
	level = maxi(1, level - int(p.lose_levels))
	if sub != "":
		sub_level -= 1
		if sub_level <= 0:
			sub = ""
			sub_level = 0
	if lives <= 0:
		state = "over"
		events.append({"type": "over"})
		return
	bombs = maxi(bombs, int(p.bombs))
	safe = float(p.safe_time)
	player = Vector2(player.x, float(p.start[1]))
	target = player


## After game over: back to the last checkpoint with fresh lives and the score at zero.
func continue_from_checkpoint() -> void:
	var p: Dictionary = tuning.player
	continues += 1
	rng.seed = rng.seed + 7919
	time = checkpoint
	scroll = float(stage.get("scroll", 36.0)) * minf(checkpoint, boss_at())
	scrolling = checkpoint < boss_at()
	enemies.clear()
	bullets.clear()
	shots.clear()
	pickups.clear()
	boss = null
	var waves: Array = stage.get("waves", [])
	_wave = 0
	while _wave < waves.size() and float(waves[_wave].t) < checkpoint:
		_wave += 1
	if checkpoint >= boss_at() and stage.has("boss"):
		state = "warning"
		_state_time = 0.0
		events.append({"type": "music", "id": str(stage.get("boss_music", "boss"))})
	else:
		state = "play"
		events.append({"type": "music", "id": str(stage.get("music", ""))})
	score = 0
	_extend_index = 0
	_next_extend = int(tuning.extends[0])
	lives = int(p.lives)
	bombs = int(p.bombs)
	level = maxi(level, int(p.continue_level))
	medal_index = 0
	safe = float(p.safe_time)
	player = Vector2(field.x / 2.0, float(p.start[1]))
	target = player


func add_score(points: int) -> void:
	score += points
	while score >= _next_extend:
		lives += 1
		events.append({"type": "extend"})
		_extend_index += 1
		var list: Array = tuning.extends
		_next_extend = int(list[_extend_index]) if _extend_index < list.size() else _next_extend + int(tuning.extend_every)


# --- the player's weapons --------------------------------------------------------------

func _fire_weapons() -> void:
	if state in ["over", "done", "clear"]:
		return
	var w: Dictionary = tuning.weapons
	var i := level - 1
	var muzzle := player + Vector2(0, -22)
	_fire_cd -= STEP
	match weapon:
		"scatter":
			if _fire_cd <= 0.0:
				_fire_cd += float(w.scatter.every)
				var n := int(w.scatter.shots[i])
				var spread := deg_to_rad(float(w.scatter.spread[i]))
				for k in n:
					var a := -PI / 2.0 + (0.0 if n == 1 else lerpf(-spread / 2.0, spread / 2.0, float(k) / (n - 1)))
					_add_shot(muzzle + Vector2((k - (n - 1) / 2.0) * 4.0, 0), Vector2.from_angle(a) * float(w.scatter.speed), float(w.scatter.damage))
				events.append({"type": "sound", "id": "shot"})
		"lance":
			_fire_cd = 0.0
			var width := float(w.lance.width[i])
			lance = {"x": player.x, "width": width, "from": muzzle.y}
			var dmg := float(w.lance.dps[i]) * STEP
			for e: Enemy in enemies:
				if e.dead or e.pos.y > muzzle.y + e.radius or e.pos.y < -e.radius:
					continue
				var hit_part := false
				for part: Part in e.parts:
					var pp := part.pos()
					if not part.dead and absf(pp.x - player.x) < width / 2.0 + part.radius and pp.y < muzzle.y:
						_hurt(part, dmg)
						hit_part = true
				if absf(e.pos.x - player.x) < width / 2.0 + e.radius * 0.8 and not hit_part:
					_hurt(e, dmg)
		"arc":
			if _fire_cd <= 0.0:
				_fire_cd += float(w.arc.every)
				_fire_arc(float(w.arc.range[i]), int(w.arc.chains[i]), float(w.arc.damage[i]), float(w.arc.chain_range))
	_fire_cd = maxf(_fire_cd, -0.2)
	if sub != "":
		_sub_cd -= STEP
		var j := sub_level - 1
		if _sub_cd <= 0.0:
			_sub_cd = float(w[sub].every[j])
			var n := int(w[sub].count[j])
			for k in n:
				var side := -1.0 if k % 2 == 0 else 1.0
				var row := float(k / 2)
				if sub == "darts":
					var s := Shot.new()
					s.kind = ShotKind.DART
					s.pos = player + Vector2(side * 18.0, -4.0 + row * 8.0)
					s.vel = Vector2(side * 0.5, -1.0).normalized() * float(w.darts.speed)
					s.damage = float(w.darts.damage)
					s.life = 2.6
					s.radius = 8.0
					shots.append(s)
				else:
					var s := Shot.new()
					s.kind = ShotKind.BUSTER
					var spread := (k - (n - 1) / 2.0) * 34.0
					s.pos = player + Vector2(spread * 0.4, -10.0)
					s.land_y = player.y - float(w.busters.reach) - row * 20.0
					s.vel = Vector2(spread * 1.6, -float(w.busters.reach) / 0.38)
					s.damage = float(w.busters.damage)
					s.life = 2.0
					shots.append(s)
			events.append({"type": "sound", "id": "dart" if sub == "darts" else "buster"})


func _add_shot(at: Vector2, vel: Vector2, damage: float) -> void:
	var s := Shot.new()
	s.pos = at
	s.vel = vel
	s.damage = damage
	shots.append(s)


## Lightning: from the ship to the nearest target in reach (ahead of it), then on to its
## nearest neighbours.
func _fire_arc(reach: float, chains: int, damage: float, chain_range: float) -> void:
	var from := player + Vector2(0, -20)
	var line := PackedVector2Array([from])
	var hit := []
	var first = _nearest_target(from, reach, hit, true)
	if first == null:
		return
	var current = first
	for k in chains + 1:
		var at: Vector2 = current.pos() if current is Part else current.pos
		line.append(at)
		_hurt(current, damage * (1.0 if k == 0 else 0.8))
		hit.append(current)
		if k == chains:
			break
		current = _nearest_target(at, chain_range, hit, false)
		if current == null:
			break
	arcs.append(line)
	events.append({"type": "sound", "id": "arc"})


func _nearest_target(from: Vector2, reach: float, skip: Array, ahead: bool):
	var best = null
	var best_d := reach
	for e: Enemy in enemies:
		if e.dead or not _on_screen(e.pos, 0.0):
			continue
		for part: Part in e.parts:
			var pp := part.pos()
			if part.dead or skip.has(part) or (ahead and pp.y > from.y + 40.0):
				continue
			var d := pp.distance_to(from) - part.radius
			if d < best_d:
				best_d = d
				best = part
		if skip.has(e) or (ahead and e.pos.y > from.y + 40.0):
			continue
		var d2 := e.pos.distance_to(from) - e.radius * 0.5
		if d2 < best_d:
			best_d = d2
			best = e
	return best


func _move_shots() -> void:
	var w: Dictionary = tuning.weapons
	for s: Shot in shots:
		s.life -= STEP
		match s.kind:
			ShotKind.DART:
				if s.target == null or _target_gone(s.target):
					s.target = _nearest_air(s.pos)
				if s.target != null:
					var to: Vector2 = (s.target.pos() if s.target is Part else s.target.pos) - s.pos
					var turn := float(w.darts.turn) * STEP
					s.vel = s.vel.rotated(clampf(s.vel.angle_to(to), -turn, turn))
				s.pos += s.vel * STEP
				_shot_hits(s, false)
			ShotKind.BUSTER:
				s.pos += s.vel * STEP
				s.vel.x *= 0.9
				if s.pos.y <= s.land_y:
					s.life = 0.0
					var r := float(w.busters.radius)
					events.append({"type": "explode", "pos": s.pos, "size": r, "ground": true, "quiet": true})
					for e: Enemy in enemies:
						if not e.dead and e.ground and e.pos.distance_to(s.pos) < r + e.radius * 0.5:
							_hurt(e, s.damage)
			_:
				s.pos += s.vel * STEP
				_shot_hits(s, true)
		if s.pos.y < -30 or s.pos.x < -30 or s.pos.x > field.x + 30:
			s.life = 0.0


func _target_gone(t) -> bool:
	if t is Part:
		return t.dead or t.owner() == null or t.owner().dead or t.owner().gone
	return t.dead or t.gone


func _nearest_air(from: Vector2):
	var best = null
	var best_d := INF
	for e: Enemy in enemies:
		if e.dead or e.ground or not _on_screen(e.pos, 0.0):
			continue
		var d := e.pos.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


## A shot that touches something hurts it and is used up. Main shots hit the ground too.
func _shot_hits(s: Shot, ground_too: bool) -> void:
	for e: Enemy in enemies:
		if e.dead or (e.ground and not ground_too) or not _on_screen(e.pos, e.radius):
			continue
		for part: Part in e.parts:
			if not part.dead and part.pos().distance_to(s.pos) < part.radius + s.radius:
				_hurt(part, s.damage)
				s.life = 0.0
				return
		if e.pos.distance_to(s.pos) < e.radius + s.radius:
			_hurt(e, s.damage)
			s.life = 0.0
			return


## Damage to an Enemy or a boss Part.
func _hurt(t, amount: float) -> void:
	if t.dead:
		return
	t.hp -= amount
	t.flash = 0.06
	if t.hp > 0.0:
		return
	t.dead = true
	if t is Part:
		add_score(t.score)
		events.append({"type": "explode", "pos": t.pos(), "size": t.radius * 1.6, "ground": false})
		events.append({"type": "score_text", "pos": t.pos(), "value": t.score})
		return
	_kill(t)


func _kill(e: Enemy) -> void:
	kills += 1
	add_score(e.score)
	events.append({"type": "explode", "pos": e.pos, "size": e.radius * (2.2 if e.big else 1.5), "ground": e.ground, "big": e.big})
	if e.big:
		events.append({"type": "score_text", "pos": e.pos, "value": e.score})
	for part: Part in e.parts:
		if not part.dead:
			part.dead = true
			events.append({"type": "explode", "pos": part.pos(), "size": part.radius * 1.6, "ground": false})
	if e.drop != "":
		for kind in e.drop.split(","):
			_drop(kind.strip_edges(), e.pos + Vector2(rng.randf_range(-12, 12), 0), e.ground)
	if e == boss:
		bullets.clear()
		state = "clear"
		_state_time = 0.0
		events.append({"type": "boss_down", "pos": e.pos})


func _drop(kind: String, at: Vector2, from_ground: bool) -> void:
	var p := Pickup.new()
	p.kind = kind
	p.pos = at
	p.rides_ground = from_ground and kind == "medal"
	p.colour = rng.randi_range(0, 2)
	var drift := float(tuning.pickup.drift)
	p.vel = Vector2(0, scroll_speed()) if p.rides_ground else Vector2(rng.randf_range(-1.0, 1.0) * drift, drift)
	pickups.append(p)


## The colour a weapon pick-up shows now: it changes every pickup.cycle seconds.
func pickup_colour(p: Pickup) -> int:
	return (p.colour + int(p.age / float(tuning.pickup.cycle))) % 3


func _move_pickups() -> void:
	var life := float(tuning.pickup.life)
	var reach := float(tuning.player.pickup_radius)
	for p: Pickup in pickups:
		p.age += STEP
		if p.rides_ground:
			p.vel = Vector2(0, scroll_speed())
		elif p.age < life:
			# Drift down and bounce off the sides and the lower third, so there's time to
			# pick the colour.
			if p.pos.x < 30 or p.pos.x > field.x - 30:
				p.vel.x = absf(p.vel.x) * (1.0 if p.pos.x < 30 else -1.0)
			if p.pos.y > field.y * 0.7:
				p.vel.y = -absf(p.vel.y)
			elif p.pos.y < 60:
				p.vel.y = absf(p.vel.y)
		else:
			p.vel = Vector2(0, 120)
		p.pos += p.vel * STEP
		if state != "over" and p.pos.distance_to(player) < reach:
			_collect(p)
			p.age = -1.0
		elif p.pos.y > field.y + 30:
			if p.kind == "medal":
				medal_index = 0
				events.append({"type": "medal_lost"})
			p.age = -1.0
	pickups = pickups.filter(func(p: Pickup) -> bool: return p.age >= 0.0)


func _collect(p: Pickup) -> void:
	var bonus := int(tuning.max_bonus)
	match p.kind:
		"weapon":
			var w: String = WEAPONS[pickup_colour(p)]
			if w == weapon and level >= 8:
				add_score(bonus)
				events.append({"type": "score_text", "pos": p.pos, "value": bonus})
			elif w == weapon:
				level += 1
			else:
				weapon = w
			events.append({"type": "powerup", "weapon": weapon, "level": level})
		"darts", "busters":
			if p.kind == sub and sub_level >= 4:
				add_score(bonus)
				events.append({"type": "score_text", "pos": p.pos, "value": bonus})
			elif p.kind == sub:
				sub_level += 1
			else:
				sub = p.kind
				sub_level = maxi(sub_level, 1)
			events.append({"type": "powerup", "sub": sub, "level": sub_level})
		"bomb":
			if bombs >= int(tuning.player.max_bombs):
				add_score(bonus)
				events.append({"type": "score_text", "pos": p.pos, "value": bonus})
			else:
				bombs += 1
			events.append({"type": "pickup", "kind": "bomb"})
		"medal":
			var values: Array = tuning.medals
			var value := int(values[medal_index])
			add_score(value)
			medals += 1
			medal_index = mini(medal_index + 1, values.size() - 1)
			events.append({"type": "medal", "pos": p.pos, "value": value})


# --- enemies ---------------------------------------------------------------------------

func _move_enemies() -> void:
	for e: Enemy in enemies:
		if e.dead:
			continue
		e.age += STEP
		e.flash = maxf(0.0, e.flash - STEP)
		_move(e)
		var to_player := player - e.pos
		e.aim = lerp_angle(e.aim, to_player.angle(), 0.08)
		_fire_all(e, e.fire, e.timers, e.pos, e.aim)
		for part: Part in e.parts:
			if part.dead:
				continue
			part.flash = maxf(0.0, part.flash - STEP)
			part.aim = lerp_angle(part.aim, (player - part.pos()).angle(), 0.08)
			_fire_all(e, part.fire, part.timers, part.pos(), part.aim)
		# Air enemies ram: touching one costs a life (not bosses' wide bodies, only their core).
		if not e.ground and state != "over":
			var reach := float(tuning.player.body_radius) * 0.5 + e.radius * (0.4 if e.big else 0.7)
			if e.pos.distance_to(player) < reach:
				_hit_player()


func _move(e: Enemy) -> void:
	var p := e.params
	match e.move:
		"swoop":
			# Dive, then curl away to one side and climb out.
			var turn_y := float(p.get("turn_y", 0.35)) * field.y
			if e.pos.y > turn_y and e.turned < deg_to_rad(float(p.get("turn", 200.0))):
				var rate := deg_to_rad(float(p.get("turn_rate", 150.0))) * STEP
				var dir := float(p.get("dir", 1.0))
				e.vel = e.vel.rotated(-dir * rate)
				e.turned += rate
			e.pos += e.vel * STEP
		"sine":
			e.pos.y += float(p.get("speed", 110.0)) * STEP
			var amp := float(p.get("amp", 60.0))
			var x := e.x0 + amp * sin(e.age * float(p.get("freq", 1.6)))
			e.vel = Vector2((x - e.pos.x) / STEP, float(p.get("speed", 110.0)))
			e.pos.x = x
		"hover", "boss":
			var stop := float(p.get("stop_y", 0.22)) * field.y
			var sway := float(p.get("sway", 0.0))
			match e.stage:
				0:
					e.vel = Vector2(0, maxf(40.0, (stop - e.pos.y) * 2.2))
					e.pos += e.vel * STEP
					if e.pos.y >= stop - 2.0:
						e.stage = 1
						e.hold = 0.0
				1:
					e.hold += STEP
					var x := e.x0 + sway * sin(e.hold * float(p.get("sway_freq", 0.6)))
					if e.move == "boss":
						x = field.x / 2.0 + sway * sin(e.hold * float(p.get("sway_freq", 0.45)))
					e.vel = Vector2((x - e.pos.x) / STEP, 0)
					e.pos.x = x
					if e.move == "hover" and e.hold >= float(p.get("hold", 4.0)):
						e.stage = 2
				2:
					var up := str(p.get("exit", "down")) == "up"
					e.vel.x = 0.0
					e.vel.y = move_toward(e.vel.y, (-1.0 if up else 1.0) * float(p.get("speed", 150.0)), 300.0 * STEP)
					e.pos += e.vel * STEP
		"ground":
			e.pos += (e.vel + Vector2(0, scroll_speed())) * STEP
		_:
			e.pos += e.vel * STEP
	if e.boss:
		var left := e.hp / e.max_hp
		e.phase = 1 if left < float(e.params.get("phase_at", 0.5)) else 0


func _fire_all(e: Enemy, fire: Array, timers: Array, from: Vector2, aim: float) -> void:
	if state in ["over", "clear", "done"] or e.dead:
		return
	for i in fire.size():
		var f: Dictionary = fire[i]
		if f.has("phase") and int(f.phase) != e.phase:
			continue
		timers[i] -= STEP * float(_diff.fire)
		if timers[i] > 0.0:
			continue
		timers[i] += float(f.get("every", 2.0))
		if _may_fire(e, from):
			_volley(f, from + Vector2(f.get("from", [0, 0])[0], f.get("from", [0, 0])[1]), aim, e)


## Fairness (docs/design.md, pillar 2): nothing fires from off the screen, from low down,
## from right next to the ship, or the moment it appears.
func _may_fire(e: Enemy, from: Vector2) -> bool:
	var f: Dictionary = tuning.fairness
	if from.y < 6.0 or from.x < 0.0 or from.x > field.x:
		return false
	if from.y > field.y * float(f.no_fire_below):
		return false
	if from.distance_to(player) < float(f.no_fire_within) and not e.big:
		return false
	return e.age >= float(f.first_shot_after)


func _volley(f: Dictionary, from: Vector2, aim: float, e: Enemy) -> void:
	var speed := float(f.get("speed", 160.0)) * float(_diff.bullet_speed)
	var count := int(f.get("count", 1))
	var big := bool(f.get("big", false))
	match str(f.get("type", "aimed")):
		"aimed", "fan_down":
			var centre := aim if f.type == "aimed" else PI / 2.0
			var spread := deg_to_rad(float(f.get("spread", 0.0)))
			for k in count:
				var a := centre + (0.0 if count == 1 else lerpf(-spread / 2.0, spread / 2.0, float(k) / (count - 1)))
				_add_bullet(from, Vector2.from_angle(a) * speed, big)
		"ring":
			var spin := deg_to_rad(float(f.get("spin", 0.0))) * e.age
			for k in count:
				_add_bullet(from, Vector2.from_angle(spin + TAU * k / count) * speed, big)
		"burst":
			# A short stream of aimed shots, each a little behind the last.
			for k in count:
				_add_bullet(from - Vector2.from_angle(aim) * k * float(f.get("step", 14.0)), Vector2.from_angle(aim) * speed, big)
	events.append({"type": "sound", "id": "enemy_shot"})


func _add_bullet(at: Vector2, vel: Vector2, big := false) -> void:
	var b := Bullet.new()
	b.pos = at
	b.vel = vel
	b.big = big
	b.radius = 9.0 if big else 6.0
	bullets.append(b)


## A bullet that reaches the fuselage costs a life. One that touches the rest of the ship
## (a wingtip, or any of it while it's safe after a respawn or during a bomb) bursts
## against the hull: nothing ever passes through the ship.
func _move_bullets() -> void:
	var hit := float(tuning.player.radius)
	var hull := float(tuning.player.hull_radius)
	for b: Bullet in bullets:
		b.pos += b.vel * STEP
		var d := b.pos.distance_to(player)
		if d < hit + b.radius * 0.75 and state != "over":
			_hit_player()
			if state == "over" or bullets.is_empty():
				return
			if not b.gone:
				_spark(b)
		elif d < hull + b.radius * 0.5 and state != "over":
			_spark(b)
	bullets = bullets.filter(func(b: Bullet) -> bool: return not b.gone)
	bullets = bullets.filter(func(b: Bullet) -> bool: return b.pos.x > -20 and b.pos.x < field.x + 20 and b.pos.y > -20 and b.pos.y < field.y + 20)


func _spark(b: Bullet) -> void:
	b.gone = true
	events.append({"type": "spark", "pos": b.pos})


func _on_screen(at: Vector2, margin: float) -> bool:
	return at.x > -margin and at.x < field.x + margin and at.y > -margin and at.y < field.y + margin


func _cleanup() -> void:
	shots = shots.filter(func(s: Shot) -> bool: return s.life > 0.0)
	for e: Enemy in enemies:
		if e.dead:
			continue
		var below := e.pos.y > field.y + e.radius + 60
		var sideways := e.pos.x < -e.radius - 80 or e.pos.x > field.x + e.radius + 80
		var above := e.pos.y < -e.radius - 120 and e.age > 2.0 and e.vel.y < 0.0
		if below or sideways or above:
			e.gone = true
	enemies = enemies.filter(func(e: Enemy) -> bool: return not e.dead and not e.gone)


# --- for the screen and the tests -------------------------------------------------------

## The value the next medal will add.
func next_medal() -> int:
	return int(tuning.medals[medal_index])


## Points for the results card: the stage's own score plus its bonuses.
func bonuses() -> Dictionary:
	var out := {}
	if deaths == 0 and continues == 0:
		out["No-miss bonus"] = int(tuning.score.no_miss)
	if bombs > 0:
		out["Bombs held (%d)" % bombs] = bombs * int(tuning.score.bomb_held)
	return out


func progress() -> float:
	return clampf(time / boss_at(), 0.0, 1.0)
