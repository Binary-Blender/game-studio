extends Node3D
## The buildings, piece by piece. While they stand, the pieces are drawn in batches and cost next
## to nothing. A piece that loses its footing becomes a real falling body, and where it comes to
## rest it stays, half buried in the rubble it adds, until a bucket or a track gets to it.

const Building := preload("res://sim/building.gd")
const Look := preload("res://game/look.gd")

const MOST := 110                # bodies in the air at once; past that the oldest are settled
const GRID := 1.0                # metres between the height samples the bodies land on

signal landed(at: Vector3, size: float, speed: float)

var site
var _multi: Array = []           # for each building: {mesh index: MultiMesh}
var _place: Array = []           # for each building: per piece [MultiMesh, slot]
var _solid: Array = []           # for each building: per piece StaticBody3D or null
var _bodies: Array = []          # {b, i, body, t, still}
var _rest: Array = []            # {b, i, at: Transform3D, up: height over the ground}
var _look := 0
## Chimneys on their way over: {b, body, items: [[piece, place in the body], ...], t}
var _stacks: Array = []
var _going := {}                 # building -> the pieces of its chimney just let go
var _w := 44                     # the floor under it all: samples each way
var _h := 36
var _data := PackedFloat32Array()
var _row := 0
var _floor: HeightMapShape3D
var _floor_body: StaticBody3D
var _corner := Vector2.ZERO
var _lit := -1
var _views: Array = []


func setup(site_) -> void:
	site = site_
	site.physical = true
	for bi in site.buildings.size():
		var b: Building = site.buildings[bi]
		var meshes := Look.parts(b.model)
		var by := {}
		for i in b.pieces.size():
			var m := int(b.pieces[i].m)
			if not by.has(m):
				by[m] = []
			by[m].append(i)
		var place: Array = []
		place.resize(b.pieces.size())
		var solid: Array = []
		solid.resize(b.pieces.size())
		var views: Array = []
		for m: int in by:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = meshes[b.meshes[m]]
			mm.instance_count = by[m].size()
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = Look.built()
			n.custom_aabb = AABB(Vector3(b.at.x - b.wide.x - 10, -3, b.at.y - b.wide.y - 10), Vector3(b.wide.x * 2 + 20, 20, b.wide.y * 2 + 20))
			add_child(n)
			views.append(n)
			for k in by[m].size():
				var i: int = by[m][k]
				place[i] = [mm, k]
				mm.set_instance_transform(k, _home(b, i))
				mm.set_instance_custom_data(k, _tint(int(b.pieces[i].c)))
		for i in b.pieces.size():
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var s: Array = b.pieces[i].s
			box.size = Vector3(maxf(s[0], 0.1), maxf(s[1], 0.1), maxf(s[2], 0.1))
			shape.shape = box
			body.add_child(shape)
			body.transform = _home(b, i)
			add_child(body)
			solid[i] = body
		_place.append(place)
		_solid.append(solid)
		_views.append(views)
	_make_floor()


static func _tint(c: int) -> Color:
	return [Color(0.62, 0.7, 0.62), Color(0.78, 0.6, 0.45), Color(0.6, 0.68, 0.76), Color(0.8, 0.74, 0.55), Color(0.74, 0.58, 0.58), Color(0.66, 0.64, 0.74)][posmod(c, 6)]


func _home(b: Building, i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, b.yaw), b.where[i])


# --- the ground they land on -----------------------------------------------------------------------

func _make_floor() -> void:
	var c: Vector2 = site.buildings[0].at
	_w = int(site.buildings[0].wide.x) * 2 + 20
	_h = int(site.buildings[0].wide.y) * 2 + 20
	_corner = Vector2(floorf(c.x - _w / 2.0), floorf(c.y - _h / 2.0 + 4.0))
	_data.resize(_w * _h)
	_floor = HeightMapShape3D.new()
	_floor.map_width = _w
	_floor.map_depth = _h
	_floor_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = _floor
	_floor_body.add_child(shape)
	_floor_body.position = Vector3(_corner.x + (_w - 1) / 2.0, 0, _corner.y + (_h - 1) / 2.0)
	_floor_body.physics_material_override = PhysicsMaterial.new()
	_floor_body.physics_material_override.friction = 0.9
	add_child(_floor_body)
	_update_floor(_h)


