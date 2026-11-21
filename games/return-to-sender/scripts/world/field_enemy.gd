extends Node3D
## A wandering enemy on the field. Patrols around home, spots Stamp, hops with a
## "!" and gives chase (a little slower than Stamp, so it can be outrun), then
## gives up and wanders home. The area starts the battle on contact.

const Player := preload("res://scripts/world/player.gd")
const TOUCH := 0.85
const FLIP_TIME := 0.16

var data := {}
var card   # a card.gd node
var home := Vector3.ZERO
var patrol := 2.5
var speed := 1.4
var chase_speed := 3.2
var sight := 4.5
var state := "patrol"     # patrol | alert | chase | return
var facing := 1.0
## Set by the area: the walkable strip and the blockers enemies respect too.
var bounds := Rect2(-1000, -1000, 2000, 2000)
var blockers: Array = []
## Set by the area: its water.gd node. Enemies keep out of deep water unless
## they live in it (their home is in a deep zone).
var water = null
var aquatic := false

var _dir := 1.0
var _alert_clock := 0.0
var _alert: Label3D
var _flip: Tween


func setup(entry: Dictionary, piece: Node3D) -> void:
	data = entry
	card = piece
	add_child(card)
	patrol = float(entry.get("patrol", 2.5))
	speed = float(entry.get("speed", 1.4))
	chase_speed = float(entry.get("chase_speed", 3.2))
	sight = float(entry.get("sight", 4.5))
	_alert = Label3D.new()
	_alert.text = "!"
	_alert.font_size = 96
	_alert.outline_size = 18
	_alert.modulate = Color("ffcf4a")
	_alert.outline_modulate = Color("201a15")
	_alert.pixel_size = 0.006
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.no_depth_test = true
	_alert.visible = false
	add_child(_alert)


func _ready() -> void:
	home = position
	aquatic = water != null and water.is_deep(home)
	_alert.position = Vector3(0, card.height + 0.35, 0)


## Steps the enemy. Returns true when it touches the target this frame.
func update(delta: float, target: Vector3, can_chase: bool) -> bool:
	var to_target := target - position
	to_target.y = 0
	var dist := to_target.length()
	var velocity := Vector3.ZERO
	match state:
		"patrol":
			var goal := home.x + _dir * patrol
			if absf(goal - position.x) < 0.1 or patrol <= 0.0:
				_dir = -_dir
			elif patrol > 0.0:
				velocity = Vector3(signf(goal - position.x) * speed, 0, 0)
			if can_chase and dist < sight:
				state = "alert"
				_alert_clock = 0.45
				_alert.visible = true
		"alert":
			_alert_clock -= delta
			card.position.y = absf(sin(_alert_clock * 14.0)) * 0.18
			face(signf(to_target.x))
			if _alert_clock <= 0.0:
				card.position.y = 0.0
				_alert.visible = false
				state = "chase"
		"chase":
			velocity = to_target.normalized() * chase_speed
			if dist > sight * 2.0 or not can_chase:
				state = "return"
		"return":
			var back := home - position
			back.y = 0
			if back.length() < 0.2:
				state = "patrol"
			else:
				velocity = back.normalized() * speed * 1.5
			if can_chase and dist < sight * 0.6:
				state = "alert"
				_alert_clock = 0.3
				_alert.visible = true
	var before := position
	position += velocity * delta
	Player.push_out(self, blockers, before)
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)
	if water != null and not aquatic and water.is_deep(position) and not water.is_deep(before):
		position = before
	if absf(velocity.x) > 0.05:
		face(signf(velocity.x))
	Player.animate(card, velocity.length() > 0.05, delta)
	return can_chase and dist < TOUCH


## Sends it home without chasing (after a fled or scripted-lost battle).
func calm() -> void:
	state = "return"
	_alert.visible = false
	card.position.y = 0.0


func face(dir: float) -> void:
	if dir == 0.0 or dir == facing:
		return
	facing = dir
	var mirrored := facing < 0.0
	if _flip:
		_flip.kill()
	_flip = create_tween().set_trans(Tween.TRANS_SINE)
	_flip.tween_property(card, "scale:x", 0.0, FLIP_TIME / 2.0)
	_flip.tween_callback(func(): card.set_mirrored(mirrored))
	_flip.tween_property(card, "scale:x", 1.0, FLIP_TIME / 2.0)
