extends Camera3D
## Looks down at a point on the ground from the side: moves, turns and zooms, and can follow a
## machine. Kept over the site and above the ground.

const NEAR := 9.0
const FAR := 95.0

var focus := Vector2(84, 58)
var away := 46.0
var turned := 0.0                # radians round
var tilt := 0.62                 # radians down
var follow                       # a machine view, or null
var ground                       # sim/ground.gd
var calm := false

var _focus := Vector2(84, 58)
var _away := 46.0
var _turned := 0.0
var _tilt := 0.62
var _y := 0.0
var _shake := 0.0


func _ready() -> void:
	fov = 42.0
	near = 0.3
	far = 900.0


func move(by: Vector2) -> void:
	follow = null
	focus += by.rotated(-turned)
	focus = focus.clamp(Vector2(2, 14), Vector2(158, 108))


func zoom(k: float) -> void:
	away = clampf(away * k, NEAR, FAR)


func turn(by: Vector2) -> void:
	turned = wrapf(turned + by.x, -PI, PI)
	tilt = clampf(tilt + by.y, 0.16, 1.35)


func shake(much: float) -> void:
	if not calm:
		_shake = minf(_shake + much, 0.5)


func jump() -> void:
	_focus = focus
	_away = away
	_turned = turned
	_tilt = tilt
	step(0.0)


func step(dt: float) -> void:
	if follow != null:
		focus = Vector2(follow.position.x, follow.position.z)
	var k := 1.0 - exp(-dt * 9.0)
	_focus = _focus.lerp(focus, k)
	_away = lerpf(_away, away, k)
	_turned = lerp_angle(_turned, turned, k)
	_tilt = lerpf(_tilt, tilt, k)
	_y = lerpf(_y, ground.height(_focus.x, _focus.y) if ground != null else 0.0, 1.0 - exp(-dt * 4.0))
	var dir := Vector3(sin(_turned) * cos(_tilt), sin(_tilt), cos(_turned) * cos(_tilt))
	var at := Vector3(_focus.x, _y + 1.2, _focus.y)
	var eye := at + dir * _away
	if ground != null:
		eye.y = maxf(eye.y, ground.height(eye.x, eye.z) + 1.2)
	_shake = maxf(_shake - dt * 1.4, 0.0)
	var jolt := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake * _shake * 1.6
	look_at_from_position(eye + jolt, at + jolt, Vector3.UP)
