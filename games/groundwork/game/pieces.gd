extends Node3D
## The buildings, piece by piece. While they stand, the pieces are drawn in batches and cost next
## to nothing. A piece that loses its footing becomes a real falling body, and where it comes to
## rest it stays, half buried in the rubble it adds, until a bucket or a track gets to it.

const Building := preload("res://sim/building.gd")
const Look := preload("res://game/look.gd")

const MOST := 110                # bodies in the air at once; past that the oldest are settled
const GRID := 1.0                # metres between the height samples the bodies land on
const W := 44
const H := 36

signal landed(at: Vector3, size: float, speed: float)

var site
var _multi: Array = []           # for each building: {mesh index: MultiMesh}
var _place: Array = []           # for each building: per piece [MultiMesh, slot]
var _solid: Array = []           # for each building: per piece StaticBody3D or null
var _bodies: Array = []          # {b, i, body, t, still}
var _rest: Array = []            # {b, i, at: Transform3D, up: height over the ground}
var _look := 0
var _floor: HeightMapShape3D
var _floor_body: StaticBody3D
var _floor_t := 0.0
var _corner := Vector2.ZERO
var _lit := -1
var _views: Array = []


func setup(site_) -> void:
	site = site_
	site.physical = true
	var meshes := Look.parts("motel")
	for bi in site.buildings.size():
		var b: Building = site.buildings[bi]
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
			n.custom_aabb = AABB(Vector3(b.at.x - 22, -3, b.at.y - 18), Vector3(44, 14, 36))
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
	_corner = Vector2(floorf(c.x - W / 2.0), floorf(c.y - 14.0))
	_floor = HeightMapShape3D.new()
	_floor.map_width = W
	_floor.map_depth = H
	_floor_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = _floor
	_floor_body.add_child(shape)
	_floor_body.position = Vector3(_corner.x + (W - 1) / 2.0, 0, _corner.y + (H - 1) / 2.0)
	_floor_body.physics_material_override = PhysicsMaterial.new()
	_floor_body.physics_material_override.friction = 0.9
	add_child(_floor_body)
	_update_floor()


func _update_floor() -> void:
	var data := PackedFloat32Array()
	data.resize(W * H)
	for z in H:
		for x in W:
			data[z * W + x] = site.ground.height(_corner.x + x, _corner.y + z)
	_floor.map_data = data


# --- coming down --------------------------------------------------------------------------------------

func falls(bi: int, i: int, from: Vector3) -> void:
	var b: Building = site.buildings[bi]
	if _solid[bi][i] != null:
		_solid[bi][i].queue_free()
		_solid[bi][i] = null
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
	body.transform = _home(b, i)
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.8
	body.physics_material_override.bounce = 0.02
	body.linear_damp = 0.1
	body.angular_damp = 0.4
	add_child(body)
	var away := b.where[i] - from
	away.y = 0.0
	var push := away.normalized() * -0.8 if away.length() < 6.0 else Vector3.ZERO     # the bucket drags it out
	body.linear_velocity = push + Vector3(randfn(0, 0.25), -0.3, randfn(0, 0.25))
	body.angular_velocity = Vector3(randfn(0, 0.5), randfn(0, 0.3), randfn(0, 0.5))
	_bodies.append({"b": bi, "i": i, "body": body, "t": 0.0, "still": 0.0, "v": 0.0, "hit": false})


func _physics_process(dt: float) -> void:
	if site == null:
		return
	_floor_t -= dt
	if _floor_t <= 0.0 and not _bodies.is_empty():
		_floor_t = 0.2
		_update_floor()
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
