extends RefCounted
## One haul, simulated at a fixed 60 ticks a second with no graphics.
## The view reads vehicles, projectiles, mines and events; the mouse gives orders.

const Brains := preload("res://sim/brains.gd")
const Defs := preload("res://sim/defs.gd")
const Driver := preload("res://sim/driver.gd")
const Haul := preload("res://sim/haul.gd")
const Road := preload("res://sim/road.gd")
const Vehicle := preload("res://sim/vehicle.gd")

const DT := 1.0 / 60.0
const GRIP := 7.0           # how fast sideways slide dies away
const LAT_MAX := 26.0       # sideways acceleration cap: limits turning at speed
const OFFROAD := 0.72       # top-speed factor off the tarmac
const BURN_DPS := 2.5

class Projectile:
	extends RefCounted
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var dmg := 0.0
	var splash := 0.0
	var owner := -1
	var team := 0
	var life := 1.0
	var kind := "bullet"
	var id := 0

class Mine:
	extends RefCounted
	var id := 0
	var pos := Vector2.ZERO
	var owner := -1
	var team := 0
	var armed_at := 0.0
	var dies_at := 0.0
	var dmg := 0.0
	var splash := 0.0

class Crate:
	extends RefCounted
	var id := 0
	var pos := Vector2.ZERO
	var kind := "ammo"      # ammo, armor, repair
	var s := 0.0            # distance along the road
	var dies_at := 0.0

const CRATE_KINDS: Array[String] = ["armor", "armor", "ammo", "ammo", "repair"]
const CRATE_CHANCE := 0.3
const CRATE_REACH := 2.8

var time := 0.0
var crates: Array = []
var pickups := 0
var rng := RandomNumberGenerator.new()
var haul: Haul
var road: Road
var vehicles: Array = []
var by_id := {}
var next_id := 1
var projectiles: Array = []
var mines: Array = []
var events: Array = []
var anchor_x := 0.0       # the convoy's distance along the road (an s; see Road)
var convoy_speed := Defs.CONVOY_SPEED
var player: Vehicle
var trucks: Array = []
var order := {"kind": "station", "offset": Vector2(-6.0, -6.0)}
var finished := false
var result := ""
var end_at := -1.0
var kills := 0
var bounty := 0
var wave_i := 0
var next_trickle := 7.0
var chain := 0            # raiders wrecked in quick succession
var chain_at := -10.0
var best_chain := 0
const CHAIN_WINDOW := 2.5
const MAX_RAIDERS := 26


func _init(h: Haul, p: Vehicle, seed_: int = 1) -> void:
	haul = h
	road = h.road if h.road != null else Road.straight(h.length)
	rng.seed = seed_
	for i in h.trucks:
		var t := _make_rig(i)
		_place(t, anchor_x - float(i) * Defs.TRUCK_GAP, Defs.TRUCK_LANE_Y, 0.0, convoy_speed)
		add(t)
		trucks.append(t)
	player = p
	player.team = Defs.TEAM_PLAYER
	_place(player, anchor_x - 6.0, -6.0, 0.0, convoy_speed)
	add(player)


## Put a vehicle on the road at (s, d), heading h off the road's line, at a speed.
func _place(v: Vehicle, s: float, d: float, h: float, speed: float) -> void:
	v.pos = road.to_world(s, d)
	v.rs = s
	v.rd = d
	v.h = wrapf(road.angle(s) + h, -PI, PI)
	v.vel = Vector2.from_angle(v.h) * speed


## A point in the convoy's frame: `ahead` metres along the road from the anchor, `across` to the right.
func at(ahead: float, across: float) -> Vector2:
	return road.to_world(anchor_x + ahead, across)


## A world point moved by an offset in the road's frame (x along the road, y across).
func shift(p: Vector2, ahead: float, across := 0.0) -> Vector2:
	var s := road.to_road(p, anchor_x).x
	return p + road.rel(s, Vector2(ahead, across))


## The convoy's velocity at s.
func convoy_v(s: float) -> Vector2:
	return road.tangent(s) * convoy_speed


## A velocity to match, but never slower than `floor` down the road at s.
func floor_v(vel: Vector2, s: float, floor_: float) -> Vector2:
	var t := road.tangent(s)
	var along := vel.dot(t)
	return vel + t * (floor_ - along) if along < floor_ else vel


