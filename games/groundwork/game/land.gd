extends Node3D
## Shows the ground: a mesh lifted by a height texture that's rewritten wherever something was
## dug, tipped or pushed; broken lumps wherever there's rubble; the river; and the country round
## the site, which nobody can dig.

const Defs := preload("res://sim/defs.gd")
const Ground := preload("res://sim/ground.gd")
const Look := preload("res://game/look.gd")

const LUMPS := 3600
const CHUNK := 40                # cells along a piece of the mesh

var site
var mat: ShaderMaterial
var water: MeshInstance3D
var flood: MeshInstance3D

var _tops := PackedFloat32Array()
var _loose := PackedByteArray()     # dirt, rubble, tracks: three bytes a cell
var _height_tex: ImageTexture
var _loose_tex: ImageTexture
var _lumps: MultiMesh
var _patches: Array = []         # [middle, [fine, coarse]]
var _slot := {}                  # cell -> lump
var _free: Array[int] = []


func setup(site_) -> void:
	site = site_
	var g: Ground = site.ground
	_tops.resize(Ground.NX * Ground.NZ)
	_loose.resize(Ground.NX * Ground.NZ * 3)
	for i in Ground.NX * Ground.NZ:
		_cell(i)
	_height_tex = ImageTexture.create_from_image(_height_image())
	_loose_tex = ImageTexture.create_from_image(_loose_image())
	mat = Look.shader("land", {
		"ground_colour": Look.texture("ground_colour"), "ground_shape": Look.texture("ground_shape"), "noise_map": Look.texture("noise"),
		"height_map": _height_tex, "loose_map": _loose_tex, "kind_map": _kinds(g),
	})
	for cz in range(0, Ground.NZ, CHUNK):
		for cx in range(0, Ground.NX, CHUNK):
			_piece(cx, cz, mini(cx + CHUNK, Ground.NX), mini(cz + CHUNK, Ground.NZ))
	_lump_field()
	_country()
	water = _sheet(900.0, Vector2(80, -200), mat.get_shader_parameter("height_map"))
	flood = _sheet(260.0, Vector2(80, 100), mat.get_shader_parameter("height_map"))
	flood.visible = false
	for i in Ground.TX * Ground.TZ:
		_tile_lumps(i)
	g.changed.clear()


func _cell(i: int) -> void:
	var g: Ground = site.ground
	_tops[i] = g.base[i] + g.dirt[i] + g.rub[i]
	_loose[i * 3] = clampi(int(g.dirt[i] * 128.0), 0, 255)
	_loose[i * 3 + 1] = clampi(int(g.rub[i] * 128.0), 0, 255)


func _height_image() -> Image:
	return Image.create_from_data(Ground.NX, Ground.NZ, false, Image.FORMAT_RF, _tops.to_byte_array())


func _loose_image() -> Image:
	return Image.create_from_data(Ground.NX, Ground.NZ, false, Image.FORMAT_RGB8, _loose)


func _kinds(g: Ground) -> ImageTexture:
	var out := PackedByteArray()
	out.resize(Ground.NX * Ground.NZ * 4)
	for i in Ground.NX * Ground.NZ:
		if g.kind[i] > 0:
			out[i * 4 + g.kind[i] - 1] = 255
	return ImageTexture.create_from_image(Image.create_from_data(Ground.NX, Ground.NZ, false, Image.FORMAT_RGBA8, out))


## One square of the mesh, twice: every half metre for close by, every metre for further off.
## Its edges hang down a little, so no gap shows where the two meet.
func _piece(x0: int, z0: int, x1: int, z1: int) -> void:
	var middle := Vector2(x0 + x1, z0 + z1) * 0.5 * Ground.CELL
	var pair: Array = []
	for step: int in [1, 2]:
		var m := MeshInstance3D.new()
		m.mesh = _patch(x0, z0, x1, z1, step)
		m.material_override = mat
		m.visible = step == 1
		add_child(m)
		pair.append(m)
	_patches.append([middle, pair])


