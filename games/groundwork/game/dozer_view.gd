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
	_shell()


## What comes down on it glances off the cab. It's a plain obstacle, not a moving body: that would
## fling whatever it touched across the site, or carry it off.
func _shell() -> void:
	var body := StaticBody3D.new()
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.0
	for box: Array in [[Vector3(4.4, 1.4, 2.9), Vector3(0, 1.1, 0), 0.14], [Vector3(1.7, 1.2, 1.7), Vector3(-0.3, 2.4, 0), -0.2]]:
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = box[0]
		shape.shape = solid
		shape.position = box[1]
		shape.rotation = Vector3(box[2], 0, box[2] * 0.6)     # so nothing lies on top
		body.add_child(shape)
	add_child(body)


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
	mixed(berm, m.load_)