func add(v: Vehicle) -> void:
	v.id = next_id
	next_id += 1
	vehicles.append(v)
	by_id[v.id] = v


func emit(e: Dictionary) -> void:
	events.append(e)


func take_events() -> Array:
	var e := events
	events = []
	return e


func get_v(id: int) -> Vehicle:
	return by_id.get(id)


func raiders() -> Array:
	var out: Array = []
	for v: Vehicle in vehicles:
		if v.team == Defs.TEAM_RAIDER and not v.dead:
			out.append(v)
	return out


func trucks_alive() -> int:
	var n := 0
	for t: Vehicle in trucks:
		if not t.dead:
			n += 1
	return n


func progress() -> float:
	return clampf(anchor_x / haul.length, 0.0, 1.0)


# ---------------------------------------------------------------- orders

## Hold a spot relative to the convoy. The spot moves along with it.
func set_station(world: Vector2) -> void:
	var rc := road.to_road(world, anchor_x)
	var off := Vector2(rc.x - anchor_x, rc.y)
	off.x = clampf(off.x, -70.0, 60.0)
	off.y = clampf(off.y, -Defs.LIMIT_Y + 2.0, Defs.LIMIT_Y - 2.0)
	order = {"kind": "station", "offset": off}


## Sit on a raider's tail so the front guns bear on its back.
func tail(id: int) -> void:
	var v := get_v(id)
	if v != null and not v.dead and v.team == Defs.TEAM_RAIDER:
		order = {"kind": "tail", "id": id}


func station_point() -> Vector2:
	if order["kind"] == "station":
		return at(order["offset"].x, order["offset"].y)
	var v := get_v(order["id"])
	if v == null:
		return player.pos
	return _tail_point(v)


func _tail_point(v: Vehicle) -> Vector2:
	return v.pos - road.tangent(v.rs) * (v.length * 0.5 + player.length * 0.5 + 5.0)


# ---------------------------------------------------------------- building vehicles

func _make_rig(i: int) -> Vehicle:
	var d := Defs.RIG
	var v := Vehicle.new()
	v.team = Defs.TEAM_CONVOY
	v.kind = "rig"
	v.model = "rig"
	v.name = "%s %d" % [d["name"], i + 1]
	v.mass = d["mass"]
	v.top = d["top"]
	v.accel = d["accel"]
	v.turn = d["turn"]
	v.grip = d["grip"]
	v.length = d["length"]
	v.width = d["width"]
	v.structure_max = d["structure"]
	v.structure = v.structure_max
	for s in 4:
		v.armor_max[s] = float(d["armor"][s])
		v.armor[s] = v.armor_max[s]
	v.slot_index = i
	v.paint = [Color(0.86, 0.62, 0.18), Color(0.25, 0.47, 0.62), Color(0.62, 0.22, 0.18)][i % 3]
	return v


func spawn_raider(kind: String, from: String, side: int, i: int) -> Vehicle:
	var d: Dictionary = Defs.RAIDERS[kind]
	var sc := haul.scale
	var v := Vehicle.new()
	v.team = Defs.TEAM_RAIDER
	v.kind = kind
	v.model = d["model"]
	v.name = d["name"]
	v.mass = d["mass"]
	v.top = d["top"]
	v.accel = d["accel"]
	v.turn = d["turn"]
	v.grip = d["grip"]
	v.length = d["length"]
	v.width = d["width"]
	v.ram = d.get("ram", 1.0)
	v.structure_max = float(d["structure"]) * sc
	v.structure = v.structure_max
	for s in 4:
		v.armor_max[s] = float(d["armor"][s]) * sc
		v.armor[s] = v.armor_max[s]
	v.bounty = int(round(float(d["bounty"]) * (1.0 + (sc - 1.0) * 0.6) / 10.0) * 10)
	var slot_count := [0, 0, 0, 0]
	for m in d["mounts"]:
		var ms: int = m[1]
		if kind == "buzzard":
			ms = Defs.RIGHT if side < 0 else Defs.LEFT
		var wd: Dictionary = Defs.weapon(m[0])
		var mt := Vehicle.Mount.new(m[0], ms, slot_count[ms], wd["ammo"], wd["ammo"])
		slot_count[ms] += 1
		mt.cool = rng.randf_range(0.3, 1.5)
		v.mounts.append(mt)
	v.paint = Color.from_hsv(rng.randf_range(0.0, 0.11), rng.randf_range(0.35, 0.7), rng.randf_range(0.35, 0.6))
	v.brain = Brains.make(d["brain"], rng)
	match from:
		"behind":
			# A pack roaring up the road, spread across all four lanes.
			_place(v, anchor_x - 85.0 - float(i) * 5.0 - rng.randf() * 10.0,
				rng.randf_range(-9.0, 9.0), 0.0, convoy_speed + 10.0)
		"desert":
			# Pouring off the dunes at the edge of the screen.
			_place(v, anchor_x + rng.randf_range(-45.0, 35.0) - float(i) * 3.0,
				float(side) * (Defs.LIMIT_Y - 1.0), float(side) * -0.6, convoy_speed + 4.0)
		_:
			# Pulling out of side tracks ahead; the convoy runs into them.
			_place(v, anchor_x + 110.0 + float(i) * 7.0 + rng.randf() * 10.0,
				float(side) * (Defs.SHOULDER + rng.randf() * 6.0), float(side) * -0.35, 6.0)
	add(v)
	return v