## A few rows at a time, so it never holds up a frame.
func _update_floor(rows: int) -> void:
	for n in rows:
		for x in _w:
			_data[_row * _w + x] = site.ground.height(_corner.x + x, _corner.y + _row)
		_row += 1
		if _row >= _h:
			_row = 0
			_floor.map_data = _data
			return


# --- coming down --------------------------------------------------------------------------------------

func falls(bi: int, i: int, from: Vector3, shoved := false) -> void:
	var b: Building = site.buildings[bi]
	if _solid[bi][i] != null:
		_solid[bi][i].queue_free()
		_solid[bi][i] = null
	if b.pieces[i].k == "stack":
		if not _going.has(bi):
			_going[bi] = []
		_going[bi].append(i)
		return
	var away := b.where[i] - from
	away.y = 0.0
	# The bucket drags it out; a blade shoves it in.
	var push := away.normalized() * (1.3 if shoved else -0.8) if away.length() < 6.0 else Vector3.ZERO
	_drop_body(bi, i, _home(b, i), push + Vector3(randfn(0, 0.25), -0.3, randfn(0, 0.25)), Vector3(randfn(0, 0.5), randfn(0, 0.3), randfn(0, 0.5)))


## One piece as a falling body.
func _drop_body(bi: int, i: int, at: Transform3D, speed: Vector3, spin: Vector3) -> void:
	var b: Building = site.buildings[bi]
	if _bodies.size() >= MOST:
		_settle(_bodies.pop_front())
	var body := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var s: Array = b.pieces[i].s
	# A little smaller than it looks, so neighbours don't burst apart.
	box.size = Vector3(maxf(s[0] * 0.9, 0.12), maxf(s[1] * 0.9, 0.12), maxf(s[2] * 0.9, 0.12))
	shape.shape = box
	body.add_child(shape)
	body.mass = clampf(float(b.pieces[i].v) * 2000.0, 40.0, 3000.0)
	body.transform = at
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.8
	body.physics_material_override.bounce = 0.02
	body.linear_damp = 0.1
	body.angular_damp = 0.4
	add_child(body)
	body.linear_velocity = speed
	body.angular_velocity = spin
	_bodies.append({"b": bi, "i": i, "body": body, "t": 0.0, "still": 0.0, "v": 0.0, "hit": false})


# --- a chimney going over ---------------------------------------------------------------------------------

## What stood over the cut goes as one body, turning about its foot; the cut itself crumbles.
func _topple(bi: int, all: Array) -> void:
	var b: Building = site.buildings[bi]
	var low := 1e9
	for i: int in all:
		low = minf(low, b.where[i].y)
	var middle := Vector3.ZERO
	var over: Array = []
	for i: int in all:
		if b.where[i].y < low + 0.4 and all.size() > 3:
			_drop_body(bi, i, _home(b, i), Vector3(randfn(0, 0.6), 0, randfn(0, 0.6)), Vector3.ZERO)
		else:
			over.append(i)
			middle += b.where[i]
	if over.is_empty():
		return
	middle /= over.size()
	var body := RigidBody3D.new()
	var rings := {}
	var items: Array = []
	for i: int in over:
		items.append([i, Transform3D(Basis(Vector3.UP, b.yaw), b.where[i] - middle)])
		var key := int(round(b.where[i].y * 2.0))
		rings[key] = (rings.get(key, Vector3.ZERO) as Vector3) + Vector3(b.where[i].x, b.where[i].y, b.where[i].z) / 3.0
	for key: int in rings:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.3, 0.85, 1.3)
		shape.shape = box
		shape.position = Vector3(middle.x, key * 0.5, middle.z) - middle
		body.add_child(shape)
	body.position = middle
	body.mass = 9000.0
	body.angular_damp = 0.0
	var lean := Vector3(b.lean.x, 0, b.lean.y)
	add_child(body)
	body.angular_velocity = Vector3.UP.cross(lean) * 0.3
	body.linear_velocity = lean * 0.3 * (middle.y - low)
	_stacks.append({"b": bi, "body": body, "items": items, "t": 0.0, "axis": Vector3.UP.cross(lean)})


