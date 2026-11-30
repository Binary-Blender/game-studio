extends Control
## Everything drawn flat over the 3D room: health bars, damage and repair numbers,
## shot tracers, ability pulses, the move marker, the aim preview while an ability is
## being aimed, and a hover card saying what a robot is doing and why.

const Unit := preload("res://scripts/sim/unit.gd")
const Data := preload("res://scripts/data.gd")

const CREW := Color(0.36, 0.88, 0.83)
const ENEMY := Color(1.0, 0.5, 0.25)
const REPAIR := Color(0.55, 1.0, 0.55)

var world
var sim
## the game, for where the mouse is (tests and demo frames can pretend)
var game
## set by the game: {"ability": id, "unit": Unit} while aiming, else {}
var aiming := {}
var _floats: Array = []   # {at: Vector2 (floor), text, colour, age}
var _tracers: Array = []  # {from: Vector2, to: Vector2, colour, age}
var _pulses: Array = []   # {at: Vector2, radius, colour, age, dur}
var _marker := {}         # {at, age}
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = get_theme_default_font()


func take(events: Array) -> void:
	for e: Dictionary in events:
		match e["type"]:
			"shot":
				var a: Unit = sim.unit(e["from"])
				var b: Unit = sim.unit(e["to"])
				if a and b:
					_tracers.append({"from": a.pos, "to": b.pos, "colour": CREW if a.side == Unit.CREW else ENEMY, "age": 0.0})
			"hit":
				var t: Unit = sim.unit(e["to"])
				if t:
					_floats.append({"at": t.pos, "text": str(int(round(e["amount"]))), "colour": Color(1, 0.85, 0.6) if t.side == Unit.ENEMY else Color(1, 0.45, 0.4), "age": 0.0})
			"repair":
				var t: Unit = sim.unit(e["to"])
				if t:
					_floats.append({"at": t.pos, "text": "+%d" % int(round(e["amount"])), "colour": REPAIR, "age": 0.0})
			"ability":
				var u: Unit = sim.unit(e["unit"])
				var d := Data.ability(e["ability"])
				var at: Vector2 = e["at"] if d["target"] != "self" else u.pos
				var r: float = d.get("radius", 1.2)
				var colour := REPAIR if e["ability"] in ["mend", "field"] else (ENEMY if e["ability"] == "volley" else CREW)
				_pulses.append({"at": at, "radius": r, "colour": colour, "age": 0.0, "dur": 0.6})
				_floats.append({"at": u.pos, "text": d["name"], "colour": Color(0.85, 0.95, 1.0), "age": 0.0})


func mark(at: Vector2) -> void:
	_marker = {"at": at, "age": 0.0}