func pick_target(v: Vehicle, aggro: float) -> int:
	if player != null and not player.dead and rng.randf() < aggro:
		return player.id
	var best := -1
	var bd := INF
	for t: Vehicle in trucks:
		if t.dead:
			continue
		var d := v.pos.distance_squared_to(t.pos)
		if d < bd:
			bd = d
			best = t.id
	if best == -1 and player != null and not player.dead:
		best = player.id
	return best


func hostile(a: Vehicle, b: Vehicle) -> bool:
	return (a.team == Defs.TEAM_RAIDER) != (b.team == Defs.TEAM_RAIDER)


# ---------------------------------------------------------------- the tick

func step() -> void:
	if finished:
		return
	time += DT
	anchor_x += convoy_speed * DT
	_waves()
	_orders()
	for v: Vehicle in vehicles:
		_drive(v, DT)
	_collide()
	for v: Vehicle in vehicles:
		if not v.dead and v.awake:
			_fire(v, DT)
	_move_projectiles()
	_tick_mines()
	_tick_crates()
	_burn()
	_cleanup()
	_check_end()


func _waves() -> void:
	_trickle()
	while wave_i < haul.waves.size() and anchor_x >= float(haul.waves[wave_i]["at"]):
		var w: Dictionary = haul.waves[wave_i]
		var i := 0
		var from := "behind"
		var ids: Array = []
		for s in w["spawns"]:
			from = s["from"]
			if raiders().size() >= MAX_RAIDERS:
				break
			var v := spawn_raider(s["kind"], s["from"], s["side"], i)
			ids.append(v.id)
			i += 1
		var kinds: Array = []
		for s in w["spawns"]:
			kinds.append(s["kind"])
		emit({"t": "wave", "from": from, "n": i, "ids": ids, "kinds": kinds, "boss": haul.boss and wave_i == haul.waves.size() - 1})
		wave_i += 1


## Between surges, keep a pack on the convoy: top it up to the haul's cap.
func _trickle() -> void:
	if time < next_trickle:
		return
	next_trickle = time + haul.trickle_every * rng.randf_range(0.7, 1.3)
	if anchor_x > haul.length - 150.0 or raiders().size() >= haul.cap:
		return
	var pool: Array[String] = ["scrapper", "scrapper", "hothead"]
	if haul.index >= 3:
		pool.append("buzzard")
	if haul.index >= 4:
		pool.append("hothead")
		pool.append("lobber")
	var from := "desert" if rng.randf() < 0.5 else "behind"
	var side := -1 if rng.randf() < 0.5 else 1
	var n := 1 if rng.randf() < 0.55 else 2
	for i in n:
		spawn_raider(pool[rng.randi_range(0, pool.size() - 1)], from, side, i)


