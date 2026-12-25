extends "res://game/machine_view.gd"
## The arm is worked out from where the sim says the bucket's pin is: two bones, elbow up, the
## bucket held at the sim's angle, and every hydraulic ram stretched between its own pins.

const FOOT := Vector2(0.25, 0.85)      # the boom's pin, from the middle of the house
const BOOM := 5.9
const STICK := 2.95

var _load := 0.0


func _build(meshes: Dictionary) -> void:
	add_part(meshes, "under", self)
	add_tracks(meshes, 2.0, 0.5, 0.45, 1.3)
	var house := add_part(meshes, "house", self, Vector3(0, 1.1, 0))
	for name: String in ["boom", "stick", "bucket", "link", "stick_ram_barrel", "stick_ram_rod", "bucket_ram_barrel", "bucket_ram_rod"]:
		add_part(meshes, name, house)
	for side: int in [0, 1]:
		add_part(meshes, "boom_ram_barrel", house, Vector3.ZERO, "boom_ram_barrel%d" % side)
		add_part(meshes, "boom_ram_rod", house, Vector3.ZERO, "boom_ram_rod%d" % side)
	var full := MeshInstance3D.new()
	full.mesh = Look.parts("truck").heap
	full.material_override = Look.load_mat()
	full.rotation.z = PI
	full.position = Vector3(0.95, -0.22, 0)
	part.bucket.add_child(full)
	part["full"] = full


func _read() -> Dictionary:
	var out := super()
	out.merge({"slew": m.slew, "reach": m.reach, "lift": m.lift, "curl": m.curl, "load": m.bucket.x + m.bucket.y})
	return out


func _roll(by: float, turned: float) -> void:
	roll_tracks(by, turned)


func _pose(a: float, dt: float) -> void:
	var house: MeshInstance3D = part.house
	house.rotation.y = turn_mix("slew", a)
	var yaw := turn_mix("yaw", a) + house.rotation.y
	var f := Defs.forward(yaw)
	var out := mix("reach", a)
	var under: float = site.ground.height(m.pos.x, m.pos.y)
	var aim := Vector3(position.x + f.x * out, under + mix("lift", a), position.z + f.y * out)
	var t := house.global_transform.affine_inverse() * aim
	var foot := Vector2(FOOT.x, FOOT.y)
	var d := Vector2(t.x, t.y) - foot
	var far := clampf(d.length(), BOOM - STICK + 0.06, BOOM + STICK - 0.05)
	var lift := atan2(d.y, d.x) + acos(clampf((BOOM * BOOM + far * far - STICK * STICK) / (2.0 * BOOM * far), -1.0, 1.0))
	var elbow := foot + Vector2.from_angle(lift) * BOOM
	var wrist := foot + d.normalized() * far
	var hang := (wrist - elbow).angle()
	_put(part.boom, foot, lift)
	_put(part.stick, elbow, hang)
	var curl := mix("curl", a)
	_put(part.bucket, wrist, curl)
	# Rams. Each pin is a point on the part it's bolted to.
	for side in 2:
		var z := 0.36 if side == 1 else -0.36
		var p := foot + Vector2(2.25, 0.72).rotated(lift)
		ram(part["boom_ram_barrel%d" % side], part["boom_ram_rod%d" % side], Vector3(1.0, 0.3, z), Vector3(p.x, p.y, z))
	var p1 := foot + Vector2(2.55, 1.6).rotated(lift)
	var p2 := elbow + Vector2(-0.95, 0.2).rotated(hang)
	ram(part.stick_ram_barrel, part.stick_ram_rod, Vector3(p1.x, p1.y, 0), Vector3(p2.x, p2.y, 0))
	var p3 := elbow + Vector2(0.25, 0.52).rotated(hang)
	var ear := wrist + Vector2(0.0, 0.36).rotated(curl)
	var hinge := elbow + Vector2(2.5, 0.05).rotated(hang)
	var out_ := (ear - hinge).normalized().lerp(Vector2(0.0, 1.0).rotated(hang), 0.45).normalized()
	_put(part.link, hinge, out_.angle())
	var p4 := hinge + out_ * 0.5
	ram(part.bucket_ram_barrel, part.bucket_ram_rod, Vector3(p3.x, p3.y, 0), Vector3(p4.x, p4.y, 0))
	_load = move_toward(_load, mix("load", a) / Defs.BUCKET, dt * 3.0) if dt > 0.0 else 0.0
	var full: MeshInstance3D = part.full
	full.visible = _load > 0.04
	full.scale = Vector3(0.27, 0.1 + 0.55 * _load, 0.54)
	if m.bucket.x + m.bucket.y > 0.01:
		full.set_instance_shader_parameter("rubble", m.bucket.y / (m.bucket.x + m.bucket.y))


func _put(p: Node3D, at: Vector2, angle: float) -> void:
	p.position = Vector3(at.x, at.y, 0)
	p.rotation.z = angle
