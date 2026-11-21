extends Control
## A red flash for taking damage in the field (a mine, a shell): a quick red
## wash over the screen with a deeper red at the edges, fading in about 0.7 s.
## The HUD owns one and calls play() from its flash_damage(). With screen
## shake turned off in Settings it is gentler (half as strong, no wash).
##
##   var flash := DamageFlash.new(); hud.add_child(flash); flash.play()

const Settings := preload("res://scripts/ui/settings.gd")
const RED := Color(0.78, 0.07, 0.04)

var _wash: ColorRect
var _edge: TextureRect
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash = ColorRect.new()
	_wash.color = RED
	_wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wash)
	var gradient := Gradient.new()
	gradient.set_offset(0, 0.45)
	gradient.set_color(0, Color(RED, 0.0))
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(RED.darkened(0.35), 0.95))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.08, 1.08)
	tex.width = 128
	tex.height = 72
	_edge = TextureRect.new()
	_edge.texture = tex
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge)
	visible = false


## strength 0..1. Calling again while it fades restarts it.
func play(strength := 1.0) -> void:
	var gentle := not bool(Settings.value("screen_shake"))
	var s := clampf(strength, 0.0, 1.0) * (0.5 if gentle else 1.0)
	if _tween:
		_tween.kill()
	visible = true
	_wash.color.a = 0.0 if gentle else 0.38 * s
	_edge.modulate.a = s
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(0.08)
	_tween.tween_property(self, "modulate:a", 0.0, 0.6 if not gentle else 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(hide)


## True while it is on screen (tests).
func is_showing() -> bool:
	return visible and modulate.a > 0.01