func _orders() -> void:
	for t: Vehicle in trucks:
		if t.dead:
			continue
		var back := -float(t.slot_index) * Defs.TRUCK_GAP
		Driver.pursue(t, at(back, Defs.TRUCK_LANE_Y), convoy_v(anchor_x + back), 0.5)
	if player.dead:
		return
	if order["kind"] == "tail":
		var tv := get_v(order["id"])
		if tv == null or tv.dead:
			set_station(player.pos)
		else:
			Driver.pursue(player, _tail_point(tv), floor_v(tv.vel, tv.rs, convoy_speed * 0.6), 1.0)
			return
	var off: Vector2 = order["offset"]
	Driver.pursue(player, at(off.x, off.y), convoy_v(anchor_x + off.x), 0.9)


func _drive(v: Vehicle, dt: float) -> void:
	if v.dead:
		v.vel = v.vel.move_toward(Vector2.ZERO, 8.0 * dt)
		v.pos += v.vel * dt
		_locate(v)
		return
	if v.team == Defs.TEAM_RAIDER:
		if not v.awake:
			v.want_speed = 0.0
			v.want_heading = v.h
			if anchor_x > v.rs - 45.0:
				v.awake = true
				emit({"t": "wake", "id": v.id})
		elif v.brain != null:
			v.brain.tick(self, v, dt)
	var vf := v.vel.dot(v.fwd())
	var max_w := v.turn * clampf(absf(vf) / 4.0, 0.35, 1.0)
	if absf(vf) > 1.0:
		max_w = minf(max_w, LAT_MAX / absf(vf))
	var dh := clampf(wrapf(v.want_heading - v.h, -PI, PI), -max_w * dt, max_w * dt)
	v.h = wrapf(v.h + dh, -PI, PI)
	var f := v.fwd()
	var r := v.right()
	vf = v.vel.dot(f)
	var vl := v.vel.dot(r)
	var off := absf(v.rd) > Defs.SHOULDER
	var top := v.top * v.boost * (OFFROAD if off else 1.0)
	var ts := clampf(v.want_speed, -Driver.REVERSE_TOP, top)
	var rate := v.accel * (1.3 if v.boost > 1.0 else 1.0)
	var speeding_up := (ts > vf and vf >= 0.0) or (ts < vf and vf <= 0.0)
	if not speeding_up:
		rate *= 1.8
	vf = move_toward(vf, ts, rate * dt)
	vl *= exp(-GRIP * v.grip * (0.6 if off else 1.0) * dt)
	v.vel = f * vf + r * vl
	v.pos += v.vel * dt
	_locate(v)
	if absf(v.rd) > Defs.LIMIT_Y:
		# The dunes past the edge turn you back.
		v.rd = signf(v.rd) * Defs.LIMIT_Y
		v.pos = road.to_world(v.rs, v.rd)
		var n := road.normal(v.rs)
		v.vel -= n * v.vel.dot(n) * 1.3


func _locate(v: Vehicle) -> void:
	var rc := road.to_road(v.pos, v.rs)
	v.rs = rc.x
	v.rd = rc.y


