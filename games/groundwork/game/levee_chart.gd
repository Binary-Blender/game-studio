extends Control
## The levee seen from the river: every metre of the gap as a bar, the height it should be as a
## line, and the river coming up behind.

const Ui := preload("res://game/ui.gd")

var site
var _shown := PackedFloat32Array()


func _ready() -> void:
	custom_minimum_size = Vector2(400, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	if site == null:
		return
	if _shown.size() != site.levee.sections.size():
		_shown.resize(site.levee.sections.size())
	for i in _shown.size():
		_shown[i] = lerpf(_shown[i], site.levee.sections[i], 1.0 - exp(-dt * 5.0))
	queue_redraw()


func _draw() -> void:
	if site == null or _shown.is_empty():
		return
	var top := 2.15                              # metres shown over the ground
	var low := -0.35
	var y := func(h: float) -> float: return size.y * (1.0 - (h - low) / (top - low))
	var w := size.x / _shown.size()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	var level: float = clampf(site.river, low, top)
	draw_rect(Rect2(0, y.call(level), size.x, size.y - y.call(level)), Color(Ui.WATER, 0.35))
	for i in _shown.size():
		var h := _shown[i]
		var danger: bool = site.river > h - 0.25 and site.river > -0.4
		var c := Ui.GOOD if h > site.levee.height - 0.17 else (Ui.BAD if danger else Ui.ORANGE)
		draw_rect(Rect2(i * w + 1.5, y.call(maxf(h, 0.04)), w - 3.0, y.call(low) - y.call(maxf(h, 0.04))), Color(c, 0.92))
	var goal: float = y.call(site.levee.height)
	for k in range(0, int(size.x), 12):
		draw_line(Vector2(k, goal), Vector2(k + 6, goal), Ui.PAPER, 2.0)
	draw_line(Vector2(0, y.call(level)), Vector2(size.x, y.call(level)), Ui.WATER, 3.0)
