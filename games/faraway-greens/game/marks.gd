extends Node3D
## What's drawn on the world to help you aim: the arc, the landing ring, a putt's line,
## and dots that drift downhill across a green.

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")

const OK := Color(1.0, 1.0, 1.0)
const FAR := Color(1.0, 0.45, 0.3)

var course: Course
var landing := Vector3.ZERO      # where the arc comes down, for the HUD's label

var _line: MeshInstance3D
var _spot: MeshInstance3D
var _slope: MeshInstance3D
var _ring_mat: ShaderMaterial


func _ready() -> void:
	_line = _node(ImmediateMesh.new(), Look.shader("spots"))
	_ring_mat = Look.shader("landing")
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_spot = _node(plane, _ring_mat)
	_slope = _node(ArrayMesh.new(), Look.shader("slope"))


func _node(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## share: how much of the flight to draw. The ring where it lands is always there.
func show_arc(points: PackedVector3Array, too_far: bool, share := 1.0) -> void:
	landing = points[points.size() - 1]
	var c := FAR if too_far else OK
	var mesh := _line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye := cam.global_position
	_quad(mesh, landing, landing, landing, landing, Color(c, 0.0))      # never an empty surface
	for i in range(1, int((points.size() - 1) * share), 2):      # dashes
		var a := points[i]
		var b := points[i + 1]
		var side := (b - a).cross(eye - a).normalized()
		var wa := minf(0.02 + eye.distance_to(a) * 0.0013, 0.2)
		var wb := minf(0.02 + eye.distance_to(b) * 0.0013, 0.2)
		_quad(mesh, a - side * wa, a + side * wa, b + side * wb, b - side * wb, Color(c, 0.85))
	mesh.surface_end()
	_put_spot(landing, c, 2.0)


func show_putt(from: Vector3, to: Vector3, too_far: bool) -> void:
	landing = to
	var c := FAR if too_far else OK
	var mesh := _line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var dir := flat.normalized()
	var side := dir.cross(Vector3.UP) * 0.09
	var s := 0.9
	while s < flat.length() - 0.4:
		var a := from + dir * s
		var b := from + dir * (s + 0.55)
		a = course.on_ground(a.x, a.z, 0.07)
		b = course.on_ground(b.x, b.z, 0.07)
		_quad(mesh, a - side, a + side, b + side, b - side, Color(c, 0.9))
		s += 1.0
	# Always at least one, so the surface is never empty.
	_quad(mesh, to, to, to, to, Color(c, 0.0))
	mesh.surface_end()
	_put_spot(to, c, 0.75)


func _quad(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(v)


func _put_spot(at: Vector3, c: Color, size: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and size > 1.0:
		size = clampf(cam.global_position.distance_to(at) * 0.028, 1.4, 7.0)
	var up := course.normal(at.x, at.z) if at.y > course.surface(at.x, at.z) + 0.1 else Vector3.UP
	_spot.basis = Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * size * 2.0)
	_spot.position = at + up * (0.12 + size * 0.03)
	_ring_mat.set_shader_parameter("colour", c)


## Dots over the green that slide the way a ball would. Built once per putt.
func show_slope(cup: Vector3, on: bool) -> void:
	_slope.visible = on
	if not on:
		return
	var verts := PackedVector3Array()
	var colours := PackedColorArray()
	var flows := PackedVector2Array()
	var corners := PackedVector2Array()
	var gap := 1.5
	for gz in range(-24, 25):
		for gx in range(-24, 25):
			var x := cup.x + gx * gap
			var z := cup.z + gz * gap
			if course.edge(1, x, z) > -0.6 or Vector2(gx, gz).length() < 0.9:
				continue
			var n := course.normal(x, z)
			var steep := Vector2(n.x, n.z).length()
			var c := Color(1, 1, 1).lerp(Color(1.0, 0.85, 0.2), clampf(steep * 14.0, 0.0, 1.0)).lerp(Color(1.0, 0.3, 0.15), clampf(steep * 9.0 - 0.8, 0.0, 1.0))
			c.a = fposmod(gx * 0.37 + gz * 0.61, 1.0)      # so they don't all pulse together
			var at := course.on_ground(x, z, 0.06)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				verts.append(at + Vector3(q.x, 0, q.y) * 0.1)
				colours.append(c)
				flows.append(Vector2(n.x, n.z) * 9.0)
				corners.append(q)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = flows
	var mesh := _slope.mesh as ArrayMesh
	mesh.clear_surfaces()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
