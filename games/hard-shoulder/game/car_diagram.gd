extends Control
## A top-down schematic of a vehicle, nose up: armor left on each side, every gun
## with its ammo, and the structure underneath. Used in the HUD and the garage.

const Defs := preload("res://sim/defs.gd")
const Look := preload("res://game/look.gd")
const Ui := preload("res://game/ui.gd")
const Vehicle := preload("res://sim/vehicle.gd")

const WEAPON_TAG := {"mg": "CG", "cannon": "AC", "rocket": "RP", "flamer": "SC", "mines": "ML", "launcher": "SL"}

var v: Vehicle = null
var compact := false
var flash := [0.0, 0.0, 0.0, 0.0]
var title := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_vehicle(veh: Vehicle) -> void:
	v = veh
	queue_redraw()


func hit(side: int) -> void:
	flash[side] = 1.0


func _process(dt: float) -> void:
	for s in 4:
		flash[s] = maxf(0.0, flash[s] - dt * 3.0)
	queue_redraw()


func _draw() -> void:
	if v == null:
		return
	var f := Look.font("barlow-condensed-700")
	var fh := Look.font("oswald-600")
	var sz := size
	var c := sz * 0.5
	var bar_t := 7.0 if compact else 10.0
	# Body: proportioned like the vehicle, nose up.
	var bw := clampf(sz.x * 0.34, 20.0, 90.0)
	var bl := clampf(bw * v.length / v.width, 30.0, sz.y - (bar_t * 2.0 + 44.0 if not compact else bar_t * 2.0 + 18.0))
	bw = minf(bw, bl * v.width / v.length * 1.4)
	var top := c.y - bl * 0.5 - (8.0 if not compact else 4.0)
	var body := Rect2(c.x - bw * 0.5, top, bw, bl)
	var sf := clampf(v.structure / maxf(1.0, v.structure_max), 0.0, 1.0)
	var body_col := Color(0.16, 0.15, 0.14).lerp(Color(0.5, 0.12, 0.08), (1.0 - sf) * 0.8)
	draw_rect(body, body_col)
	draw_rect(body, Color(1, 1, 1, 0.25), false, 1.5)
	# Windscreen hint so the nose is obvious.
	draw_rect(Rect2(body.position + Vector2(bw * 0.15, bl * 0.2), Vector2(bw * 0.7, bl * 0.14)), Color(0.4, 0.55, 0.65, 0.5))
	# Armor bars: length shows how much is left of what was fitted.
	var gap := 4.0
	var rects := [
		Rect2(body.position.x, body.position.y - gap - bar_t, bw, bar_t),          # front
		Rect2(body.end.x + gap, body.position.y, bar_t, bl),                        # right
		Rect2(body.position.x, body.end.y + gap, bw, bar_t),                        # back
		Rect2(body.position.x - gap - bar_t, body.position.y, bar_t, bl),           # left
	]
	for s in 4:
		var r: Rect2 = rects[s]
		var mx: float = v.armor_max[s]
		var cur: float = v.armor[s]
		var fr := clampf(cur / mx, 0.0, 1.0) if mx > 0.0 else 0.0
		draw_rect(r, Color(0, 0, 0, 0.5))
		var fill := r
		if s == Defs.FRONT or s == Defs.BACK:
			fill.size.x = r.size.x * fr
			fill.position.x = r.position.x + (r.size.x - fill.size.x) * 0.5
		else:
			fill.size.y = r.size.y * fr
			fill.position.y = r.position.y + (r.size.y - fill.size.y) * 0.5
		var col := Ui.frac_color(fr) if mx > 0.0 else Color(0.4, 0.4, 0.4)
		draw_rect(fill, col.lerp(Color.WHITE, flash[s]))
		if mx > 0.0 and cur <= 0.0:
			draw_rect(r, Ui.BAD, false, 1.5)
		if not compact:
			var txt := str(int(ceil(cur)))
			var fs := 15
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tp: Vector2
			match s:
				Defs.FRONT:
					tp = Vector2(r.end.x + 5.0, r.position.y + bar_t)
				Defs.BACK:
					tp = Vector2(r.end.x + 5.0, r.position.y + bar_t)
				Defs.RIGHT:
					tp = Vector2(r.end.x + 4.0, r.position.y + 12.0)
				_:
					tp = Vector2(r.position.x - tw - 4.0, r.position.y + 12.0)
			draw_string(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ui.TEXT if cur > 0.0 else Ui.BAD)
	# Guns: a chip per mount on its side with its ammo.
	if not compact:
		var per_side := [[], [], [], []]
		for i in v.mounts.size():
			per_side[v.mounts[i].side].append(v.mounts[i])
		for s in 4:
			var list: Array = per_side[s]
			for k in list.size():
				var m: Vehicle.Mount = list[k]
				var t := (float(k) + 0.5) / float(list.size())
				var cw := 34.0
				var ch := 26.0
				var pos: Vector2
				match s:
					Defs.FRONT:
						pos = Vector2(body.position.x + bw * t - cw * 0.5, body.position.y + 4.0)
					Defs.BACK:
						pos = Vector2(body.position.x + bw * t - cw * 0.5, body.end.y - ch - 4.0)
					Defs.RIGHT:
						pos = Vector2(body.end.x - cw - 3.0, body.position.y + bl * 0.3 + bl * 0.4 * t - ch * 0.5)
					_:
						pos = Vector2(body.position.x + 3.0, body.position.y + bl * 0.3 + bl * 0.4 * t - ch * 0.5)
				var chip := Rect2(pos, Vector2(cw, ch))
				var dead := not m.alive
				var empty := m.ammo <= 0
				draw_rect(chip, Color(0.05, 0.05, 0.05, 0.9))
				draw_rect(chip, Ui.BAD if dead else (Color(0.5, 0.5, 0.5) if empty else Ui.TEAL), false, 1.5)
				var tag: String = WEAPON_TAG[m.weapon]
				draw_string(fh, chip.position + Vector2(3, 15), tag, HORIZONTAL_ALIGNMENT_LEFT, cw - 4, 13,
					Ui.BAD if dead else Ui.TEXT)
				var af := float(m.ammo) / float(maxi(1, m.ammo_max))
				draw_rect(Rect2(chip.position + Vector2(2, ch - 6), Vector2((cw - 4) * af, 4)), Ui.AMBER if not dead else Ui.BAD)
				if dead:
					draw_line(chip.position, chip.end, Ui.BAD, 2.0)
	# Structure.
	var sb := Rect2(c.x - sz.x * 0.4, sz.y - (8.0 if not compact else 6.0), sz.x * 0.8, 6.0 if not compact else 4.0)
	draw_rect(sb, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(sb.position, Vector2(sb.size.x * sf, sb.size.y)), Ui.frac_color(sf))
	if not compact:
		draw_string(f, sb.position + Vector2(0, -4), "STRUCTURE %d/%d" % [int(ceil(v.structure)), int(v.structure_max)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.DIM)
	if title != "":
		draw_string(fh, Vector2(4, 16), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.DIM)
