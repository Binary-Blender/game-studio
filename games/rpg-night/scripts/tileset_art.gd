extends RefCounted
## Procedural 3/4-perspective HD dungeon tile & GBA-style RPG window renderer.
## Draws textured flagstones/deck plating, beveled walls with front faces, sconces/servers,
## ambient occlusion floor shadows, stairs, traps, and warm radial lighting per module theme.

const T_WALL := 0
const T_FLOOR := 1
const T_STAIRS := 2
const T_CHEST := 3
const T_NODE := 4
const T_TRAP_SHOWN := 6
const T_TRAP_SPRUNG := 7


static func _hash(x: int, y: int) -> int:
	var n := x * 374761393 + y * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n ^ (n >> 16))


static func _is_wall(tiles: Array, w: int, h: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return true
	return int(tiles[y * w + x]) == T_WALL


static func _dim_col(c: Color, dim: float) -> Color:
	return Color(c.r * dim, c.g * dim, c.b * dim, c.a)


static func draw_floor(canvas: Control, mod_id: String, pal: Dictionary, x: int, y: int, r: Rect2, dim: float, tiles: Array, mw: int, mh: int) -> void:
	var h := _hash(x, y)
	var c_fl := _dim_col(pal["floor"] as Color, dim)
	var c_alt := _dim_col(pal["floor_alt"] as Color, dim)
	var base := c_fl if ((x + y) % 2 == 0) else c_alt
	# Subtle per-tile tonal variation
	var jitter := float((h % 7) - 3) * 0.008 * dim
	base = Color(clampf(base.r + jitter, 0.0, 1.0), clampf(base.g + jitter, 0.0, 1.0), clampf(base.b + jitter, 0.0, 1.0), 1.0)
	canvas.draw_rect(r, base, true)

	var sz := r.size.x
	var p := r.position
	if mod_id == "chrome_corridor":
		# Brushed sci-fi deck tile with beveled inner plate & corner rivets
		canvas.draw_rect(r.grow(-1.0), _dim_col(Color(0.06, 0.09, 0.14), dim), false, 1.2)
		canvas.draw_line(p + Vector2(3, 3), p + Vector2(sz - 3, 3), Color(0.55, 0.85, 0.96, 0.14 * dim), 1.0)
		var riv := Color(0.45, 0.65, 0.78, 0.28 * dim)
		canvas.draw_circle(p + Vector2(5, 5), 1.3, riv)
		canvas.draw_circle(p + Vector2(sz - 5, 5), 1.3, riv)
		canvas.draw_circle(p + Vector2(5, sz - 5), 1.3, riv)
		canvas.draw_circle(p + Vector2(sz - 5, sz - 5), 1.3, riv)
		if h % 9 == 0:
			# Subtle floor grate
			var gr := Color(0.04, 0.06, 0.10, 0.45 * dim)
			for k in range(3):
				canvas.draw_rect(Rect2(p.x + 12, p.y + 14 + k * 9, sz - 24, 4), gr, true)
		elif h % 13 == 0:
			# Faint cyan deck strip
			canvas.draw_line(p + Vector2(10, sz * 0.5), p + Vector2(sz - 10, sz * 0.5), Color(0.22, 0.92, 0.96, 0.28 * dim), 2.0)
	elif mod_id == "shadows_saltmarsh":
		# Damp coastal flagstones + occasional brine puddle
		var seam := Color(0.08, 0.13, 0.14, 0.55 * dim)
		canvas.draw_rect(r, seam, false, 1.3)
		canvas.draw_line(p + Vector2(2, 2), p + Vector2(sz - 2, 2), Color(0.66, 0.80, 0.78, 0.14 * dim), 1.0)
		if h % 2 == 0:
			canvas.draw_line(p + Vector2(sz * 0.48, 0), p + Vector2(sz * 0.48, sz), seam, 1.1)
		else:
			canvas.draw_line(p + Vector2(0, sz * 0.52), p + Vector2(sz, sz * 0.52), seam, 1.1)
		if h % 7 == 0:
			canvas.draw_circle(p + Vector2(sz * 0.38, sz * 0.62), 6.5, Color(0.14, 0.26, 0.30, 0.38 * dim))
			canvas.draw_circle(p + Vector2(sz * 0.52, sz * 0.66), 4.5, Color(0.14, 0.26, 0.30, 0.35 * dim))
		elif h % 11 == 0:
			canvas.draw_circle(p + Vector2(sz * 0.72, sz * 0.28), 2.6, Color(0.24, 0.42, 0.30, 0.42 * dim))
	else:
		# Bramble & Bone: warm carved dungeon flagstones, subtle cracks & moss
		var seam := Color(0.18, 0.14, 0.10, 0.55 * dim)
		canvas.draw_rect(r, seam, false, 1.3)
		canvas.draw_line(p + Vector2(2, 2), p + Vector2(sz - 2, 2), Color(0.95, 0.88, 0.72, 0.16 * dim), 1.2)
		canvas.draw_line(p + Vector2(2, 2), p + Vector2(2, sz - 2), Color(0.95, 0.88, 0.72, 0.10 * dim), 1.0)
		if h % 3 == 0:
			canvas.draw_line(p + Vector2(sz * 0.5, 0), p + Vector2(sz * 0.5, sz * 0.55), seam, 1.0)
		elif h % 3 == 1:
			canvas.draw_line(p + Vector2(0, sz * 0.54), p + Vector2(sz, sz * 0.54), seam, 1.0)
		if h % 10 == 0:
			# Small moss patch
			canvas.draw_circle(p + Vector2(9, 10), 3.4, Color(0.28, 0.44, 0.22, 0.48 * dim))
			canvas.draw_circle(p + Vector2(14, 8), 2.2, Color(0.32, 0.48, 0.24, 0.42 * dim))
		elif h % 14 == 0:
			# Tiny pebble
			canvas.draw_circle(p + Vector2(sz - 12, sz - 11), 2.0, Color(0.30, 0.26, 0.21, 0.48 * dim))

	# Ambient occlusion shadow cast onto floor by northern wall
	if _is_wall(tiles, mw, mh, x, y - 1):
		canvas.draw_rect(Rect2(p.x, p.y, sz, sz * 0.24), Color(0.03, 0.02, 0.02, 0.36 * dim), true)
		canvas.draw_rect(Rect2(p.x, p.y + sz * 0.24, sz, sz * 0.10), Color(0.03, 0.02, 0.02, 0.16 * dim), true)
	if _is_wall(tiles, mw, mh, x - 1, y):
		canvas.draw_rect(Rect2(p.x, p.y, sz * 0.10, sz), Color(0.03, 0.02, 0.02, 0.18 * dim), true)


static func draw_wall(canvas: Control, mod_id: String, pal: Dictionary, x: int, y: int, r: Rect2, dim: float, tiles: Array, mw: int, mh: int, time_s: float) -> void:
	var h := _hash(x, y)
	var sz := r.size.x
	var p := r.position
	var c_wall := _dim_col(pal["wall"] as Color, dim)
	var c_top := _dim_col(pal["wall_top"] as Color, dim)
	var south_open := not _is_wall(tiles, mw, mh, x, y + 1)
	var north_open := not _is_wall(tiles, mw, mh, x, y - 1)
	var west_open := not _is_wall(tiles, mw, mh, x - 1, y)
	var east_open := not _is_wall(tiles, mw, mh, x + 1, y)

	if south_open:
		# 3/4 GBA FF front-facing wall: top cap (38%) + textured brick/panel front face (62%)
		var cap_h := sz * 0.38
		var face_r := Rect2(p.x, p.y + cap_h, sz, sz - cap_h)
		var cap_r := Rect2(p.x, p.y, sz, cap_h)

		canvas.draw_rect(cap_r, c_top, true)
		canvas.draw_rect(face_r, c_wall, true)
		# Cornice lip highlight & underside shadow
		canvas.draw_line(p + Vector2(0, cap_h - 1.5), p + Vector2(sz, cap_h - 1.5), Color(1, 1, 1, 0.22 * dim), 2.0)
		canvas.draw_line(p + Vector2(0, cap_h + 1.0), p + Vector2(0 + sz, cap_h + 1.0), Color(0, 0, 0, 0.45 * dim), 2.0)
		# Baseboard trim
		canvas.draw_rect(Rect2(p.x, p.y + sz - 4.0, sz, 4.0), Color(0, 0, 0, 0.32 * dim), true)

		if mod_id == "chrome_corridor":
			# Bulkhead vertical ribs & glowing server-rack LEDs
			var seam := Color(0.05, 0.08, 0.14, 0.75 * dim)
			canvas.draw_line(Vector2(p.x + sz * 0.2, face_r.position.y), Vector2(p.x + sz * 0.2, p.y + sz), seam, 1.5)
			canvas.draw_line(Vector2(p.x + sz * 0.8, face_r.position.y), Vector2(p.x + sz * 0.8, p.y + sz), seam, 1.5)
			if h % 4 == 0:
				var pulse := 0.72 + 0.28 * sin(time_s * 3.5 + float(x))
				canvas.draw_rect(Rect2(p.x + 14, face_r.position.y + 6, sz - 28, face_r.size.y - 12), Color(0.06, 0.10, 0.16, 0.85 * dim), true)
				canvas.draw_rect(Rect2(p.x + 17, face_r.position.y + 10, sz - 34, 3), Color(0.20, 0.92, 0.96, 0.85 * pulse * dim), true)
				canvas.draw_rect(Rect2(p.x + 17, face_r.position.y + 16, sz - 40, 3), Color(0.95, 0.42, 0.56, 0.75 * pulse * dim), true)
		else:
			# Stacked ashlar masonry bricks on front face
			var mortar := Color(0.08, 0.06, 0.05, 0.55 * dim)
			var mid_y := face_r.position.y + face_r.size.y * 0.5
			canvas.draw_line(Vector2(p.x, mid_y), Vector2(p.x + sz, mid_y), mortar, 1.3)
			canvas.draw_line(Vector2(p.x + sz * 0.35, face_r.position.y), Vector2(p.x + sz * 0.35, mid_y), mortar, 1.3)
			canvas.draw_line(Vector2(p.x + sz * 0.75, face_r.position.y), Vector2(p.x + sz * 0.75, mid_y), mortar, 1.3)
			canvas.draw_line(Vector2(p.x + sz * 0.55, mid_y), Vector2(p.x + sz * 0.55, p.y + sz - 3), mortar, 1.3)
			if mod_id == "bramble_and_bone" and (x % 3 == 1) and (h % 2 == 0) and dim > 0.7:
				# Flickering iron wall torch sconce!
				var sc := Vector2(p.x + sz * 0.5, face_r.position.y + face_r.size.y * 0.48)
				var flk := 0.85 + 0.15 * sin(time_s * 7.5 + float(x * 3 + y))
				canvas.draw_circle(sc, 16.0 * flk, Color(1.0, 0.65, 0.20, 0.22))
				canvas.draw_rect(Rect2(sc.x - 2, sc.y, 4, 8), Color(0.18, 0.14, 0.10), true)
				canvas.draw_circle(sc + Vector2(0, -1), 4.5 * flk, Color(1.0, 0.58, 0.14))
				canvas.draw_circle(sc + Vector2(0, -2), 2.5 * flk, Color(1.0, 0.94, 0.58))
			elif mod_id == "shadows_saltmarsh" and (x % 3 == 1) and (h % 2 == 0) and dim > 0.7:
				# Eerie pale brass lantern sconce
				var sc := Vector2(p.x + sz * 0.5, face_r.position.y + face_r.size.y * 0.48)
				var flk := 0.85 + 0.15 * sin(time_s * 4.2 + float(x * 2 + y))
				canvas.draw_circle(sc, 15.0 * flk, Color(0.68, 0.54, 0.96, 0.22))
				canvas.draw_circle(sc, 3.8 * flk, Color(0.84, 0.76, 1.0))
	else:
		# Solid masonry ceiling cap
		canvas.draw_rect(r, c_top.darkened(0.28), true)
		canvas.draw_rect(r.grow(-3.0), c_top.darkened(0.12), true)
		if h % 4 == 0:
			canvas.draw_line(p + Vector2(8, sz * 0.5), p + Vector2(sz - 8, sz * 0.5), Color(0, 0, 0, 0.18 * dim), 1.0)

	# Crisp auto-tiled dark edges where wall meets open floor
	var edge := Color(0.06, 0.05, 0.04, 0.78 * dim)
	if north_open:
		canvas.draw_line(p, p + Vector2(sz, 0), edge, 2.0)
	if west_open:
		canvas.draw_line(p, p + Vector2(0, sz), edge, 2.0)
	if east_open:
		canvas.draw_line(p + Vector2(sz, 0), p + Vector2(sz, sz), edge, 2.0)


static func draw_stairs(canvas: Control, r: Rect2, dim: float, accent: Color, time_s: float) -> void:
	var ir := r.grow(-6.0)
	var pulse := 0.78 + 0.22 * sin(time_s * 3.0)
	canvas.draw_rect(ir.grow(3.0), Color(accent.r, accent.g, accent.b, 0.22 * pulse * dim), true)
	canvas.draw_rect(ir, _dim_col(Color(0.08, 0.07, 0.06), dim), true)
	var steps := 5
	for i in range(steps):
		var frac := float(i) / float(steps)
		var sy := ir.position.y + frac * ir.size.y
		var sh := ir.size.y / float(steps) - 1.5
		var shade := lerpf(0.68, 0.22, frac) * dim
		canvas.draw_rect(Rect2(ir.position.x + 2, sy + 1, ir.size.x - 4, sh), Color(shade, shade * 0.94, shade * 0.82), true)
	canvas.draw_rect(ir, _dim_col(accent, dim), false, 2.2)


static func draw_trap(canvas: Control, mod_id: String, r: Rect2, sprung: bool, dim: float) -> void:
	var c := r.get_center()
	if sprung:
		canvas.draw_circle(c, 5.0, Color(0.22, 0.20, 0.18, 0.65 * dim))
		return
	if mod_id == "chrome_corridor":
		canvas.draw_line(Vector2(r.position.x + 8, c.y), Vector2(r.end.x - 8, c.y), Color(1.0, 0.24, 0.36, 0.90 * dim), 2.8)
		canvas.draw_circle(Vector2(r.position.x + 8, c.y), 3.0, Color(1.0, 0.70, 0.75, dim))
		canvas.draw_circle(Vector2(r.end.x - 8, c.y), 3.0, Color(1.0, 0.70, 0.75, dim))
	else:
		var col := Color(0.88, 0.24, 0.24, 0.90 * dim)
		canvas.draw_rect(r.grow(-11.0), col, false, 2.0)
		canvas.draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), col, 2.2)
		canvas.draw_line(c + Vector2(8, -8), c + Vector2(-8, 8), col, 2.2)


