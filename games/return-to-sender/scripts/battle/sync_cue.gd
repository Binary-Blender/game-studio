extends Control
## Sync: the timed-press cues. ring() for hits and guards (press when the
## closing ring meets the circle), aim() for Howie's broken targeting (stop a
## jittering reticle in a small zone), mash() for button-mash moves. Each
## returns "perfect", "good" or "miss".

signal _done(result: String)

const PAPER := Color("ece2cb")
const INK := Color("201a15")
const ACCENT := Color("e0812f")
const GOLD := Color("ffd25e")
const RING_START := 150.0
const RING_TARGET := 44.0

var auto := false        # demo: resolves itself, mostly well
var fast := false        # tests: resolves at once
var forced := ""         # tests: always this result ("mixed": a random spread)
var window := 1.0        # >1 widens the timing windows (chips)
var aim_window := 1.0    # >1 widens the aim zone (Lock-On chip)
var hint := ""           # tutorial text under the cue

var _mode := ""
var _t := 0.0
var _dur := 0.8
var _center := Vector2.ZERO
var _guard := false
var _auto_at := -1.0
var _auto_result := ""
var _aim_target := 0.5
var _aim_x := 0.5
var _meter := 0.0
var _font := SystemFont.new()


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	_font.font_weight = 700


func active() -> bool:
	return _mode != ""


## A closing ring around `at` (screen position). guard = this is a block.
func ring(at: Vector2, duration := 0.75, guard := false) -> String:
	return await _start("ring", at, duration, guard)


func aim() -> String:
	return await _start("aim", Vector2.ZERO, 2.8, false)


func mash() -> String:
	return await _start("mash", Vector2.ZERO, 1.8, false)


func _start(mode: String, at: Vector2, duration: float, guard: bool) -> String:
	_mode = mode
	_center = at
	_dur = duration
	_guard = guard
	_t = 0.0
	_meter = 0.0
	_auto_at = -1.0
	_aim_target = randf_range(0.22, 0.78)
	if forced == "mixed":
		# Balance runs: a young player's spread of presses.
		var r := randf()
		_finish.call_deferred("perfect" if r < 0.3 else ("good" if r < 0.75 else "miss"))
	elif forced != "" or fast:
		_finish.call_deferred(forced if forced != "" else "good")
	elif auto:
		var roll := randf()
		_auto_result = "perfect" if roll < 0.62 else ("good" if roll < 0.88 else "miss")
		match mode:
			"ring":
				_auto_at = _dur + randf_range(-0.03, 0.03) if _auto_result != "miss" else _dur + 0.25
			"aim":
				_auto_at = randf_range(1.0, 1.9)
			"mash":
				_auto_at = _dur
	queue_redraw()
	var result: String = await _done
	return result


func _finish(result: String) -> void:
	if _mode == "":
		return
	_mode = ""
	queue_redraw()
	_done.emit(result)


func _process(delta: float) -> void:
	if _mode == "":
		return
	_t += delta
	match _mode:
		"ring":
			if _t > _dur + 0.2 * window and not auto:
				_finish("miss")
				return
		"aim":
			_aim_x = _aim_pos(_t)
			if auto and _t >= _auto_at - 0.25:
				var off := 0.0 if _auto_result == "perfect" else (0.04 if _auto_result == "good" else 0.2)
				_aim_x = lerpf(_aim_x, _aim_target + off, clampf((_t - _auto_at + 0.25) * 6.0, 0, 1))
			if _t > _dur and not auto:
				_finish("miss")
				return
		"mash":
			if auto:
				var goal := 0.95 if _auto_result == "perfect" else (0.65 if _auto_result == "good" else 0.3)
				_meter = lerpf(_meter, goal, delta * 3.0)
			else:
				_meter = maxf(0.0, _meter - 0.3 * delta)
				if _t > _dur:
					_finish("perfect" if _meter >= 0.85 else ("good" if _meter >= 0.5 else "miss"))
					return
	if auto and _auto_at >= 0.0 and _t >= _auto_at:
		_auto_at = -1.0
		_finish(_auto_result)
		return
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _mode == "" or auto or forced != "" or fast:
		return
	var pressed := event.is_action_pressed("ui_accept")
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		pressed = true
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	match _mode:
		"ring":
			var err := absf(_t - _dur)
			if err <= 0.065 * window:
				_finish("perfect")
			elif err <= 0.16 * window:
				_finish("good")
			else:
				_finish("miss")   # no spamming: an early press is a miss
		"aim":
			var d := absf(_aim_x - _aim_target)
			if d <= 0.025 * aim_window:
				_finish("perfect")
			elif d <= 0.065 * aim_window:
				_finish("good")
			else:
				_finish("miss")
		"mash":
			_meter = minf(1.0, _meter + 0.085)