func _collide() -> void:
	var n := vehicles.size()
	for i in n:
		var a: Vehicle = vehicles[i]
		for j in range(i + 1, n):
			var b: Vehicle = vehicles[j]
			var reach := (a.length + b.length) * 0.5 + 0.5
			if absf(a.pos.x - b.pos.x) > reach or absf(a.pos.y - b.pos.y) > reach:
				continue
			var best := 0.0
			var ca := Vector2.ZERO
			var nrm := Vector2.ZERO
			var ra := a.radius()
			var rb := b.radius()
			for pa in a.circles():
				for pb in b.circles():
					var d: Vector2 = pb - pa
					var dist := d.length()
					var ov := ra + rb - dist
					if ov > best:
						best = ov
						ca = pa
						nrm = d / dist if dist > 0.001 else Vector2.RIGHT
			if best <= 0.0:
				continue
			var wa := 1.0 / a.mass
			var wb := 1.0 / b.mass
			a.pos -= nrm * best * wa / (wa + wb)
			b.pos += nrm * best * wb / (wa + wb)
			var rel := (b.vel - a.vel).dot(nrm)
			if rel >= 0.0:
				continue
			var jimp := -(1.0 + 0.25) * rel / (wa + wb)
			a.vel -= nrm * jimp * wa
			b.vel += nrm * jimp * wb
			var closing := -rel
			# A bomb bike touching anything it hates goes off.
			if _bomb_contact(a, b) or _bomb_contact(b, a):
				continue
			if a.brain != null:
				a.brain.crashed = true
			if b.brain != null:
				b.brain.crashed = true
			if closing < 6.0 or (a.dead and b.dead):
				continue
			var friendly := not a.dead and not b.dead and not hostile(a, b)
			var contact := ca + nrm * ra
			var sa := a.side_toward(contact)
			var sb := b.side_toward(contact)
			var base := (closing - 6.0) * 1.1 * 2.0
			# Mass decides who gets hurt: a car shoulders bikes aside and wrecks them.
			var da := base * maxf(b.mass / (a.mass + b.mass), 0.12) * b.ram
			var db := base * maxf(a.mass / (a.mass + b.mass), 0.12) * a.ram
			if a.ram > 1.0 and sa == Defs.FRONT:
				da *= 0.4
			if b.ram > 1.0 and sb == Defs.FRONT:
				db *= 0.4
			emit({"t": "crash", "pos": contact, "force": closing})
			if friendly:
				continue
			# Wrecks are obstacles: they hurt, but less than a car driven into you,
			# and the heavy rigs just shove them aside.
			if a.dead or b.dead:
				da *= 0.5
				db *= 0.5
				if a.team == Defs.TEAM_CONVOY or b.team == Defs.TEAM_CONVOY:
					continue
			damage(a, sa, da, b.id, "ram")
			damage(b, sb, db, a.id, "ram")


func _bomb_contact(bomb: Vehicle, other: Vehicle) -> bool:
	if bomb.dead or other.dead or not hostile(bomb, other):
		return false
	if not Defs.RAIDERS.get(bomb.kind, {}).has("bomb"):
		return false
	kill(bomb, bomb.id, false)
	return true


func _fire(v: Vehicle, dt: float) -> void:
	var pref := -1
	if v.brain != null:
		pref = v.brain.target
	elif v == player and order["kind"] == "tail":
		pref = order["id"]
	for m: Vehicle.Mount in v.mounts:
		if not m.alive or m.ammo <= 0:
			continue
		m.cool -= dt
		if m.cool > 0.0:
			continue
		var d: Dictionary = m.def()
		var origin := v.to_world(v.mount_local(m))
		var side_dir := v.h + Defs.SIDE_ANGLE[m.side]
		var arc: float = d["arc"]
		var rng_: float = d["range"]
		var locked: bool = d.get("locked", false)
		var best: Vehicle = null
		var bscore := INF
		for e: Vehicle in vehicles:
			if e.dead or not hostile(v, e) or (locked and e.id != pref):
				continue
			var to: Vector2 = e.pos - origin
			var dist := to.length() - e.radius()
			if dist > rng_:
				continue
			var ang := absf(wrapf(to.angle() - side_dir, -PI, PI))
			if ang > arc:
				continue
			var score := dist * (1.0 + ang)
			if e.id == pref:
				score *= 0.5
			if score < bscore:
				bscore = score
				best = e
		if best == null:
			m.target = -1
			continue
		if d["kind"] == "mine":
			_drop_mine(v, m, origin)
			continue
		var spd: float = d["speed"]
		var relv := best.vel - v.vel
		var aimp := best.pos
		for _k in 2:
			var tt := (aimp - origin).length() / spd
			aimp = best.pos + relv * tt
		var off := clampf(wrapf((aimp - origin).angle() - side_dir, -PI, PI), -arc, arc)
		var crude := 1.8 if v.team == Defs.TEAM_RAIDER else 1.0
		var ang2 := side_dir + off + rng.randfn(0.0, float(d["spread"]) * crude)
		m.aim = wrapf(ang2 - v.h, -PI, PI)
		m.target = best.id
		m.fired_at = time
		var p := Projectile.new()
		p.id = next_id
		next_id += 1
		p.pos = origin
		p.vel = Vector2.from_angle(ang2) * spd + v.vel
		p.dmg = float(d["dmg"]) * _dmg_mul(v)
		p.splash = d["splash"]
		p.owner = v.id
		p.team = v.team
		p.kind = d["kind"]
		p.life = rng_ / spd * 1.15
		projectiles.append(p)
		m.ammo -= 1
		m.cool = 1.0 / float(d["rate"]) * rng.randf_range(0.9, 1.1) * (1.4 if v.team == Defs.TEAM_RAIDER else 1.0)
		emit({"t": "shot", "id": v.id, "kind": p.kind, "pos": origin, "ang": ang2, "pid": p.id})


