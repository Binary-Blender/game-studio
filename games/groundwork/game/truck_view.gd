extends "res://game/machine_view.gd"
## An articulated truck: it bends in the middle to steer, and the hopper tips on its hinge.

const AXLES := [1.3, -2.6, -4.35]
const WHEEL := 0.88

var _bend := 0.0
var _wheels: Array = []


func _build(meshes: Dictionary) -> void:
	add_part(meshes, "rear", self)
	var front := add_part(meshes, "front", self)
	var body := add_part(meshes, "body", self, Vector3(-5.0, 1.18, 0))
	for k in 3:
		for side: float in [-1.0, 1.0]:
			var w := add_part(meshes, "wheel", front if k == 0 else self, Vector3(AXLES[k], WHEEL, side * 1.3), "wheel%d%d" % [k, side])
			if side > 0:
				w.scale.z = -1.0
			_wheels.append(w)
	var heap := MeshInstance3D.new()
	heap.mesh = meshes.heap
	heap.material_override = Look.load_mat()
	body.add_child(heap)
	part["heap"] = heap
	add_part(meshes, "tip_ram_barrel", self)
	add_part(meshes, "tip_ram_rod", self)


func _middle() -> float:
	return -1.6


func _read() -> Dictionary:
	var out := super()
	out.merge({"tip": m.tipping, "load": m.held_load()})
	return out


func _roll(by: float, _turned: float) -> void:
	for w: MeshInstance3D in _wheels:
		w.rotation.z = wrapf(w.rotation.z - by / WHEEL * signf(w.scale.z), -PI, PI)


func _pose(a: float, dt: float) -> void:
	var v: float = m.speed
	var to := atan(4.0 * m.turning / v) if absf(v) > 0.4 else _bend
	_bend = lerpf(_bend, clampf(to, -0.75, 0.75), 1.0 - exp(-dt * 6.0))
	part.front.rotation.y = _bend
	var body: MeshInstance3D = part.body
	var tip := smoothstep(0.0, 1.0, mix("tip", a)) * 1.15
	body.rotation.z = tip
	var full := mix("load", a) / float(m.spec.holds)
	var heap: MeshInstance3D = part.heap
	heap.visible = full > 0.02
	# As it slides out it shrinks towards the tail.
	var gone := clampf(tip * 0.9 * (1.0 - full), 0.0, 0.7)
	heap.position = Vector3(-0.2 - gone * 1.2, 0.16 + 1.0 * minf(full * 1.15, 1.0), 0)
	heap.scale = Vector3(0.94 - gone * 0.5, 0.25 + 0.95 * full, 0.9 + 0.14 * minf(full, 1.0))
	if m.held_load() > 0.01:
		heap.set_instance_shader_parameter("rubble", m.load_.y / m.held_load())
	var pin := Vector2(-5.0, 1.18) + Vector2(2.6, 0.12).rotated(tip)
	ram(part.tip_ram_barrel, part.tip_ram_rod, Vector3(-1.15, 1.0, 0), Vector3(pin.x, pin.y, 0))


func box() -> AABB:
	return AABB(Vector3(-6.4, 0, -1.8), Vector3(10.4, 3.6, 3.6))