## Howie's reticle: never still, never quite where he meant it.
func _aim_pos(t: float) -> float:
	var x := 0.5 + 0.42 * sin(t * 3.1) * cos(t * 1.3 + 0.5) + 0.07 * sin(t * 11.0)
	return clampf(x, 0.0, 1.0)


func _draw() -> void:
	# The viewport, not this Control's size: that can lag a frame behind and
	# pushed the meters off the left edge.
	var view := get_viewport_rect().size
	match _mode:
		"ring":
			var p := clampf(_t / _dur, 0.0, 1.4)
			var r := maxf(RING_TARGET * 0.5, lerpf(RING_START, RING_TARGET, p))
			var near := absf(_t - _dur) <= 0.16 * window
			draw_circle(_center, RING_TARGET, Color(INK, 0.35))
			draw_arc(_center, RING_TARGET, 0, TAU, 48, INK, 9, true)
			draw_arc(_center, RING_TARGET, 0, TAU, 48, PAPER, 5, true)
			draw_arc(_center, r, 0, TAU, 64, INK, 8, true)
			draw_arc(_center, r, 0, TAU, 64, GOLD if near else ACCENT, 5, true)
			_text(_center + Vector2(0, -RING_TARGET - 18), "GUARD!" if _guard else "SYNC!", 26, PAPER)
		"aim":
			var bar := Rect2(view.x / 2.0 - 280, 150, 560, 40)
			draw_rect(bar.grow(4), INK)
			draw_rect(bar, PAPER)
			var zone_good := 0.065 * aim_window * bar.size.x
			var zone_perfect := 0.025 * aim_window * bar.size.x
			var cx := bar.position.x + _aim_target * bar.size.x
			draw_rect(Rect2(cx - zone_good, bar.position.y, zone_good * 2, bar.size.y), Color(ACCENT, 0.55))
			draw_rect(Rect2(cx - zone_perfect, bar.position.y, zone_perfect * 2, bar.size.y), GOLD)
			var rx := bar.position.x + _aim_x * bar.size.x
			draw_line(Vector2(rx, bar.position.y - 14), Vector2(rx, bar.end.y + 14), INK, 5)
			draw_arc(Vector2(rx, bar.get_center().y), 13, 0, TAU, 24, Color("c0392b"), 3, true)
			_text(Vector2(view.x / 2.0, 132), "AIM!  (targeting array: DAMAGED)", 24, PAPER)
		"mash":
			var bar := Rect2(view.x / 2.0 - 220, 150, 440, 36)
			draw_rect(bar.grow(4), INK)
			draw_rect(bar, Color(PAPER, 0.85))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * _meter, bar.size.y)), GOLD if _meter >= 0.85 else ACCENT)
			draw_line(Vector2(bar.position.x + bar.size.x * 0.85, bar.position.y), Vector2(bar.position.x + bar.size.x * 0.85, bar.end.y), INK, 3)
			var jitter := Vector2(randf_range(-3, 3), randf_range(-3, 3))
			_text(Vector2(view.x / 2.0, 132) + jitter, "MASH!", 32, PAPER)
	if _mode != "" and hint != "":
		_text(Vector2(view.x / 2.0, view.y * 0.5), hint, 22, PAPER)


func _text(center: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := center - Vector2(width / 2.0, -font_size * 0.35)
	for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
		draw_string(_font, pos + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