func _dmg_mul(v: Vehicle) -> float:
	if v.team != Defs.TEAM_RAIDER:
		return 1.0
	var base: float = Defs.RAIDERS[v.kind].get("dmg_mul", 0.5)
	return base * (1.0 + 0.07 * float(haul.index - 1))


func _drop_mine(v: Vehicle, m: Vehicle.Mount, origin: Vector2) -> void:
	var d: Dictionary = m.def()
	var mi := Mine.new()
	mi.id = next_id
	next_id += 1
	mi.pos = origin - v.fwd() * 0.6
	mi.owner = v.id
	mi.team = v.team
	mi.armed_at = time + 0.4
	mi.dies_at = time + 25.0
	mi.dmg = d["dmg"]
	mi.splash = d["splash"]
	mines.append(mi)
	m.ammo -= 1
	m.cool = 1.0 / float(d["rate"])
	m.fired_at = time
	emit({"t": "mine_drop", "id": v.id, "mine": mi.id, "pos": mi.pos})


func _move_projectiles() -> void:
	var keep: Array = []
	for p: Projectile in projectiles:
		var a: Vector2 = p.pos
		var step_v: Vector2 = p.vel * DT
		var b := a + step_v
		var hit: Vehicle = null
		var ht := 2.0
		for e: Vehicle in vehicles:
			if e.id == p.owner:
				continue
			if not e.dead and e.team == p.team:
				continue
			if e.team != Defs.TEAM_RAIDER and p.team != Defs.TEAM_RAIDER and not e.dead:
				continue
			var reach := e.length * 0.5 + step_v.length() + 1.0
			if absf(e.pos.x - a.x) > reach or absf(e.pos.y - a.y) > reach:
				continue
			var r := e.radius()
			for c in e.circles():
				var t := _seg_circle(a, b, c, r)
				if t >= 0.0 and t < ht:
					ht = t
					hit = e
		if hit != null:
			var hp := a + step_v * ht
			var dir: Vector2 = p.vel.normalized()
			if hit.dead:
				emit({"t": "spark", "pos": hp, "kind": p.kind})
				if p.splash > 0.0:
					explode(hp, p.dmg * 0.5, p.splash, p.owner, p.team, p.kind)
				continue
			var side := hit.side_toward(hp - dir * 3.0)
			if p.splash > 0.0:
				damage(hit, side, p.dmg * 0.6, p.owner, p.kind, hp)
				explode(hp, p.dmg * 0.4, p.splash, p.owner, p.team, p.kind)
			else:
				damage(hit, side, p.dmg, p.owner, p.kind, hp)
				if p.kind == "flame":
					hit.burn = maxf(hit.burn, 2.0)
			continue
		p.pos = b
		p.life -= DT
		if p.life <= 0.0:
			if p.kind == "rocket":
				explode(p.pos, p.dmg * 0.4, p.splash, p.owner, p.team, p.kind)
			elif p.kind == "shell":
				emit({"t": "miss", "pos": p.pos})
			continue
		keep.append(p)
	projectiles = keep


static func _seg_circle(a: Vector2, b: Vector2, c: Vector2, r: float) -> float:
	var d := b - a
	var f := a - c
	var aa := d.dot(d)
	if aa < 1e-9:
		return 0.0 if f.length() <= r else -1.0
	var bb := 2.0 * f.dot(d)
	var cc := f.dot(f) - r * r
	if cc <= 0.0:
		return 0.0
	var disc := bb * bb - 4.0 * aa * cc
	if disc < 0.0:
		return -1.0
	var t := (-bb - sqrt(disc)) / (2.0 * aa)
	return t if t >= 0.0 and t <= 1.0 else -1.0