## Which patches are drawn finely, for where the camera is.
func sharpen(eye: Vector3) -> void:
	for p: Array in _patches:
		var d := Vector3(p[0].x, 0, p[0].y).distance_to(eye)
		var near: bool = d < (46.0 if p[1][0].visible else 42.0)
		p[1][0].visible = near
		p[1][1].visible = not near


func _patch(x0: int, z0: int, x1: int, z1: int, step: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var index := PackedInt32Array()
	var w := (x1 - x0) / step + 3
	var h := (z1 - z0) / step + 3
	for j in h:
		for i in w:
			var x := x0 + clampi(i - 1, 0, w - 3) * step
			var z := z0 + clampi(j - 1, 0, h - 3) * step
			var skirt := -0.35 if i == 0 or j == 0 or i == w - 1 or j == h - 1 else 0.0
			v.append(Vector3(clampf(x, 0.5, Ground.NX - 0.5) * Ground.CELL, skirt, clampf(z, 0.5, Ground.NZ - 0.5) * Ground.CELL))
	for j in h - 1:
		for i in w - 1:
			var k := j * w + i
			index.append_array([k, k + 1, k + w, k + 1, k + w + 1, k + w])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.custom_aabb = AABB(Vector3(x0 * 0.5, -4, z0 * 0.5), Vector3((x1 - x0) * 0.5, 12, (z1 - z0) * 0.5))
	return mesh


## Rewrites what changed. Call once a frame.
func refresh() -> void:
	var g: Ground = site.ground
	if g.changed.is_empty():
		return
	for tile: int in g.changed:
		var i0 := tile / Ground.TX * Ground.TILE * Ground.NX + tile % Ground.TX * Ground.TILE
		for dz in Ground.TILE:
			for i in range(i0 + dz * Ground.NX, i0 + dz * Ground.NX + Ground.TILE):
				_cell(i)
		_tile_lumps(tile)
	g.changed.clear()
	_height_tex.update(_height_image())
	_loose_tex.update(_loose_image())


## Tracks and tyres darken the ground they cross.
func press(p: Vector2, much: int) -> void:
	if Ground.inside(p.x, p.y, 1.0):
		var i := Ground.index(p.x, p.y) * 3 + 2
		_loose[i] = mini(_loose[i] + much, 255)


# --- rubble ------------------------------------------------------------------------------------

func _lump_field() -> void:
	_lumps = MultiMesh.new()
	_lumps.transform_format = MultiMesh.TRANSFORM_3D
	_lumps.use_custom_data = true
	_lumps.mesh = Look.rubble_mesh()
	_lumps.instance_count = LUMPS
	for i in LUMPS:
		_lumps.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(80, -20, 50)))
		_free.append(i)
	var m := MultiMeshInstance3D.new()
	m.multimesh = _lumps
	m.material_override = Look.built()
	m.custom_aabb = AABB(Vector3(0, -4, 0), Vector3(160, 14, 112))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # thousands, all ankle high
	add_child(m)


func _tile_lumps(tile: int) -> void:
	var g: Ground = site.ground
	var i0 := tile / Ground.TX * Ground.TILE * Ground.NX + tile % Ground.TX * Ground.TILE
	for dz in Ground.TILE:
		for i in range(i0 + dz * Ground.NX, i0 + dz * Ground.NX + Ground.TILE):
			var deep := g.rub[i]
			var has := _slot.has(i)
			if deep < 0.1:
				if has:
					_lumps.set_instance_transform(_slot[i], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(80, -20, 50)))
					_free.append(_slot[i])
					_slot.erase(i)
				continue
			if not has:
				if _free.is_empty() or (deep < 0.25 and i % 3 != 0):
					continue
				_slot[i] = _free.pop_back()
			var r := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
			var q := fposmod(sin(i * 78.233) * 12543.123, 1.0)
			var size := (0.55 + 0.6 * r) * clampf(0.55 + deep * 0.5, 0.6, 1.15)
			var at := Vector3((i % Ground.NX + 0.2 + 0.6 * r) * Ground.CELL, _tops[i] - 0.03, (i / Ground.NX + 0.2 + 0.6 * q) * Ground.CELL)
			_lumps.set_instance_transform(_slot[i], Transform3D(Basis(Vector3.UP, r * TAU * 3.0).scaled(Vector3(size, size * (0.7 + 0.6 * q), size)), at))


