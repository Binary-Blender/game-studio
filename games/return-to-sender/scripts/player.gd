extends Node3D
## Stamp, walking the diorama. Movement is on the ground plane (x along the
## path, z for depth). Turning round flips the cutout through edge-on, like a
## sheet of card.

const Cutout := preload("res://scripts/cutout.gd")

const SPEED := 4.2
const FLIP_TIME := 0.18

## Set by the world: where Stamp may walk (x, z, width, depth) and what blocks it.
var bounds := Rect2(-14, -2.5, 38, 5)
var blockers: Array = []   # [{"pos": Vector3, "radius": float}]
var frozen := false        # true while talking
## Lets the demo/test mode drive Stamp without a controller.
var auto_input := Vector2.ZERO

var card: MeshInstance3D
var _facing := 1.0
var _flip: Tween
var _step := 0.0


func setup(piece: MeshInstance3D) -> void:
	card = piece
	add_child(card)


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if not frozen:
		input = auto_input if auto_input != Vector2.ZERO else Input.get_vector("move_left", "move_right", "move_up", "move_down")

	position += Vector3(input.x, 0, input.y) * SPEED * delta
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)
	for blocker in blockers:
		var away: Vector3 = position - blocker.pos
		away.y = 0
		if away.length() < blocker.radius:
			position = blocker.pos + away.normalized() * blocker.radius + Vector3(0, position.y, 0)

	if absf(input.x) > 0.1 and signf(input.x) != _facing:
		_facing = signf(input.x)
		if _flip:
			_flip.kill()
		# Squash to edge-on, swap sides, open back up.
		_flip = create_tween().set_trans(Tween.TRANS_SINE)
		_flip.tween_property(card, "scale:x", 0.0, FLIP_TIME / 2.0)
		var mirrored := _facing < 0.0
		_flip.tween_callback(func(): Cutout.set_mirrored(card, mirrored))
		_flip.tween_property(card, "scale:x", 1.0, FLIP_TIME / 2.0)

	# A unicycle bob and wobble while moving; settle when still.
	if input.length() > 0.1:
		_step += delta * 14.0
		card.position.y = absf(sin(_step)) * 0.05
		card.rotation.z = sin(_step * 0.5) * 0.05
	else:
		card.position.y = lerpf(card.position.y, 0.0, delta * 10.0)
		card.rotation.z = lerpf(card.rotation.z, 0.0, delta * 10.0)