func _tick_mines() -> void:
	var keep: Array = []
	for mi: Mine in mines:
		if time >= mi.dies_at:
			emit({"t": "mine_gone", "mine": mi.id})
			continue
		var boom: Vehicle = null
		if time >= mi.armed_at:
			for e: Vehicle in vehicles:
				if e.dead or e.team == mi.team or (e.team != Defs.TEAM_RAIDER and mi.team != Defs.TEAM_RAIDER):
					continue
				for c in e.circles():
					if c.distance_to(mi.pos) < e.radius() + 1.6:
						boom = e
						break
				if boom != null:
					break
		if boom != null:
			emit({"t": "mine_gone", "mine": mi.id})
			# Underbelly hit: straight to the structure, then the blast.
			boom.structure -= mi.dmg * 0.4
			damage(boom, boom.side_toward(mi.pos), 0.01, mi.owner, "mine")
			explode(mi.pos, mi.dmg * 0.6, mi.splash, mi.owner, mi.team, "mine")
			continue
		keep.append(mi)
	mines = keep


func drop_crate(pos: Vector2, kind := "") -> void:
	var c := Crate.new()
	c.id = next_id
	next_id += 1
	var rc := road.to_road(pos + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5)), anchor_x)
	c.s = rc.x
	c.pos = road.to_world(rc.x, clampf(rc.y, -Defs.LIMIT_Y + 2.0, Defs.LIMIT_Y - 2.0))
	c.kind = kind if kind != "" else CRATE_KINDS[rng.randi_range(0, CRATE_KINDS.size() - 1)]
	c.dies_at = time + 45.0
	crates.append(c)
	emit({"t": "crate", "id": c.id, "pos": c.pos, "kind": c.kind})


func _tick_crates() -> void:
	var keep: Array = []
	for c: Crate in crates:
		if time > c.dies_at or c.s < anchor_x - 120.0:
			emit({"t": "crate_gone", "id": c.id, "taken": false})
			continue
		if not player.dead:
			var hit := false
			for pc in player.circles():
				if pc.distance_to(c.pos) < player.radius() + CRATE_REACH * 0.5:
					hit = true
			if hit:
				_apply_crate(c)
				emit({"t": "crate_gone", "id": c.id, "taken": true, "kind": c.kind, "pos": c.pos})
				continue
		keep.append(c)
	crates = keep


func _apply_crate(c: Crate) -> void:
	pickups += 1
	var p := player
	match c.kind:
		"armor":
			for s in 4:
				p.armor[s] = minf(float(p.armor_max[s]), float(p.armor[s]) + maxf(6.0, float(p.armor_max[s]) * 0.35))
		"ammo":
			for m: Vehicle.Mount in p.mounts:
				if m.alive:
					m.ammo = mini(m.ammo_max, m.ammo + maxi(2, int(ceil(float(m.ammo_max) * 0.35))))
		_:
			p.structure = minf(p.structure_max, p.structure + maxf(12.0, p.structure_max * 0.22))
			p.burn = 0.0


func _burn() -> void:
	for v: Vehicle in vehicles:
		if v.burn > 0.0 and not v.dead:
			v.burn -= DT
			v.structure -= BURN_DPS * DT
			if v.structure <= 0.0:
				kill(v, v.last_hit_by)


func _cleanup() -> void:
	var keep: Array = []
	for v: Vehicle in vehicles:
		var gone := false
		if v.team == Defs.TEAM_RAIDER:
			if v.dead and v.rs < anchor_x - 140.0:
				gone = true
			elif not v.dead and v.rs < anchor_x - 170.0:
				gone = true
		if gone:
			by_id.erase(v.id)
			emit({"t": "removed", "id": v.id})
		else:
			keep.append(v)
	vehicles = keep


func _check_end() -> void:
	if end_at < 0.0 and anchor_x >= haul.length:
		result = "delivered"
		finished = true
		emit({"t": "end", "result": result})
		return
	if end_at >= 0.0 and time >= end_at:
		finished = true
		emit({"t": "end", "result": result})


# ---------------------------------------------------------------- damage

