extends Node3D
## The golfer. Stands to the ball and steps through a swing: 0 is the address, 1 the top of
## the backswing, 2 the ball, 3 the finish. play.gd says how far along the swing is, so the arms
## rise with the bar. The poses come from art_src/make_golfer.py.
##
## The ball is this node's origin and +X the way it will go.

const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")

const TALL := 4.1                 # the course is oversized: so is whoever plays it
const REACH := 3.3               # from the ball to between the feet
const FRAMES := 61                # in each style: drive, iron, putt
const STEP := 20.0                # frames from one moment to the next
const CLUBS := ["driver", "iron", "wedge", "putter"]
const CLOTHES := {
	"skin": {"albedo_map": "golfer_skin", "tint": Color(0.93, 0.84, 0.78), "rough": 0.62, "shine": 0.3, "skin": 1.0},
	"shirt": {"tint": Color(0.11, 0.42, 0.45), "creases": 0.25, "crease_scale": 1.3, "rough": 0.92, "shine": 0.1, "sheen": 0.2},
	"trousers": {"tint": Color(0.13, 0.16, 0.21), "creases": 0.22, "crease_scale": 1.2, "rough": 0.95, "shine": 0.06, "sheen": 0.1},
	"belt": {"tint": Color(0.84, 0.84, 0.82), "rough": 0.45, "shine": 0.5},
	"shoes": {"albedo_map": "golfer_shoes", "tint": Color(1.0, 1.0, 1.0), "rough": 0.5},
	"cap": {"tint": Color(0.86, 0.87, 0.88), "creases": 0.15, "crease_scale": 6.0, "rough": 0.85, "sheen": 0.1},
	"hair": {"albedo_map": "golfer_hair", "tint": Color(1.5, 1.05, 0.75), "rough": 0.8, "shine": 0.2, "cut": 0.45},
	"brows": {"albedo_map": "golfer_brows", "tint": Color(1.2, 0.9, 0.7), "rough": 0.8, "cut": 0.3},
	"eyes": {"albedo_map": "golfer_eyes", "rough": 0.1, "shine": 0.7},
	"glove": {"tint": Color(0.88, 0.88, 0.87), "creases": 0.3, "crease_scale": 3.0, "rough": 0.6},
	"grip": {"tint": Color(0.02, 0.02, 0.022), "rough": 0.75},
	"steel": {"tint": Color(0.7, 0.71, 0.73), "rough": 0.25, "metal": 1.0},
	"paint": {"tint": Color(0.05, 0.05, 0.06), "rough": 0.18, "shine": 0.8},
}

var at := 0.0                     # where in the swing the pose is
var _skeleton: Skeleton3D
var _clubs: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _moves: Array[PackedVector3Array] = []      # frame: a place for each bone
var _turns: Array[Array] = []                   # frame: a turn for each bone
var _style := 0
var _from := -1.0                 # a short backswing comes down from here instead of the top
var _join := 1.0
var _fade := 1.0
var _time := 0.0


func _ready() -> void:
	var scene: Node3D = (load("res://assets/models/golfer.glb") as PackedScene).instantiate()
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	var made := {}
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if CLUBS.has(String(m.name)):
			_clubs.append(m)
		m.extra_cull_margin = 2.0
		for i in m.mesh.get_surface_count():
			var part := m.mesh.surface_get_material(i).resource_name.get_slice(".", 0)
			if not made.has(part):
				made[part] = _cloth(part)
			m.set_surface_override_material(i, made[part])
	_clubs.sort_custom(func(a: Node, b: Node) -> bool: return CLUBS.find(String(a.name)) < CLUBS.find(String(b.name)))
	_read(scene.find_children("*", "AnimationPlayer", true, false)[0])
	take(Defs.DRIVER)


func _cloth(part: String) -> ShaderMaterial:
	var given: Dictionary = CLOTHES[part].duplicate()
	if given.has("albedo_map"):
		given.albedo_map = Look.texture(given.albedo_map)
	given.facing_map = Look.texture("cloth_facing")
	var m := Look.shader("person", given)
	_mats.append(m)
	return m


## Copies the poses out of the animation, so a swing can run at any pace and blend.
func _read(player: AnimationPlayer) -> void:
	var list := player.get_animation_list()
	var film := player.get_animation(list[list.size() - 1])
	var bones := _skeleton.get_bone_count()
	for f in FRAMES * 3:
		var places := PackedVector3Array()
		var turns := []
		for b in bones:
			var rest := _skeleton.get_bone_rest(b)
			places.append(rest.origin)
			turns.append(rest.basis.get_rotation_quaternion())
		_moves.append(places)
		_turns.append(turns)
	for track in film.get_track_count():
		var b := _skeleton.find_bone(String(film.track_get_path(track)).get_slice(":", 1))
		if b < 0:
			continue
		for f in FRAMES * 3:
			match film.track_get_type(track):
				Animation.TYPE_POSITION_3D: _moves[f][b] = film.position_track_interpolate(track, f / 30.0)
				Animation.TYPE_ROTATION_3D: _turns[f][b] = film.rotation_track_interpolate(track, f / 30.0)
	player.queue_free()


