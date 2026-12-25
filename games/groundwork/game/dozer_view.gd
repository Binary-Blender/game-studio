extends "res://game/machine_view.gd"
## Blade up to travel, down to push, with the soil it's moving rolling along in front.

const HINGE := Vector2(-0.2, 0.55)


func _build(meshes: Dictionary) -> void:
	add_part(meshes, "body", self)
	add_tracks(meshes, 1.45, 0.55, 0.48, 1.05)
	var blade := add_part(meshes, "blade", self, Vector3(HINGE.x, HINGE.y, 0))
	for side: int in [0, 1]:
		add_part(meshes, "lift_ram_barrel", self, Vector3.ZERO, "lift_ram_barrel%d" % side)
		add_part(meshes, "lift_ram_rod", self, Vector3.ZERO, "lift_ram_rod%d" % side)
	var berm := MeshInstance3D.new()
	berm.mesh = meshes.berm
	berm.material_override = Look.load_mat()
	berm.position = Vector3(2.75, -0.58, 0)
	blade.add_child(berm)
	part["berm"] = berm


func _read() -> Dictionary:
	var out := super()
	out.merge({"blade": m.blade, "load": m.held_load()})
	return out


func _roll(by: float, turned: float) -> void:
	roll_tracks(by, turned)


func _pose(a: float, _dt: float) -> void:
	var up := lerpf(-0.02, 0.27, smoothstep(0.0, 1.0, mix("blade", a)))
	part.blade.rotation.z = up
	for side in 2:
		var z := 0.72 if side == 1 else -0.72
		var pin := HINGE + Vector2(2.45, 0.42).rotated(up)
		ram(part["lift_ram_barrel%d" % side], part["lift_ram_rod%d" % side], Vector3(1.45, 1.75, z), Vector3(pin.x, pin.y, z))
	var full := mix("load", a) / float(m.spec.holds)
	var berm: MeshInstance3D = part.berm
	berm.visible = full > 0.03
	berm.scale = Vector3(0.35 + 0.65 * full, 0.2 + 0.85 * full, 0.8 + 0.2 * full)
	if m.held_load() > 0.01:
		berm.set_instance_shader_parameter("rubble", m.load_.y / m.held_load())
