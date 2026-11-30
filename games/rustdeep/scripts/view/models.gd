extends RefCounted
## Placeholder robots built from boxes, capsules and spheres (the prototype's look; the
## Blender models replace them in 0.2), and the room's materials. Each model is a
## Node3D with a "Body" (everything that bobs and tilts), legs named "Leg*" that swing
## when it walks, and a "Ring" on the floor in its side's colour.

static var WALL := _mat(Color(0.2, 0.21, 0.23), 0.9)
static var PILLAR := _mat(Color(0.32, 0.29, 0.26), 0.8)
static var TRIM := _mat(Color(0.55, 0.42, 0.14), 0.7)
static var DARK := _mat(Color(0.12, 0.12, 0.13), 0.6)
static var GLOW := _glow(Color(1.0, 0.55, 0.15))
static var LENS := _glow(Color(0.6, 1.0, 0.95))


static func make(kind: String, colour: Color) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var paint := _mat(colour.darkened(0.15), 0.55)
	var parts: Array[StandardMaterial3D] = [paint]
	root.set_meta("paint", parts)
	match kind:
		"bulwark":
			_part(body, BoxMesh, Vector3(1.0, 0.75, 0.8), Vector3(0, 0.95, 0), paint)
			_part(body, BoxMesh, Vector3(1.2, 0.18, 0.5), Vector3(0, 1.38, 0.05), DARK)
			_part(body, BoxMesh, Vector3(0.95, 0.5, 0.12), Vector3(0, 0.95, 0.45), DARK)
			_part(body, BoxMesh, Vector3(0.3, 0.12, 0.05), Vector3(0, 1.12, 0.52), LENS)
			_leg(body, Vector3(-0.3, 0.3, 0), Vector3(0.26, 0.6, 0.3), DARK, 0)
			_leg(body, Vector3(0.3, 0.3, 0), Vector3(0.26, 0.6, 0.3), DARK, 1)
		"gunner":
			_part(body, CapsuleMesh, Vector3(0.36, 0.95, 0), Vector3(0, 1.05, 0), paint)
			_part(body, BoxMesh, Vector3(0.12, 0.12, 1.1), Vector3(0.24, 1.15, 0.35), DARK)
			_part(body, SphereMesh, Vector3(0.2, 0.2, 0), Vector3(0, 1.55, 0.05), DARK)
			_part(body, BoxMesh, Vector3(0.16, 0.06, 0.05), Vector3(0, 1.57, 0.22), LENS)
			_leg(body, Vector3(-0.15, 0.3, 0), Vector3(0.14, 0.6, 0.16), DARK, 0)
			_leg(body, Vector3(0.15, 0.3, 0), Vector3(0.14, 0.6, 0.16), DARK, 1)
		"mender":
			root.set_meta("hover", 0.45)
			_part(body, SphereMesh, Vector3(0.38, 0.6, 0), Vector3(0, 0.75, 0), paint)
			_part(body, TorusMesh, Vector3(0.42, 0.55, 0), Vector3(0, 0.75, 0), DARK)
			_part(body, SphereMesh, Vector3(0.12, 0.24, 0), Vector3(0, 0.8, 0.33), LENS)
			_part(body, CylinderMesh, Vector3(0.04, 0.4, 0), Vector3(0, 1.2, 0), DARK)
		"crawler":
			_part(body, BoxMesh, Vector3(0.7, 0.3, 0.8), Vector3(0, 0.4, 0), paint)
			_part(body, BoxMesh, Vector3(0.5, 0.08, 0.3), Vector3(0, 0.45, 0.5), GLOW)
			for i in 4:
				var x := -0.38 if i % 2 == 0 else 0.38
				var z := -0.22 if i < 2 else 0.22
				_leg(body, Vector3(x, 0.2, z), Vector3(0.1, 0.4, 0.1), DARK, i)
		"spitter":
			_part(body, CylinderMesh, Vector3(0.3, 1.0, 0), Vector3(0, 0.75, 0), paint)
			_part(body, SphereMesh, Vector3(0.24, 0.48, 0), Vector3(0, 1.35, 0.08), GLOW)
			_part(body, CylinderMesh, Vector3(0.38, 0.2, 0), Vector3(0, 0.15, 0), DARK)
		_:
			_part(body, BoxMesh, Vector3(0.6, 0.6, 0.6), Vector3(0, 0.5, 0), paint)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.66
	torus.rings = 24
	ring.mesh = torus
	ring.position.y = 0.03
	ring.scale = Vector3(1, 0.15, 1)
	ring.material_override = _glow(colour)
	root.add_child(ring)
	return root


## Legs swing in pairs when walking, still when not.
static func walk(m: Node3D, phase: float, moving: bool) -> void:
	for leg: Node in m.get_node("Body").get_children():
		if leg.name.begins_with("Leg"):
			var i := int(leg.get_meta("i", 0))
			var swing := sin(phase + (PI if i % 2 else 0.0)) * 0.5 if moving else 0.0
			(leg as Node3D).rotation.x = swing


## A brief white-hot flash when hit.
static func flash(m: Node3D, on: bool) -> void:
	for mat: StandardMaterial3D in m.get_meta("paint"):
		mat.emission_enabled = on
		mat.emission = Color(1, 0.9, 0.8)
		mat.emission_energy_multiplier = 0.9


static func set_ring(ring: MeshInstance3D, colour: Color, big: bool) -> void:
	var mat: StandardMaterial3D = ring.material_override
	if mat.albedo_color != colour:
		mat.albedo_color = colour
		mat.emission = colour
	var s := 1.25 if big else 1.0
	ring.scale = Vector3(s, 0.15, s)


## A subtle checker of steel plates, with a hazard stripe along the walls.
static func floor_material(w: float, d: float) -> StandardMaterial3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.2, 0.2, 0.21))
	img.set_pixel(1, 1, Color(0.2, 0.2, 0.21))
	img.set_pixel(1, 0, Color(0.17, 0.17, 0.18))
	img.set_pixel(0, 1, Color(0.17, 0.17, 0.18))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(w / 4.0, d / 4.0, 1)   # 2 m plates
	mat.roughness = 0.85
	return mat


static func _part(body: Node3D, mesh_type, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh: Mesh = mesh_type.new()
	if mesh is BoxMesh:
		mesh.size = size
	elif mesh is CapsuleMesh:
		mesh.radius = size.x
		mesh.height = size.y
	elif mesh is SphereMesh:
		mesh.radius = size.x
		mesh.height = size.y
	elif mesh is CylinderMesh:
		mesh.top_radius = size.x
		mesh.bottom_radius = size.x
		mesh.height = size.y
	elif mesh is TorusMesh:
		mesh.inner_radius = size.x
		mesh.outer_radius = size.y
	m.mesh = mesh
	m.position = at
	m.material_override = mat
	body.add_child(m)
	return m


## A leg pivots at its top, so it swings like a leg.
static func _leg(body: Node3D, at: Vector3, size: Vector3, mat: Material, i: int) -> void:
	var pivot := Node3D.new()
	pivot.name = "Leg%d" % i
	pivot.set_meta("i", i)
	pivot.position = at + Vector3(0, size.y / 2.0, 0)
	body.add_child(pivot)
	_part(pivot, BoxMesh, size, Vector3(0, -size.y / 2.0, 0), mat)


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission = c
	return m