func tick(delta: float) -> void:
	for f: Dictionary in _floats:
		f["age"] += delta
	_floats = _floats.filter(func(f: Dictionary) -> bool: return f["age"] < 0.9)
	for t: Dictionary in _tracers:
		t["age"] += delta
	_tracers = _tracers.filter(func(t: Dictionary) -> bool: return t["age"] < 0.1)
	for p: Dictionary in _pulses:
		p["age"] += delta
	_pulses = _pulses.filter(func(p: Dictionary) -> bool: return p["age"] < p["dur"])
	if _marker:
		_marker["age"] += delta
		if _marker["age"] > 0.6:
			_marker = {}
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	for p: Dictionary in _pulses:
		var k: float = p["age"] / p["dur"]
		var c: Color = p["colour"]
		c.a = 1.0 - k
		_floor_circle(p["at"], p["radius"] * (0.4 + 0.6 * k), c, 3.0)
	if _marker:
		var c := Color(1, 1, 1, 1.0 - _marker["age"] / 0.6)
		_floor_circle(_marker["at"], 0.4 + _marker["age"] * 0.5, c, 2.0)
	_draw_aim()
	for t: Dictionary in _tracers:
		var c: Color = t["colour"]
		c.a = 1.0 - t["age"] / 0.1
		draw_line(world.screen_at(t["from"], 1.2), world.screen_at(t["to"], 0.8), c, 2.5)
	for u: Unit in sim.units:
		_draw_bar(u)
	for f: Dictionary in _floats:
		var p: Vector2 = world.screen_at(f["at"], 1.9) + Vector2(-12, -f["age"] * 40.0)
		var c: Color = f["colour"]
		c.a = clampf(1.6 - f["age"] * 1.8, 0.0, 1.0)
		draw_string_outline(_font, p, f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, c.a))
		draw_string(_font, p, f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
	_draw_hover()


func _draw_bar(u: Unit) -> void:
	if u.side == Unit.ENEMY and not u.alive():
		return
	var top: Vector2 = world.screen_at(u.pos, 2.0 if u.side == Unit.CREW else 1.5)
	var w := 48.0 if u.side == Unit.CREW else 32.0
	var r := Rect2(top - Vector2(w / 2.0, 0), Vector2(w, 6))
	draw_rect(r.grow(1), Color(0, 0, 0, 0.75))
	var fill := (CREW if u.side == Unit.CREW else ENEMY)
	if u.side == Unit.CREW and u.hp_frac() < 0.35:
		fill = Color(1.0, 0.3, 0.3)
	draw_rect(Rect2(r.position, Vector2(w * u.hp_frac(), 6)), fill)
	if u.side == Unit.CREW:
		var label := "YOU" if u.controlled else ("WRECKED" if not u.alive() else "")
		if label:
			var at := top + Vector2(-_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2.0, -5)
			draw_string_outline(_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
			draw_string(_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func _draw_aim() -> void:
	if aiming.is_empty():
		return
	var u: Unit = aiming["unit"]
	var d := Data.ability(aiming["ability"])
	if d.has("range"):
		_floor_circle(u.pos, d["range"], Color(1, 1, 1, 0.35), 1.5)
	var mouse: Vector2 = world.floor_at(game.mouse())
	if mouse == Vector2.INF:
		return
	var at := u.pos + (mouse - u.pos).limit_length(d.get("range", 0.0))
	match d["target"]:
		"point":
			_floor_circle(at, d.get("radius", 0.5), Color(1, 0.8, 0.3, 0.9), 2.5)
		"ally":
			var t: Unit = sim.unit_at(mouse, Unit.CREW, 1.2)
			if t:
				_floor_circle(t.pos, 0.9, REPAIR, 3.0)


## What the robot under the mouse is doing, and why.
func _draw_hover() -> void:
	var mouse: Vector2 = game.mouse()
	var p: Vector2 = world.floor_at(mouse)
	if p == Vector2.INF:
		return
	var u: Unit = sim.unit_at(p, -1, 0.9)
	if u == null:
		return
	var lines := ["%s  %d/%d" % [u.name, ceili(u.hp), int(u.max_hp)]]
	if u.side == Unit.CREW:
		lines.append(("You're driving" if u.controlled else Unit.STANCE_NAMES[u.stance]) + (": " + u.doing if u.doing else ""))
	else:
		var t: Unit = sim.unit(u.target)
		lines.append("after " + t.name if t else "looking for a fight")
	var at: Vector2 = mouse + Vector2(18, 18)
	var w := 0.0
	for l: String in lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	draw_rect(Rect2(at, Vector2(w + 16, lines.size() * 20 + 10)), Color(0.05, 0.06, 0.07, 0.88))
	for i in lines.size():
		draw_string(_font, at + Vector2(8, 20 + i * 20), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE if i == 0 else Color(0.8, 0.85, 0.9))


## A circle on the floor, drawn in perspective.
func _floor_circle(at: Vector2, r: float, c: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(world.screen_at(at + Vector2(cos(a), sin(a)) * r, 0.05))
	draw_polyline(pts, c, width, true)
