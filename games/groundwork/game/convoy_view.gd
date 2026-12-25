extends Node3D
## The convoy on the move (sim/convoy.gd), and the steel the crusher has thrown out.

const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")

const AXLES := [3.35, -2.4, -3.65]
const TINTS := {"lorry": Color(0.86, 0.87, 0.84), "genny": Color(0.86, 0.87, 0.84)}

var site
var _cars: Array = []
var _scrap: Array = []


func setup(site_) -> void:
	site = site_


func show_at(a: float) -> void:
	while _scrap.size() < site.scraps.size():
		var p := MeshInstance3D.new()
		p.mesh = Look.parts("props").scrap
		p.material_override = Look.built()
		var at: Vector2 = site.scraps[_scrap.size()][0]
		p.position = Vector3(at.x, site.ground.height(at.x, at.y), at.y)
		p.rotation.y = at.x * 7.0
		add_child(p)
		_scrap.append(p)
	for i in _scrap.size():
		_scrap[i].scale = Vector3.ONE * clampf(pow(float(site.scraps[i][1]) / 1.2, 0.45), 0.2, 1.7)
	if site.convoy == null:
		return
	if _cars.is_empty():
		_make()
	var spin: float = -(site.convoy.gone + a * 0.2) / 0.5
	for k in _cars.size():
		var at: Array = site.convoy.place(k)
		var c: Node3D = _cars[k].body
		var f := Defs.forward(at[1])
		var mid: Vector2 = at[0]
		var ahead := mid + f * 3.0
		var tail := mid - f * 3.0
		var y0 := _high(tail)
		var y1 := _high(ahead)
		var to := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
		var x := Vector3(f.x * 6.0, y1 - y0, f.y * 6.0).normalized()
		var z := x.cross(Vector3.UP).normalized()
		var look := Transform3D(Basis(x, z.cross(x), z), to)
		c.transform = look if not _cars[k].set else Transform3D(c.transform.basis.slerp(look.basis.orthonormalized(), 0.2), c.transform.origin.lerp(look.origin, 0.35))
		_cars[k].set = true
		for w: MeshInstance3D in _cars[k].wheels:
			w.rotation.z = wrapf(spin * w.scale.z, -PI, PI)


func _high(p: Vector2) -> float:
	return site.ground.height(p.x, p.y) if p.y > 1.0 and p.x > 1.0 and p.x < 159.0 else site.lay.beyond(p.x, p.y, 0.0).x


func _make() -> void:
	var meshes := Look.parts("convoy")
	for kind: String in site.convoy.kinds:
		var body := MultiMeshInstance3D.new()        # one of them, but this way it can have a tint
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[kind]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, (TINTS[kind] as Color).srgb_to_linear())
		body.multimesh = mm
		body.material_override = Look.built(1.0)
		add_child(body)
		var wheels: Array = []
		for x: float in AXLES:
			for side: float in [-1.0, 1.0]:
				var w := MeshInstance3D.new()
				w.mesh = meshes.wheel
				w.material_override = Look.built(1.0)
				w.position = Vector3(x, 0.5, side * 1.02)
				w.scale.z = side
				body.add_child(w)
				wheels.append(w)
		_cars.append({"body": body, "wheels": wheels, "set": false})


## Where the first of them is, for the camera.
func leader() -> Vector2:
	return site.convoy.place(0)[0]