static var _glow_tex: GradientTexture2D = null


static func _get_glow_tex() -> GradientTexture2D:
	if _glow_tex != null:
		return _glow_tex
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1.0))
	grad.add_point(0.35, Color(1, 1, 1, 0.45))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	_glow_tex = gt
	return _glow_tex


static func draw_radial_glow(canvas: Control, center: Vector2, radius: float, col: Color) -> void:
	var gt := _get_glow_tex()
	var r := Rect2(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0)
	canvas.draw_texture_rect(gt, r, false, col)


static func window_theme(mod_id: String) -> Dictionary:
	match mod_id:
		"chrome_corridor":
			return {
				"bg": Color(0.09, 0.13, 0.20, 0.96),
				"bg_alt": Color(0.13, 0.18, 0.28, 0.96),
				"border": Color(0.24, 0.84, 0.92),
				"ink": Color(0.90, 0.96, 1.0),
				"ink_soft": Color(0.62, 0.78, 0.88),
				"accent": Color(0.24, 0.90, 0.96),
				"felt": Color(0.05, 0.08, 0.13),
				"header": Color(0.07, 0.11, 0.18),
			}
		"shadows_saltmarsh":
			return {
				"bg": Color(0.11, 0.16, 0.18, 0.96),
				"bg_alt": Color(0.15, 0.22, 0.24, 0.96),
				"border": Color(0.68, 0.56, 0.88),
				"ink": Color(0.92, 0.94, 0.92),
				"ink_soft": Color(0.68, 0.76, 0.76),
				"accent": Color(0.76, 0.60, 0.96),
				"felt": Color(0.04, 0.07, 0.08),
				"header": Color(0.08, 0.12, 0.14),
			}
		_:
			# Bramble & Bone: classic GBA Final Fantasy royal-slate/gold RPG window!
			return {
				"bg": Color(0.12, 0.17, 0.30, 0.96),
				"bg_alt": Color(0.16, 0.22, 0.38, 0.96),
				"border": Color(0.92, 0.78, 0.42),
				"ink": Color(0.98, 0.96, 0.90),
				"ink_soft": Color(0.76, 0.80, 0.88),
				"accent": Color(0.96, 0.76, 0.28),
				"felt": Color(0.07, 0.06, 0.05),
				"header": Color(0.10, 0.14, 0.24),
			}