func take(club: int) -> void:
	_style = [0, 1, 1, 2][club]
	for i in _clubs.size():
		_clubs[i].visible = i == club
	_from = -1.0


## Stands to a ball resting at `ball`, about to go along `dir`. The feet follow the slope: the
## golfer is skewed to it, not tipped over.
func stand(ball: Vector3, dir: Vector3, up: Vector3) -> void:
	var side := dir.cross(Vector3.UP)
	var rise := Vector2(-up.dot(dir), -up.dot(side)) / maxf(up.y, 0.3)
	rise = rise.limit_length(0.45)
	position = ball - Vector3(0, Defs.BALL_R, 0)
	basis = Basis(dir + Vector3.UP * rise.x, Vector3.UP, side + Vector3.UP * rise.y) * Basis.from_scale(Vector3.ONE * TALL)


## A swing that only went back to `m` comes down from there.
func start_down(m: float) -> void:
	_from = clampf(m, 0.0, 1.0)
	_join = 1.0
	var best := 1e9
	var hand := _skeleton.find_bone("club")
	var a := _frame(_from)
	for i in 21:
		var b := _style * FRAMES + 20 + i
		var off: float = _moves[a][hand].distance_to(_moves[b][hand]) + (_turns[a][hand] as Quaternion).angle_to(_turns[b][hand]) * 0.5
		if off < best:
			best = off
			_join = 1.0 + i / STEP


## How far down it is, 0 at the top of this swing and 1 at the ball.
func down(share: float) -> void:
	if _from < 0.0:
		start_down(at)
	var u := lerpf(_join, 2.0, share)
	var blend := 1.0 - smoothstep(0.0, 0.45, share)
	_pose(u, _from, blend)


func to(u: float) -> void:
	_pose(u, 0.0, 0.0)


func _frame(u: float) -> int:
	return _style * FRAMES + clampi(roundi(u * STEP), 0, FRAMES - 1)


func _pose(u: float, other: float, blend: float) -> void:
	at = u
	var f := clampf(u * STEP, 0.0, FRAMES - 1.0)
	var a := _style * FRAMES + int(f)
	var b := mini(a + 1, _style * FRAMES + FRAMES - 1)
	var k := f - int(f)
	var c := _frame(other)
	for i in _skeleton.get_bone_count():
		var place := _moves[a][i].lerp(_moves[b][i], k)
		var turn := (_turns[a][i] as Quaternion).slerp(_turns[b][i], k)
		if blend > 0.0:
			place = place.lerp(_moves[c][i], blend)
			turn = turn.slerp(_turns[c][i], blend)
		_skeleton.set_bone_pose_position(i, place)
		_skeleton.set_bone_pose_rotation(i, turn)


## Breathing, and a small waggle of the club, while the player thinks.
func idle(delta: float) -> void:
	_time += delta
	var waggle := maxf(0.0, sin(_time * 1.1)) * 0.035 + sin(_time * 1.7) * 0.004 + 0.004
	to(move_toward(at if at < 1.0 else 0.0, waggle, delta * 1.5))


## Thins the golfer out while they'd be in the way.
func thin(wanted: float, delta: float) -> void:
	var next := move_toward(_fade, wanted, delta * 4.0)
	if next != _fade:
		_fade = next
		for m in _mats:
			m.set_shader_parameter("fade", _fade)


## Is this spot on the screen covered by the golfer?
func covers(camera: Camera3D, spot: Vector2) -> bool:
	var feet := global_transform * Vector3(-0.1, 0.0, -0.85)
	var top := global_transform * Vector3(-0.1, 1.8, -0.6)
	if camera.is_position_behind(feet) or camera.is_position_behind(top):
		return false
	var a := camera.unproject_position(feet)
	var b := camera.unproject_position(top)
	var near := Geometry2D.get_closest_point_to_segment(spot, a, b)
	return near.distance_to(spot) < absf(a.y - b.y) * 0.24


## Where the club in hand is, as points: its head, and its grip. For tests.
func club_points() -> Dictionary:
	var out := {"head": PackedVector3Array(), "grip": PackedVector3Array()}
	var place := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("club"))
	for m in _clubs:
		if not m.visible:
			continue
		var bind := Transform3D()
		for i in m.skin.get_bind_count():
			if m.skin.get_bind_name(i) == &"club" or m.skin.get_bind_bone(i) == _skeleton.find_bone("club"):
				bind = m.skin.get_bind_pose(i)
		var all := PackedVector3Array()
		for i in m.mesh.get_surface_count():
			all.append_array(m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var butt := bind.affine_inverse().origin
		var far := 0.0
		for v in all:
			far = maxf(far, v.distance_to(butt))
		for v in all:
			var d := v.distance_to(butt)
			if d > far - 0.09:
				out.head.append(place * bind * v)
			elif d < 0.2:
				out.grip.append(place * bind * v)
	return out
