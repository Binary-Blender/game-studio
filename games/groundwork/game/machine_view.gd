extends Node3D
## A machine as you see it. The sim moves in ticks; this glides between the last two, sits the
## machine on the ground it's really on, and turns the wheels and tracks by how far it went.

const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")

var m
var site
var part := {}                   # name -> MeshInstance3D
var _was := {}
var _now := {}
var _up := Vector3.UP
var _y := 0.0
var _far := 0.0                  # metres driven, for the wheels
var _shoes: Array = []           # {mm, x0, x1, y, r, z, at}
var _lit := 0.0


func setup(m_, site_) -> void:
	m = m_
	site = site_
	var meshes := Look.parts(m.kind)
	_build(meshes)
	_now = _read()
	_was = _now
	_y = site.ground.height(m.pos.x, m.pos.y)
	show_at(1.0, 0.0)


func _build(_meshes: Dictionary) -> void:
	pass


func add_part(meshes: Dictionary, name: String, to: Node3D, at := Vector3.ZERO, key := "") -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = meshes[name]
	p.material_override = Look.built(1.5)
	p.position = at
	to.add_child(p)
	part[key if key != "" else name] = p
	return p


func _read() -> Dictionary:
	return {"pos": m.pos, "yaw": m.yaw, "speed": m.speed, "turning": m.turning}


func tick() -> void:
	_was = _now
	_now = _read()


func mix(key: String, a: float) -> float:
	return lerpf(_was[key], _now[key], a)


func turn_mix(key: String, a: float) -> float:
	return lerp_angle(_was[key], _now[key], a)


## a: how far between the last two ticks; dt: seconds since the last frame.
func show_at(a: float, dt: float) -> void:
	var p: Vector2 = (_was.pos as Vector2).lerp(_now.pos, a)
	var yaw := turn_mix("yaw", a)
	_stand(p, yaw, dt)
	var by := mix("speed", a) * dt
	_far += by
	_roll(by, mix("turning", a) * dt)
	_pose(a, dt)


## Sits the machine on the ground under its four corners.
func _stand(p: Vector2, yaw: float, dt: float) -> void:
	var f := Defs.forward(yaw)
	var s := f.orthogonal()
	var l: float = m.spec.length * 0.42
	var w: float = m.spec.width * 0.42
	var g = site.ground
	var c := p + f * _middle()
	var fl: float = g.height(c.x + f.x * l + s.x * w, c.y + f.y * l + s.y * w)
	var fr: float = g.height(c.x + f.x * l - s.x * w, c.y + f.y * l - s.y * w)
	var bl: float = g.height(c.x - f.x * l + s.x * w, c.y - f.y * l + s.y * w)
	var br: float = g.height(c.x - f.x * l - s.x * w, c.y - f.y * l - s.y * w)
	var mid: float = g.height(c.x, c.y)
	var along := Vector3(f.x * 2.0 * l, (fl + fr - bl - br) * 0.5, f.y * 2.0 * l)
	var across := Vector3(s.x * 2.0 * w, (fl + bl - fr - br) * 0.5, s.y * 2.0 * w)
	var up := across.cross(along).normalized()
	if up.y < 0.0:
		up = -up
	var k := 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 9.0)
	_up = _up.lerp(up, k).normalized()
	_y = lerpf(_y, maxf((fl + fr + bl + br) * 0.25, mid - 0.12), k)
	var x := (Vector3(f.x, 0, f.y) - _up * _up.dot(Vector3(f.x, 0, f.y))).normalized()
	transform = Transform3D(Basis(x, _up, x.cross(_up)), Vector3(p.x, _y, p.y))


func _middle() -> float:
	return 0.0


func _roll(_by: float, _turned: float) -> void:
	pass


func _pose(_a: float, _dt: float) -> void:
	pass


func light(much: float) -> void:
	if absf(much - _lit) < 0.01:
		return
	_lit = much
	for p: MeshInstance3D in part.values():
		p.set_instance_shader_parameter("lit", much)


## Something to click on, roughly the machine's shape.
func box() -> AABB:
	return AABB(Vector3(-m.spec.length * 0.55, 0, -m.spec.width * 0.6), Vector3(m.spec.length * 1.1, 3.4, m.spec.width * 1.2))


# --- tracks ------------------------------------------------------------------------------------------

const PITCH := 0.2

func add_tracks(meshes: Dictionary, x: float, y: float, r: float, z: float) -> void:
	for side: float in [-1.0, 1.0]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes.shoe
		mm.instance_count = int(round((4.0 * x + TAU * r) / PITCH))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = Look.built(1.5)
		add_child(n)
		var t := {"mm": mm, "x": x, "y": y, "r": r, "z": z * side, "at": 0.0, "shown": 99.0}
		_shoes.append(t)
		_lay(t)


func roll_tracks(by: float, turned: float) -> void:
	for t: Dictionary in _shoes:
		t.at += by - turned * t.z * -1.0
		if absf(t.at - t.shown) > 0.004:
			_lay(t)


## Lays the shoes round the oval, moved along by how far this side has driven.
func _lay(t: Dictionary) -> void:
	t.shown = t.at
	var mm: MultiMesh = t.mm
	var n := mm.instance_count
	var straight: float = t.x * 2.0
	var arc: float = PI * t.r
	var all := 2.0 * (straight + arc)
	for i in n:
		var s := fposmod(float(i) / n * all + t.at, all)
		var p := Vector2.ZERO
		var a := 0.0
		if s < straight:
			a = PI
			p = Vector2(t.x - s, t.y - t.r)
		elif s < straight + arc:
			a = PI - (s - straight) / t.r
			p = Vector2(-t.x - sin(a) * t.r, t.y + cos(a) * t.r)
		elif s < 2.0 * straight + arc:
			p = Vector2(-t.x + s - straight - arc, t.y + t.r)
		else:
			a = -(s - 2.0 * straight - arc) / t.r
			p = Vector2(t.x - sin(a) * t.r, t.y + cos(a) * t.r)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, a), Vector3(p.x, p.y, t.z)))


# --- hydraulics -----------------------------------------------------------------------------------------

## Points the two halves of a cylinder at each other between two pins, in the parent's axes.
func ram(barrel: Node3D, rod: Node3D, a: Vector3, b: Vector3) -> void:
	var angle := atan2(b.y - a.y, b.x - a.x)
	barrel.position = a
	barrel.rotation.z = angle
	rod.position = b
	rod.rotation.z = angle