func damage(v: Vehicle, side: int, amount: float, src: int, kind: String, at := Vector2.INF) -> void:
	if v.dead or amount <= 0.0:
		return
	v.hurt_at = time
	v.last_hit_by = src
	var had: float = v.armor[side]
	var rem := amount
	var broke := false
	if had > 0.0:
		var take := minf(had, rem)
		v.armor[side] = had - take
		rem -= take
		if v.armor[side] <= 0.001:
			v.armor[side] = 0.0
			broke = true
	var lost := -1
	if rem > 0.0:
		v.structure -= rem
		var p := clampf(rem * 0.05, 0.04, 0.45)
		if rng.randf() < p:
			var cands: Array = []
			for i in v.mounts.size():
				if v.mounts[i].side == side and v.mounts[i].alive:
					cands.append(i)
			if cands.size() > 0:
				lost = cands[rng.randi_range(0, cands.size() - 1)]
				v.mounts[lost].alive = false
	var pos := at if at != Vector2.INF else v.pos
	var by := ""
	var sv: Vehicle = by_id.get(src)
	if sv != null:
		by = sv.kind
	emit({"t": "hit", "id": v.id, "side": side, "dmg": amount, "pierced": rem, "kind": kind, "pos": pos, "src": src, "by": by})
	if broke:
		emit({"t": "armor_gone", "id": v.id, "side": side})
	if lost >= 0:
		emit({"t": "weapon_lost", "id": v.id, "mount": lost})
	if v.brain != null:
		v.brain.on_hurt(self, v, src)
	if v.structure <= 0.0:
		kill(v, src)


func explode(pos: Vector2, dmg: float, radius: float, owner: int, team: int, kind: String) -> void:
	emit({"t": "boom", "pos": pos, "radius": radius, "kind": kind})
	for e: Vehicle in vehicles.duplicate():
		if e.dead:
			continue
		if team >= 0 and (e.team == team or (e.team != Defs.TEAM_RAIDER and team != Defs.TEAM_RAIDER)):
			continue
		var best := INF
		for c in e.circles():
			best = minf(best, c.distance_to(pos))
		var reach := radius + e.radius()
		if best >= reach:
			continue
		var f := 1.0 - clampf(best / reach, 0.0, 1.0) * 0.6
		var push := (e.pos - pos).normalized()
		e.vel += push * dmg * f * 60.0 / e.mass
		damage(e, e.side_toward(pos), dmg * f, owner, kind)


func kill(v: Vehicle, src: int, paid := true) -> void:
	if v.dead:
		return
	v.dead = true
	v.died_at = time
	v.structure = 0.0
	v.burn = 0.0
	v.telegraph = 0.0
	emit({"t": "wreck", "id": v.id, "pos": v.pos})
	if v.team == Defs.TEAM_RAIDER and paid:
		kills += 1
		chain = chain + 1 if time - chain_at <= CHAIN_WINDOW else 1
		chain_at = time
		best_chain = maxi(best_chain, chain)
		# Quick kills pay more: +20% per raider in the chain, up to triple.
		var amt := int(round(float(v.bounty) * minf(3.0, 1.0 + 0.2 * float(chain - 1)) / 5.0) * 5)
		bounty += amt
		emit({"t": "bounty", "id": v.id, "amount": amt, "pos": v.pos, "chain": chain})
		if Defs.RAIDERS[v.kind].get("elite", false):
			drop_crate(v.pos, "repair")
			drop_crate(v.pos, "ammo")
			drop_crate(v.pos, "armor")
		elif rng.randf() < CRATE_CHANCE:
			drop_crate(v.pos)
	elif v == player:
		if end_at < 0.0:
			result = "wrecked"
			end_at = time + 2.5
	elif v.team == Defs.TEAM_CONVOY:
		emit({"t": "truck_lost", "id": v.id})
		if trucks_alive() == 0 and end_at < 0.0:
			result = "convoy_lost"
			end_at = time + 2.5
	var rd: Dictionary = Defs.RAIDERS.get(v.kind, {})
	if rd.has("bomb"):
		# Bomb bikes go up big and take anything near with them, raiders included.
		# Shot before it reaches anyone, the charge only half goes off.
		var sc := 0.6 if paid else 1.0 + 0.04 * float(haul.index - 1)
		explode(v.pos, float(rd["bomb"]) * sc, float(rd["bomb_r"]), src, -1, "bomb")
	else:
		# An ordinary wreck's blast only hurts raiders: kills in a pack set off more kills.
		var t := Defs.TEAM_PLAYER if v.team == Defs.TEAM_RAIDER else -1
		explode(v.pos, 2.5 + v.mass / 900.0, 2.5 + v.length * 0.2, src, t, "wreck")
