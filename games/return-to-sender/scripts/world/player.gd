extends Node3D
## Stamp (or whoever leads the party), walking the diorama. Movement is on the
## ground plane: x along the path, z for depth. Turning round flips the card
## through edge-on, like a sheet of card stock.

const SPEED := 4.2
const FLIP_TIME := 0.18
const STEP_EVERY := 0.32

## Set by the area: where the player may walk (x, z, width, depth) and what blocks it.
var bounds := Rect2(-10, -2.5, 20, 5)
var blockers: Array = []   # [{"pos": Vector3, "radius": float, "active": bool}]
var frozen := false        # events, menus and transitions
var scripted := false      # an event is moving us: leave the animation alone
## Lets demos and tests drive the player without a controller.
var auto_input := Vector2.ZERO
## Set by the area: its water.gd node (or null) and whether the leader can
## wade. Deep water is a hard edge for anyone who can't; water slows walking.
var water = null
var can_wade := false
## True for a frame after deep water stopped us (the area shows a hint).
var bumped_water := false
## The footstep sound ("wade" while in water; water.gd sets it).
var step_sound := "step"

var card   # a card.gd node
var facing := 1.0
var moving := false

var _flip: Tween
var _step := 0.0
var _step_clock := 0.0


func setup(piece: Node3D) -> void:
	card = piece
	add_child(card)


## Swaps in another robot's card (the leader changed) with a paper flip.
func set_card(piece: Node3D, instant := false) -> void:
	var old = card
	card = piece
	add_child(card)
	card.set_mirrored(facing < 0.0)
	if is_instance_valid(old):
		old.queue_free()
	if instant:
		return
	card.scale.x = 0.0
	if _flip:
		_flip.kill()
	_flip = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip.tween_property(card, "scale:x", 1.0, 0.28)


## Turns to face dir (1 right, -1 left) with the paper flip.
func face(dir: float, instant := false) -> void:
	if dir == 0.0 or (dir == facing and not instant):
		return
	facing = signf(dir)
	if _flip:
		_flip.kill()
	if instant:
		card.scale.x = 1.0
		card.set_mirrored(facing < 0.0)
		return
	var mirrored := facing < 0.0
	_flip = create_tween().set_trans(Tween.TRANS_SINE)
	_flip.tween_property(card, "scale:x", 0.0, FLIP_TIME / 2.0)
	_flip.tween_callback(func(): card.set_mirrored(mirrored))
	_flip.tween_property(card, "scale:x", 1.0, FLIP_TIME / 2.0)


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if not frozen:
		input = auto_input if auto_input != Vector2.ZERO else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	moving = input.length() > 0.1
	if moving:
		var before := position
		var speed: float = SPEED * (water.speed_scale(position) if water != null else 1.0)
		position += Vector3(input.x, 0, input.y) * speed * delta
		# Push out of blockers first, then clamp: the other order lets a big
		# blocker shove Stamp past the edge of the strip and round its back.
		push_out(self, blockers, before)
		position.x = clampf(position.x, bounds.position.x, bounds.end.x)
		position.z = clampf(position.z, bounds.position.y, bounds.end.y)
		if water != null and not can_wade:
			_keep_out_of_deep_water(before)
		if absf(input.x) > 0.1:
			face(signf(input.x))
		_step_clock += delta
		if _step_clock >= STEP_EVERY:
			_step_clock = 0.0
			Audio.sfx(step_sound)
	if not scripted:
		animate(card, moving, delta)


## Deep water stops a non-wader at its edge, sliding along it rather than
## sticking. Already in deep water (an event put us there): walk out freely.
func _keep_out_of_deep_water(before: Vector3) -> void:
	if not water.is_deep(position) or water.is_deep(before):
		return
	bumped_water = true
	var along_x := Vector3(position.x, position.y, before.z)
	var along_z := Vector3(before.x, position.y, position.z)
	if not water.is_deep(along_x):
		position = along_x
	elif not water.is_deep(along_z):
		position = along_z
	else:
		position = before


## Keeps `node` out of every active blocker. A blocker marked "wall" (it
## spans the whole walkable depth) is a hard slab across its width: whoever
## walks into it is put back on the side they came from (`before`), so there's
## no sliding round its back. Returns true if anything pushed.
static func push_out(node: Node3D, list: Array, before: Vector3, walls_only := false) -> bool:
	var pushed := false
	for blocker in list:
		if not blocker.get("active", true):
			continue
		if blocker.get("wall", false):
			var dx: float = node.position.x - blocker.pos.x
			var half: float = blocker.radius
			if absf(dx) < half:
				var side := signf(before.x - blocker.pos.x)
				if side == 0.0:
					side = signf(dx) if dx != 0.0 else 1.0
				node.position.x = blocker.pos.x + side * half
				pushed = true
			continue
		if walls_only:
			continue
		var away: Vector3 = node.position - blocker.pos
		away.y = 0
		var radius: float = blocker.radius
		if away.length() < radius:
			if away.length() < 0.001:
				away = Vector3(1, 0, 0)
			node.position = Vector3(blocker.pos.x, node.position.y, blocker.pos.z) + away.normalized() * radius
			pushed = true
	return pushed


## Walk/idle frames when the art has them; otherwise a unicycle bob and wobble.
static func animate(piece, is_moving: bool, delta: float) -> void:
	if piece.has_anim("walk"):
		piece.play("walk" if is_moving else "idle")
		return
	var t: float = piece.get_meta("bob", 0.0)
	if is_moving:
		t += delta * 14.0
		piece.position.y = absf(sin(t)) * 0.05
		piece.rotation.z = sin(t * 0.5) * 0.05
	else:
		piece.position.y = lerpf(piece.position.y, 0.0, minf(1.0, delta * 10.0))
		piece.rotation.z = lerpf(piece.rotation.z, 0.0, minf(1.0, delta * 10.0))
	piece.set_meta("bob", t)