func _stacks_go(dt: float) -> void:
	for bi: int in _going:
		_topple(bi, _going[bi])
	_going.clear()
	for k in range(_stacks.size() - 1, -1, -1):
		var f: Dictionary = _stacks[k]
		var body: RigidBody3D = f.body
		f.t += dt
		var up := body.basis.y.y                       # 1 standing .. 0 flat
		if up > 0.75:
			body.apply_torque(f.axis * body.mass * 9.0)
		var place: Array = _place[f.b]
		for it: Array in f.items:
			(place[it[0]][0] as MultiMesh).set_instance_transform(place[it[0]][1], body.transform * (it[1] as Transform3D))
		if up > 0.16 and f.t < 4.5:
			continue
		landed.emit(body.position, 1.0, 8.0)
		var speed := body.linear_velocity
		var spin := body.angular_velocity
		for it: Array in f.items:
			var at: Transform3D = body.transform * (it[1] as Transform3D)
			_drop_body(f.b, it[0], at, speed + spin.cross(at.origin - body.position) * 0.8 + Vector3(randfn(0, 0.8), 0.3, randfn(0, 0.8)), spin * 0.3 + Vector3(randfn(0, 1.0), randfn(0, 1.0), randfn(0, 1.0)))
		body.queue_free()
		_stacks.remove_at(k)


func _physics_process(dt: float) -> void:
	if site == null:
		return
	_stacks_go(dt)
	if not _bodies.is_empty() or not _stacks.is_empty():
		_update_floor(4)
	var keep: Array = []
	for f: Dictionary in _bodies:
		var body: RigidBody3D = f.body
		f.t += dt
		var v := body.linear_velocity.length()
		if f.v - v > 2.2 and f.v > 2.5:            # it just hit something
			landed.emit(body.position, float(site.buildings[f.b].pieces[f.i].v), f.v)
		f.v = v
		f.still = f.still + dt if v < 0.5 and body.angular_velocity.length() < 0.8 else 0.0
		if f.still > 0.3 or f.t > 5.0 or body.position.y < -4.0:
			_settle(f)
		else:
			keep.append(f)
			var place: Array = _place[f.b][f.i]
			(place[0] as MultiMesh).set_instance_transform(place[1], body.transform)
	_bodies = keep


func _settle(f: Dictionary) -> void:
	var body: RigidBody3D = f.body
	var at := body.transform
	body.queue_free()
	var ground: float = site.ground.height(at.origin.x, at.origin.z)
	at.origin.y = maxf(at.origin.y, ground)
	var place: Array = _place[f.b][f.i]
	(place[0] as MultiMesh).set_instance_transform(place[1], at)
	_rest.append({"b": f.b, "i": f.i, "at": at, "up": minf(at.origin.y - ground, 0.5) - 0.1})
	site.landed(f.b, f.i, Vector2(at.origin.x, at.origin.z))


## Pieces lying in the rubble ride up and down with it, and go when it's dug away.
func refresh() -> void:
	for n in mini(70, _rest.size()):
		_look = (_look + 1) % _rest.size()
		var r: Dictionary = _rest[_look]
		var at: Transform3D = r.at
		if site.ground.loose(at.origin.x, at.origin.z) < 0.12:
			_drop(_look)
			if _rest.is_empty():
				return
			continue
		var y: float = site.ground.height(at.origin.x, at.origin.z) + r.up
		if absf(y - at.origin.y) > 0.01:
			at.origin.y = lerpf(at.origin.y, y, 0.5)
			r.at = at
			var place: Array = _place[r.b][r.i]
			(place[0] as MultiMesh).set_instance_transform(place[1], at)


func _drop(k: int) -> void:
	var r: Dictionary = _rest[k]
	var place: Array = _place[r.b][r.i]
	(place[0] as MultiMesh).set_instance_transform(place[1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -30, 0)))
	_rest[k] = _rest[-1]
	_rest.pop_back()
	_look = 0


## The bucket has taken a bite here, or a track has rolled over it.
func crush(p: Vector2, r: float) -> int:
	var many := 0
	for k in range(_rest.size() - 1, -1, -1):
		var at: Vector3 = _rest[k].at.origin
		if Vector2(at.x - p.x, at.z - p.y).length_squared() < r * r:
			_drop(k)
			many += 1
	return many


func busy() -> int:
	return _bodies.size()


func highlight(bi: int) -> void:
	if bi == _lit:
		return
	for k in _views.size():
		for v: MultiMeshInstance3D in _views[k]:
			v.set_instance_shader_parameter("lit", 1.0 if k == bi else 0.0)
	_lit = bi
