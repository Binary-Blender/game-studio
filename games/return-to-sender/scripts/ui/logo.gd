extends Control
## The title logo: a cream postal label with RETURN TO SENDER rubber-stamped
## across it in rust ink, and a Depot Seven postmark with cancellation waves.

const UI := preload("res://scripts/ui/theme.gd")
const SIZE := Vector2(660, 280)


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	rotation_degrees = -2.5
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var bold := UI.bold()
	var plain := UI.font()
	var card := Rect2(Vector2.ZERO, SIZE)
	draw_rect(Rect2(card.position + Vector2(9, 11), card.size), UI.SHADOW)
	draw_rect(card, UI.PAPER)
	draw_rect(card, UI.INK, false, 4.0)
	# Perforated stamp edge, inked as dots just inside the border.
	for x in range(18, int(SIZE.x) - 10, 22):
		draw_circle(Vector2(x, 10), 3.0, UI.PAPER_DARK)
		draw_circle(Vector2(x, SIZE.y - 10), 3.0, UI.PAPER_DARK)

	# The rubber stamp: double rust frame and the words, inked unevenly.
	var stamp := Rect2(30, 34, 430, 196)
	draw_rect(stamp, UI.RUST, false, 4.0)
	draw_rect(stamp.grow(-9), UI.RUST, false, 1.6)
	draw_string(bold, Vector2(52, 102), "RETURN TO", HORIZONTAL_ALIGNMENT_LEFT, -1, 50, UI.RUST)
	draw_string(bold, Vector2(48, 200), "SENDER", HORIZONTAL_ALIGNMENT_LEFT, -1, 104, UI.RUST)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 260:   # where the ink didn't take
		var p := Vector2(rng.randf_range(stamp.position.x, stamp.end.x), rng.randf_range(stamp.position.y, stamp.end.y))
		draw_circle(p, rng.randf_range(0.6, 2.2), Color(UI.PAPER, rng.randf_range(0.5, 0.95)))

	# Postmark.
	var centre := Vector2(560, 104)
	draw_arc(centre, 64, 0, TAU, 64, Color(UI.INK, 0.8), 3.0, true)
	draw_arc(centre, 52, 0, TAU, 64, Color(UI.INK, 0.8), 1.5, true)
	_centred(bold, "DEPOT 7", centre + Vector2(0, -2), 20)
	_centred(plain, "EVAC DAY", centre + Vector2(0, 20), 13)
	for row in 4:
		var pts := PackedVector2Array()
		for i in 40:
			var x := 470.0 + i * 4.6
			pts.append(Vector2(x, 186.0 + row * 13.0 + sin(i * 0.55 + row) * 4.0))
		draw_polyline(pts, Color(UI.INK, 0.7), 2.0, true)

	draw_string(plain, Vector2(34, 262), "One last delivery. Forty years late.", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.INK)


func _centred(font: Font, text: String, at: Vector2, font_size: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, at - Vector2(w / 2.0, -font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(UI.INK, 0.85))
