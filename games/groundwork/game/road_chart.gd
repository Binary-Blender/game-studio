extends Control
## The road from the side, a bar for every metre from the highway to the village: how far it's up
## to level, grey where only rubble is down and green where it's gravel and ready to drive on.

const Ui := preload("res://game/ui.gd")

const RUBBLE := Color(0.66, 0.63, 0.58)

var site
var _shown := PackedFloat32Array()


func _ready() -> void:
	custom_minimum_size = Vector2(440, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	if site == null:
		return
	var road = site.goal
	if _shown.size() != road.sections.size():
		_shown.resize(road.sections.size())
	for i in _shown.size():
		var up: float = clampf((road.sections[i] - road.bed) / (road.height - road.bed), 0.0, 1.0)
		_shown[i] = lerpf(_shown[i], 1.0 if road.done(i) else up, 1.0 - exp(-dt * 5.0))
	queue_redraw()


func _draw() -> void:
	if site == null or _shown.is_empty():
		return
	var w := size.x / _shown.size()
	var top := 26.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	var words := Ui.Look.font(false)
	var px := Ui.size(18)
	draw_string(words, Vector2(6, 19), "Highway", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.SOFT)
	draw_string(words, Vector2(0, 19), "Village", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6, px, Ui.SOFT)
	var key := "Rubble underneath     Gravel on top"
	var wide := words.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := (size.x - wide) * 0.5
	draw_string(words, Vector2(x, 19), "Rubble underneath", HORIZONTAL_ALIGNMENT_LEFT, -1, px, RUBBLE)
	draw_string(words, Vector2(x, 19), "Gravel on top", HORIZONTAL_ALIGNMENT_RIGHT, wide, px, Ui.GOOD)
	for i in _shown.size():
		var c: Color = Ui.GOOD if site.goal.done(i) else (RUBBLE if site.goal.based(i) else Ui.ORANGE)
		var h := maxf(_shown[i], 0.04) * (size.y - top - 4.0)
		draw_rect(Rect2(i * w + 1.0, size.y - h, w - 2.0, h), Color(c, 0.92))
	for k in range(0, int(size.x), 12):
		draw_line(Vector2(k, top + 2), Vector2(k + 6, top + 2), Ui.PAPER, 2.0)