# --- the river and beyond ----------------------------------------------------------------------------

func _sheet(size: float, centre: Vector2, height: Texture2D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(size, size * 0.55)
	m.mesh = p
	m.position = Vector3(centre.x, site.river, centre.y)
	m.material_override = Look.shader("water", {"height_map": height, "noise_map": Look.texture("noise"), "line": site.levee.z + 0.3})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func show_river(level: float) -> void:
	water.position.y = level
	mat.set_shader_parameter("river", level)
	if site.breach != Vector2.INF:
		flood.visible = true
		flood.position.y = minf(level - 0.05, 0.15 + site.flood * 0.12)
		(flood.material_override as ShaderMaterial).set_shader_parameter("spread", Vector3(site.breach.x, site.breach.y, 3.0 + site.flood * site.flood * 1.1))


## The land outside the fence, from the same rule as the land inside it: coarser further out.
func _country() -> void:
	var xs := _steps(0.0, Ground.NX * Ground.CELL, -420.0, 580.0)
	var zs := _steps(0.0, Ground.NZ * Ground.CELL, -260.0, 420.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in zs:
		for x in xs:
			var here: Vector2 = site.lie(x, z)
			var h := here.x
			var away := maxf(maxf(-x, x - 160.0), maxf(-z, z - 112.0))
			# Low hills a long way back, over the river and behind the town.
			h += smoothstep(120.0, 400.0, away) * (16.0 + 14.0 * sin(x * 0.011 + z * 0.004) + 8.0 * sin(x * 0.027 + 1.0)) * (1.0 if z > 20.0 or z < -70.0 else 0.0)
			if z < -40.0:
				h = maxf(h, lerpf(-3.0, 1.2, smoothstep(-42.0, -56.0, z + 6.0 * sin(x * 0.03))) + smoothstep(120.0, 260.0, -z) * (14.0 + 10.0 * sin(x * 0.012)))
			if away <= 0.5:
				h -= 0.25                       # tucked under the site's own ground
			var c := Color(0, 0, 0, 0)
			match int(here.y) if z > -20.0 else 0:
				1: c.r = 1.0
				2: c.g = 1.0
				3: c.b = 1.0
				4: c.a = 1.0
			st.set_color(c)
			st.add_vertex(Vector3(x, h, z))
	var w := xs.size()
	for z in zs.size() - 1:
		for x in w - 1:
			if xs[x] >= 0.9 and xs[x + 1] <= 159.1 and zs[z] >= 0.9 and zs[z + 1] <= 111.1:
				continue
			var i := z * w + x
			for k: int in [i, i + 1, i + w, i + 1, i + w + 1, i + w]:
				st.add_index(k)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Look.shader("land", {
		"ground_colour": Look.texture("ground_colour"), "ground_shape": Look.texture("ground_shape"), "noise_map": Look.texture("noise"),
		"height_map": _height_tex, "loose_map": _loose_tex, "kind_map": _height_tex, "beyond": true,
	})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _steps(a: float, b: float, low: float, high: float) -> PackedFloat32Array:
	var before: Array[float] = []
	var x := a + 1.0
	var step := 2.0
	while x > low:
		before.push_front(x)
		x -= step
		step = minf(step * 1.12, 22.0)
	var out := PackedFloat32Array(before)
	x = a + 3.0
	while x < b - 1.0:
		out.append(x)
		x += 2.0
	x = b - 1.0
	step = 2.0
	while x < high:
		out.append(x)
		x += step
		step = minf(step * 1.12, 22.0)
	return out
