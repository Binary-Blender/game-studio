extends Node3D
## A party member trailing the leader along the path they actually walked
## (the area's trail), so the party snakes round obstacles like a conga line.

const Player := preload("res://scripts/world/player.gd")
const SPACING := 1.15
const SPEED := 5.5
const FLIP_TIME := 0.18

var robot_id := ""
var index := 0            # 0 = right behind the leader
## How far back along the trail this follower walks; the area sets it from the
## card widths so big robots don't stand on small ones.
var distance := SPACING
var area   # the area node (area.gd)
var card   # a card.gd node
var facing := 1.0
var scripted := false
var _flip: Tween


func setup(id: String, piece: Node3D, slot: int, owner_area) -> void:
	robot_id = id
	index = slot
	area = owner_area
	card = piece
	add_child(card)


func face(dir: float) -> void:
	if dir == 0.0 or signf(dir) == facing:
		return
	facing = signf(dir)
	var mirrored := facing < 0.0
	if _flip:
		_flip.kill()
	_flip = create_tween().set_trans(Tween.TRANS_SINE)
	_flip.tween_property(card, "scale:x", 0.0, FLIP_TIME / 2.0)
	_flip.tween_callback(func(): card.set_mirrored(mirrored))
	_flip.tween_property(card, "scale:x", 1.0, FLIP_TIME / 2.0)


func _physics_process(delta: float) -> void:
	if scripted:
		return
	var target: Vector3 = area.trail_point(distance)
	var to := target - position
	to.y = 0
	var moving := to.length() > 0.06
	if moving:
		var before := position
		var step := minf(to.length(), maxf(SPEED, to.length() * 4.0) * delta)
		position += to.normalized() * step
		if absf(to.x) > 0.03:
			face(signf(to.x))
		# Walls stop followers too; when the leader has flat-packed through one,
		# the follower pops through after them like a card turned over.
		if Player.push_out(self, area.blockers, before, true) and to.length() > 1.5:
			position = target
			card.scale = Vector3(1, 0.05, 1)
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(card, "scale", Vector3.ONE, 0.25)
	Player.animate(card, moving, delta)
