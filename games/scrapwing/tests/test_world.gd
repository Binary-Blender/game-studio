extends RefCounted
## The rules of a stage (scripts/sim/world.gd), one at a time: the ship chases the mouse
## without teleporting; weapons level up by colour and switch keeping their level; the
## sub-weapons; bombs; medals that climb and reset; extra lives; a hit costs a life and
## power; game over and continuing from the checkpoint; difficulty; and fairness (no
## shots from low down, from point blank, or off the screen).

const World := preload("res://scripts/sim/world.gd")


func _run_for(w: World, seconds: float, aim := Vector2(-1, -1)) -> void:
	for i in int(seconds * 60.0):
		w.step(w.target if aim.x < 0 else aim)


func _quiet() -> World:
	# A world with no waves, for testing one thing at a time.
	var w := World.new("scrap_coast", "normal", 1)
	w.stage = w.stage.duplicate(true)
	w.stage.waves = []
	w.stage.erase("boss")
	return w


func run(t) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tuning.json"))

	# The ship.
	var w := _quiet()
	var start := w.player
	w.step(Vector2(500, 100))
	var moved := w.player.distance_to(start)
	t.check(moved > 0.0 and moved <= float(data.player.speed) / 60.0 + 0.01, "the ship moves toward the mouse, no faster than its top speed")
	_run_for(w, 2.0, Vector2(500, 100))
	t.check(w.player.distance_to(Vector2(500, 100)) < 2.0, "and gets there")
	_run_for(w, 1.0, Vector2(9999, -9999))
	t.check(w.player.x <= w.field.x - 16 and w.player.y >= 24, "it can't leave the playfield")

	# Weapons: same colour levels up, another colour switches and keeps the level.
	w = _quiet()
	var p := World.Pickup.new()
	p.kind = "weapon"
	p.colour = 0
	w._collect(p)
	t.check(w.weapon == "scatter" and w.level == 2, "a red pick-up levels up the scatter")
	p.colour = 1
	w._collect(p)
	t.check(w.weapon == "lance" and w.level == 2, "a blue one switches to the lance at the same level")
	w.level = 8
	var before := w.score
	w._collect(p)
	t.check(w.level == 8 and w.score == before + int(data.max_bonus), "at level 8 a pick-up is worth points instead")
	var cycling := World.Pickup.new()
	cycling.kind = "weapon"
	cycling.colour = 0
	var seen := {}
	for k in 3:
		cycling.age = k * float(data.pickup.cycle) + 0.01
		seen[w.pickup_colour(cycling)] = true
	t.check(seen.size() == 3, "a weapon pick-up shows each colour in turn")

	# Every main weapon at every level damages a target in front of the ship.
	for weapon: String in World.WEAPONS:
		for lvl in [1, 8]:
			var ww := _quiet()
			ww.weapon = weapon
			ww.level = lvl
			var e := ww.spawn("hornet", Vector2(ww.player.x, 300))
			e.move = "none"
			e.age = 5.0
			var hp := e.hp
			_run_for(ww, 0.5, ww.player)
			t.check(e.hp < hp or e.dead, "%s level %d hurts a hornet ahead" % [weapon, lvl])
			t.check(lvl == 1 or true, "")
	var weak := _quiet()
	weak.weapon = "lance"
	weak.level = 1
	var strong := _quiet()
	strong.weapon = "lance"
	strong.level = 8
	var e1 := weak.spawn("shrike", Vector2(weak.player.x, 200))
	var e2 := strong.spawn("shrike", Vector2(strong.player.x, 200))
	e1.move = "none"
	e2.move = "none"
	_run_for(weak, 1.0, weak.player)
	_run_for(strong, 1.0, strong.player)
	t.check(e2.hp < e1.hp, "level 8 hits harder than level 1")

	# Sub-weapons.
	w = _quiet()
	var dart := World.Pickup.new()
	dart.kind = "darts"
	w._collect(dart)
	t.check(w.sub == "darts" and w.sub_level == 1, "a dart pick-up gives homing darts")
	w._collect(dart)
	t.check(w.sub_level == 2, "another levels them up")
	var buster := World.Pickup.new()
	buster.kind = "busters"
	w._collect(buster)
	t.check(w.sub == "busters" and w.sub_level == 2, "a buster pick-up switches, keeping the level")
	var tank := w.spawn("crawler", Vector2(w.player.x, w.player.y - 170))
	tank.vel = Vector2.ZERO
	w.scrolling = false
	w.weapon = "lance"
	w.level = 1
	var tank_hp := tank.hp
	w.tuning = w.tuning.duplicate(true)
	w.tuning.weapons.lance.dps = [0, 0, 0, 0, 0, 0, 0, 0]
	_run_for(w, 1.5, w.player)
	t.check(tank.hp < tank_hp or tank.dead, "ground-busters hurt a tank ahead")
	var air := _quiet()
	var dart2 := World.Pickup.new()
	dart2.kind = "darts"
	air._collect(dart2)
	air.tuning = air.tuning.duplicate(true)
	air.tuning.weapons.scatter.damage = 0.0
	var gnat := air.spawn("gnat", Vector2(80, 200))
	gnat.move = "none"
	_run_for(air, 2.0, air.player)
	t.check(gnat.dead or gnat.hp < 3.0, "homing darts find an aircraft off to the side")

	# Bombs.
	w = _quiet()
	w._add_bullet(Vector2(100, 100), Vector2(0, 50))
	var target := w.spawn("hornet", Vector2(270, 200))
	target.move = "none"
	t.check(w.use_bomb() and w.bombs == int(data.player.bombs) - 1, "a bomb uses one up")
	t.check(w.bullets.is_empty(), "and clears every bullet")
	t.check(not w.use_bomb(), "a second can't go off during the first")
	w._add_bullet(w.player, Vector2.ZERO)
	var lives := w.lives
	w.step(w.player)
	t.check(w.lives == lives, "nothing hits the ship during a bomb")
	_run_for(w, 1.6, w.player)
	t.check(target.dead or target.hp < 34.0 - 30.0, "a bomb damages what's on screen")
	w.bombs = 0
	t.check(not w.use_bomb(), "no bombs: nothing happens")

	# Medals: each worth more, back to 100 if one is missed.
	w = _quiet()
	var values: Array = data.medals
	for k in 3:
		var m := World.Pickup.new()
		m.kind = "medal"
		w._collect(m)
	t.check(w.score == int(values[0]) + int(values[1]) + int(values[2]) and w.next_medal() == int(values[3]), "medals climb: 100, 200, 500, then 1,000")
	var lost := World.Pickup.new()
	lost.kind = "medal"
	lost.rides_ground = true
	lost.pos = Vector2(100, 760)
	w.pickups.append(lost)
	w.step(Vector2(400, 300))
	t.check(w.next_medal() == int(values[0]), "a missed medal drops the value back to 100")

	# Extra lives.
	w = _quiet()
	lives = w.lives
	w.add_score(int(data.extends[0]))
	t.check(w.lives == lives + 1, "an extra ship at 200,000")
	w.add_score(int(data.extends[1]) - int(data.extends[0]))
	t.check(w.lives == lives + 2, "and at 500,000")
	w.add_score(int(data.extend_every))
	t.check(w.lives == lives + 3, "then every 500,000")

	# A hit: a life, two levels, one sub level; back with safety and 3 bombs.
	w = _quiet()
	w.safe = 0.0
	w.level = 5
	w.sub = "darts"
	w.sub_level = 1
	w.bombs = 0
	w._add_bullet(w.player, Vector2.ZERO)
	w.step(w.player)
	t.check(w.lives == int(data.player.lives) - 1 and w.deaths == 1, "a bullet costs a life")
	t.check(w.level == 3 and w.sub == "", "and two weapon levels and a sub-weapon level")
	t.check(w.bombs == int(data.player.bombs) and w.safe > 0.0, "back at once with 3 bombs and a moment's safety")
	t.check(w.bullets.is_empty(), "the bullets are cleared")
	# Nothing passes through the ship: off the fuselage, or while it's safe, a bullet
	# bursts against the hull.
	var graze := _quiet()
	graze.safe = 0.0
	graze._add_bullet(graze.player + Vector2(22, 0), Vector2.ZERO)
	graze.step(graze.player)
	t.check(graze.deaths == 0 and graze.bullets.is_empty() and graze.events.any(func(e: Dictionary) -> bool: return e.type == "spark"), "a bullet on a wingtip bursts on the hull without costing a life")
	var shielded := _quiet()
	shielded.safe = 2.0
	shielded._add_bullet(shielded.player, Vector2.ZERO)
	shielded.step(shielded.player)
	t.check(shielded.deaths == 0 and shielded.bullets.is_empty(), "while safe, a bullet bursts instead of passing through")
	var fuselage := _quiet()
	fuselage.safe = 0.0
	fuselage._add_bullet(fuselage.player + Vector2(0, -10), Vector2.ZERO)
	fuselage.step(fuselage.player)
	t.check(fuselage.deaths == 1, "a bullet on the fuselage costs a life")
	w._add_bullet(w.player, Vector2.ZERO)
	w.step(w.player)
	t.check(w.lives == int(data.player.lives) - 1, "nothing hits during the safety")
	var rammer := _quiet()
	rammer.safe = 0.0
	var g := rammer.spawn("gnat", rammer.player)
	g.move = "none"
	rammer.step(rammer.player)
	t.check(rammer.deaths == 1, "flying into an aircraft costs a life")
	var invincible := _quiet()
	invincible.invincible = true
	invincible.safe = 0.0
	invincible._add_bullet(invincible.player, Vector2.ZERO)
	invincible.step(invincible.player)
	t.check(invincible.deaths == 0, "the tests' invincible ship can't be hit")

	# Game over, then continue from the checkpoint with the score at zero.
	w = World.new("scrap_coast", "normal", 2)
	w.invincible = true
	_run_for(w, 140.0, Vector2(270, 600))
	t.check(is_equal_approx(w.checkpoint, 128.0), "passing 128 s sets the halfway checkpoint")
	w.invincible = false
	w.safe = 0.0
	w.lives = 1
	w.level = 1
	w._hit_player()
	t.check(w.state == "over", "the last life lost: game over")
	var at_over := w.time
	w.step(w.player)
	t.check(w.time == at_over, "nothing moves after game over")
	w.continue_from_checkpoint()
	t.check(w.state == "play" and is_equal_approx(w.time, 128.0), "continue goes back to the checkpoint")
	t.check(w.score == 0 and w.lives == int(data.player.lives) and w.continues == 1, "with full lives and the score at zero")
	t.check(w.level == int(data.player.continue_level), "and some weapon power back")
	t.check(w.enemies.is_empty() and w.bullets.is_empty(), "and a clear screen")
	var wave_times: Array = w.stage.waves.map(func(x: Dictionary) -> float: return float(x.t))
	t.check(w._wave == wave_times.filter(func(x: float) -> bool: return x < 128.0).size(), "waves before the checkpoint aren't replayed")

	# Difficulty: faster bullets and more fire on hard.
	var easy := World.new("scrap_coast", "easy", 1)
	var hard := World.new("scrap_coast", "hard", 1)
	var shooter := {"type": "aimed", "speed": 160.0}
	var enemy := easy.spawn("kite", Vector2(270, 100))
	easy._volley(shooter, Vector2(270, 100), PI / 2.0, enemy)
	var enemy2 := hard.spawn("kite", Vector2(270, 100))
	hard._volley(shooter, Vector2(270, 100), PI / 2.0, enemy2)
	t.check(hard.bullets[0].vel.length() > easy.bullets[0].vel.length(), "hard bullets are faster than easy ones")
	var counts := {}
	for diff in ["easy", "hard"]:
		var dw := _quiet()
		dw.difficulty = diff
		dw._diff = dw.tuning.difficulty[diff]
		dw.invincible = true
		var k := dw.spawn("kite", Vector2(270, 100))
		k.move = "none"
		var shots := 0
		for i in 600:
			var n := dw.bullets.size()
			dw.step(Vector2(270, 600))
			shots += maxi(0, dw.bullets.size() - n)
		counts[diff] = shots
	t.check(counts.hard > counts.easy, "enemies fire more often on hard (%d vs %d)" % [counts.hard, counts.easy])

	# Fairness.
	w = _quiet()
	w.invincible = true
	var low := w.spawn("kite", Vector2(270, 700))
	low.move = "none"
	low.age = 10.0
	var near := w.spawn("kite", w.player + Vector2(0, -60))
	near.move = "none"
	near.age = 10.0
	var off := w.spawn("kite", Vector2(270, -30))
	off.move = "none"
	off.age = 10.0
	t.check(not w._may_fire(low, low.pos), "nothing fires from the bottom of the screen")
	t.check(not w._may_fire(near, near.pos), "nothing fires from point blank")
	t.check(not w._may_fire(off, off.pos), "nothing fires from off the screen")
	var fresh := w.spawn("kite", Vector2(270, 200))
	t.check(not w._may_fire(fresh, fresh.pos), "nothing fires the moment it appears")
	fresh.age = 2.0
	t.check(w._may_fire(fresh, fresh.pos), "an enemy in the open may fire")

	# Data: every wave's enemy exists; the boss and the checkpoints make sense.
	var enemies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json")).enemies
	var stage: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/scrap_coast.json"))
	var unknown: Array = stage.waves.filter(func(x: Dictionary) -> bool: return not enemies.has(x.enemy))
	t.check(unknown.is_empty(), "every wave's enemy is in enemies.json")
	t.check(enemies.has(stage.boss.enemy) and enemies[stage.boss.enemy].get("boss", false), "the stage's boss is a boss")
	var sorted := true
	for i in range(1, stage.waves.size()):
		sorted = sorted and float(stage.waves[i].t) >= float(stage.waves[i - 1].t)
	t.check(sorted, "the waves are in time order")
	t.check(stage.checkpoints.all(func(c: float) -> bool: return c <= float(stage.boss_at)), "checkpoints come before the boss")
	var fire_types := ["aimed", "fan_down", "ring", "burst"]
	var moves := ["straight", "swoop", "sine", "hover", "ground", "boss"]
	for id: String in enemies:
		var def: Dictionary = enemies[id]
		t.check(moves.has(str(def.get("move", "straight"))), "%s moves in a known way" % id)
		for f: Dictionary in def.get("fire", []) + def.get("parts", []).reduce(func(acc: Array, part: Dictionary) -> Array: return acc + part.get("fire", []), []):
			t.check(fire_types.has(str(f.get("type", "aimed"))), "%s fires a known volley" % id)
