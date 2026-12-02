extends Node2D
## Draws a city (scripts/city/city.gd) as an isometric toy town, and turns the mouse
## into city.click(): left-click or drag uses the current tool, right-click or drag
## bulldozes, and a click on a fire puts it out. Hovering shows what a click would do
## (outline, radius tint, the cached preview the HUD reads).
##
## Placeholder art: every building is boxes and roofs drawn here from scripts/ui/style.gd.

signal happened(event: Dictionary)
## A click that couldn't happen (the reason a player reads), and a turn of the map:
## the level plays their sounds.
signal refused(reason: String)
signal turned

const City := preload("res://scripts/city/city.gd")
const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/art.gd")
const NO_CELL := Vector2i(-99, -99)
## Placeholder building heights per stage, in units of a 32 px half-tile (scaled with
## the map): used only when there's no Blender art (scripts/art.gd).
const HEIGHT := {"home": [0, 13, 24, 46], "shop": [0, 15, 30, 54], "factory": [0, 18, 24, 30], "power": [0, 22], "park": [0, 3]}
const FOOTPRINT := [0.0, 0.5, 0.66, 0.78]
const BADGE := {"road": "Road?", "power": "Power?", "traffic": "Traffic!", "shop": "Shop?", "smoke": "Smoke!", "jobs": "Jobs?", "people": "People?", "workers": "Workers?"}

var city: City
var tool := "road"
## False while the level hasn't started, is paused or is over: no clicks reach the city.
var interactive := true
## False for a decorative town (the title screen): no "what it needs" badges.
var show_badges := true
## When true, the hover cell is set by code (demo frames), not by the mouse.
var hover_locked := false
var hover := NO_CELL
## Where the map can be clicked (between the HUD bars); empty means everywhere. Over
## the HUD there's no hover, and a drag pauses instead of painting a line on return.
var play_area := Rect2()
## Badges are kept below this screen y, so the HUD never hides one.
var min_badge_y := 0.0
## Quarter turns the map is rotated (0-3), so the player can see behind tall buildings.
## The city never changes; only how it's laid out on screen ("view" coordinates).
var turns := 0
## Half a tile's width and height on screen, and where view cell (0, 0)'s centre is drawn.
var half := Vector2(32, 16)
var origin := Vector2.ZERO
var popups: Array = []

var _painting := 0   # 0 none, 1 left (the tool), 2 right (bulldoze)
var _last_cell := NO_CELL
var _last_press := NO_CELL
var _time := 0.0
var _preview_key := ""
var _preview := {}
var _area := Rect2()


func _ready() -> void:
	# The sprites are drawn at about 60% of their rendered size: mipmaps keep them smooth.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_make_layers()


## Scales and centres the map in `area` (screen pixels).
func fit(area: Rect2) -> void:
	_area = area
	var view := view_size()
	var n := float(view.x + view.y)
	var headroom := 64.0
	var hx := minf(area.size.x / n, (area.size.y - headroom - 24.0) / (n * 0.5))
	half = Vector2(hx, hx * 0.5)
	var top := area.position.y + headroom + (area.size.y - headroom - 24.0 - n * half.y) / 2.0
	origin = Vector2(area.position.x + area.size.x / 2.0 - (view.x - view.y) * half.x / 2.0, top + half.y)


## Turns the map a quarter turn: +1 one way, -1 the other.
func rotate_view(step: int) -> void:
	turns = posmod(turns + step, 4)
	hover = NO_CELL
	_last_cell = NO_CELL
	fit(_area)
	turned.emit()


## The map's width and height as currently turned.
func view_size() -> Vector2i:
	return Vector2i(city.width, city.height) if turns % 2 == 0 else Vector2i(city.height, city.width)


## Where a cell sits on the turned map.
func to_view(c: Vector2) -> Vector2:
	match turns:
		1:
			return Vector2(city.height - 1 - c.y, c.x)
		2:
			return Vector2(city.width - 1 - c.x, city.height - 1 - c.y)
		3:
			return Vector2(c.y, city.width - 1 - c.x)
	return c


## The cell at a position on the turned map (the inverse of to_view).
func from_view(v: Vector2) -> Vector2:
	match turns:
		1:
			return Vector2(v.y, city.height - 1 - v.x)
		2:
			return Vector2(city.width - 1 - v.x, city.height - 1 - v.y)
		3:
			return Vector2(city.width - 1 - v.y, v.x)
	return v


func view_to_pos(v: Vector2) -> Vector2:
	return origin + Vector2((v.x - v.y) * half.x, (v.x + v.y) * half.y)


func cell_to_pos(cell: Vector2) -> Vector2:
	return view_to_pos(to_view(cell))


func pos_to_cell(p: Vector2) -> Vector2i:
	var a := (p.x - origin.x) / half.x
	var b := (p.y - origin.y) / half.y
	var v := Vector2(roundi((a + b) / 2.0), roundi((b - a) / 2.0))
	return Vector2i(from_view(v))


## How far back a cell is drawn: higher is nearer the viewer.
func depth(c: Vector2i) -> float:
	var v := to_view(c)
	return v.x + v.y


## What a click on the hovered cell would do (city.preview), cached until something changes.
func current_preview() -> Dictionary:
	if city == null or not city.in_bounds(hover):
		return {}
	# can_place joins the key because coins change without a version bump.
	var key := "%s|%s|%d|%s" % [hover, tool, city.version, city.can_place(hover, tool)]
	if key != _preview_key:
		_preview_key = key
		_preview = city.preview(hover, tool)
	return _preview


# --- input --------------------------------------------------------------------------

## The cell a click at `p` means: a burning building's flames and timer stand above its
## tile, so a click anywhere on them (front-most first) is that building; otherwise the
## ground tile under the point.
func cell_at(p: Vector2) -> Vector2i:
	var s := half.x / 32.0
	var hit := NO_CELL
	for c: Vector2i in city.cells():
		var t := city.tile(c)
		# Burning buildings and broken power plants stand above their tiles: their flames,
		# sparks and badges count as the building.
		if (t.fire <= 0.0 and t.broken <= 0.0 and t.jam <= 0.0) or (hit != NO_CELL and depth(c) < depth(hit)):
			continue
		var base := cell_to_pos(c)
		# A jam's countdown ring floats above the road; a building's trouble above its roof.
		var top: float = base.y - (half.y + 45.0 * s if t.jam > 0.0 else building_height(c) + 80.0 * s)
		if absf(p.x - base.x) <= half.x * 0.9 and p.y >= top and p.y <= base.y + half.y:
			hit = c
	return hit if hit != NO_CELL else pos_to_cell(p)


func _inside(p: Vector2) -> bool:
	return play_area.size == Vector2.ZERO or play_area.has_point(p)


## Motion and releases are watched here, before the HUD can swallow them, so hover and
## drags know when the mouse is over a panel.
func _input(event: InputEvent) -> void:
	if city == null:
		return
	if event is InputEventMouseMotion:
		var inside := _inside(event.position)
		if not hover_locked:
			hover = cell_at(event.position) if inside else NO_CELL
		if _painting != 0:
			if not inside:
				_last_cell = NO_CELL   # the stroke pauses over the HUD
			elif interactive:
				paint_to(pos_to_cell(event.position))
	elif event is InputEventMouseButton and not event.pressed:
		_painting = 0


func _unhandled_input(event: InputEvent) -> void:
	if city == null or not interactive or not _inside(event.position if event is InputEventMouse else Vector2.ZERO):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		var cell := cell_at(event.position)
		# The second half of a double-click on the same tile isn't a new order.
		if event.double_click and cell == _last_press:
			return
		_painting = 1 if event.button_index == MOUSE_BUTTON_LEFT else 2
		press(cell, event.button_index == MOUSE_BUTTON_RIGHT)


## A click on a cell: the tool (or bulldoze for a right-click), or putting out a fire.
## Says why when it fails.
func press(cell: Vector2i, right := false) -> String:
	_last_cell = cell
	_last_press = cell
	city.begin_stroke()
	var was_water: bool = city.in_bounds(cell) and city.tile(cell).type == "water"
	var result := city.click(cell, "bulldoze" if right else tool)
	if result == "placed" and was_water:
		_popup(cell, "Bridge -%d" % int(city.rules.bridge_cost), Style.MUTED, 0.8)
	if not result in ["placed", "fire", "repaired", "unjammed"] and city.in_bounds(cell):
		_popup(cell, result, Style.BAD, 0.55)
		refused.emit(result)
	return result


## Dragging: every cell between the last one and this, so fast drags leave no gaps.
## Drags build and bulldoze but never fix trouble (fires, blackouts, jams); that takes a
## deliberate click.
func paint_to(cell: Vector2i) -> void:
	if cell == _last_cell:
		return
	var tool_id := "bulldoze" if _painting == 2 else tool
	if _last_cell == NO_CELL:
		_paint_one(cell, tool_id)   # back from over the HUD: start again here
		_last_cell = cell
		return
	var at := _last_cell
	while at != cell:
		var d := cell - at
		at += Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		_paint_one(at, tool_id)
	_last_cell = cell


func _paint_one(cell: Vector2i, tool_id: String) -> void:
	if city.in_bounds(cell) and city.tile(cell).fire <= 0.0:
		var t := city.tile(cell)
		if t.broken > 0.0 or t.jam > 0.0:
			return   # trouble takes a deliberate click, not a drag
		var was_water: bool = t.type == "water"
		# A bridge costs four roads: say so, even mid-drag.
		if city.click(cell, tool_id) == "placed" and was_water:
			_popup(cell, "Bridge -%d" % int(city.rules.bridge_cost), Style.MUTED, 0.8)


# --- events and popups ------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if city != null:
		for e: Dictionary in city.events:
			_on_event(e)
			happened.emit(e)
		city.events.clear()
	for p: Dictionary in popups:
		p.age += delta
	popups = popups.filter(func(p: Dictionary) -> bool: return p.age < p.life)
	draw_usec = _draw_accum
	_draw_accum = 0
	if city != null and not _layers.is_empty():
		_refresh_layers()


func _on_event(e: Dictionary) -> void:
	match e.kind:
		"grew":
			if e.points == 0:
				return   # regrowth pays nothing, so it shows nothing
			var text := "+%d" % e.points
			if e.multiplier > 1:
				text += "  x%d" % e.multiplier
			_popup(e.cell, text, Style.GOLD)
		"fire_out":
			_popup(e.cell, "Saved! +%d" % e.points, Style.GOOD)
		"burned":
			_popup(e.cell, "Burned down", Style.BAD, 1.6)
		"fire":
			_popup(e.cell, "FIRE!", Style.FIRE, 1.2)
		"blackout":
			_popup(e.cell, "BLACKOUT!", Style.GOLD, 1.2)
		"repaired":
			_popup(e.cell, "Fixed! +%d" % e.points, Style.GOOD)
		"jam":
			_popup(e.cell, "JAM!", Style.BAD, 1.0)
		"unjammed":
			_popup(e.cell, "Moving! +%d" % e.points, Style.GOOD)


func _popup(cell: Vector2i, text: String, color: Color, life := 1.1) -> void:
	popups.append({"cell": cell, "text": text, "color": color, "age": 0.0, "life": life})


# --- drawing ---------------------------------------------------------------------------

## The board draws in cached layers, bottom to top. Godot keeps what a layer drew until
## it's told to redraw, so each layer redraws only when what it shows has changed:
## ground (roads and lots) when a tile is built or cleared or the map turns; buildings
## when something grows or the hovered tile changes (see-through); badges when
## something grows; effects (smoke, flames, fire timers, the hover outline, popups)
## every frame, and they're cheap. stack/05-performance.md: 60 fps on the Iris Xe.
## Grass and asphalt texture and moving light on the water, drawn over the flat ground.
const GROUND_SHADER := preload("res://art/shaders/ground.gdshader")


class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


## How long the board spent drawing in the last frame, in microseconds (for --bench).
var draw_usec := 0
var _draw_accum := 0
var _cv: CanvasItem = self
var _layers := {}
var _keys := {}
var _badge_lines := {}
var _signature := ""
var _signature_version := -1
var _badge_boxes := {}


func _make_layers() -> void:
	Art.warm()
	for name: String in ["ground", "hover", "buildings", "badges", "effects"]:
		var layer := Layer.new()
		layer.name = name
		layer.paint = Callable(self, "_paint_" + name)
		if name == "ground":
			var look := ShaderMaterial.new()
			look.shader = GROUND_SHADER
			layer.material = look
		add_child(layer)
		_layers[name] = layer


## Redraws each layer whose inputs changed since it last drew.
func _refresh_layers() -> void:
	var placed := "%s|%s|%d" % [origin, half, turns]
	(_layers.ground.material as ShaderMaterial).set_shader_parameter("tile_px", half.x)
	var wanted := {
		"ground": "%s|%d" % [placed, city.layout_version],
		"hover": "%s|%s|%s|%s" % [placed, hover, tool, interactive],
		"buildings": "%s|%d|%s" % [placed, city.version, hover],
		"badges": "%s|%s|%s" % [placed, _badge_signature(), show_badges],
	}
	for name: String in wanted:
		if _keys.get(name) != wanted[name]:
			_keys[name] = wanted[name]
			_layers[name].queue_redraw()
	_layers.effects.queue_redraw()


## Which lots show which need: the badge layer redraws only when this changes, not on
## every growth. Worked out once per city version.
func _badge_signature() -> String:
	if _signature_version != city.version:
		_signature_version = city.version
		var parts := PackedStringArray()
		for c: Vector2i in city.cells():
			if city.is_zone(c) and city.tile(c).fire <= 0.0:
				var need := city.missing(c)
				if need != "":
					parts.append("%d,%d,%s,%d" % [c.x, c.y, need, city.tile(c).level])
		_signature = "|".join(parts)
	return _signature


func _timed(cv: CanvasItem, pass_body: Callable) -> void:
	if city == null:
		return
	var started := Time.get_ticks_usec()
	_cv = cv
	pass_body.call()
	_cv = self
	_draw_accum += Time.get_ticks_usec() - started


func _paint_ground(cv: CanvasItem) -> void:
	_timed(cv, func() -> void:
		_draw_slab()
		_draw_ground_batched())


func _paint_hover(cv: CanvasItem) -> void:
	_timed(cv, _draw_hover_area)


func _paint_buildings(cv: CanvasItem) -> void:
	_timed(cv, func() -> void:
		# Back to front, so nearer buildings cover farther ones.
		for c: Vector2i in _back_to_front():
			_draw_building(c))


func _paint_badges(cv: CanvasItem) -> void:
	_timed(cv, func() -> void:
		if not show_badges:
			return
		# Nearest first, and a badge that would overlap one already drawn is left out: a
		# pile of badges reads as none. Hovering a lot always says what it needs.
		var taken: Array = []
		var order := _back_to_front()
		order.reverse()
		for c: Vector2i in order:
			if city.tile(c).fire <= 0.0:
				_draw_badge(c, taken))


func _paint_effects(cv: CanvasItem) -> void:
	_timed(cv, func() -> void:
		for c: Vector2i in _back_to_front():
			_draw_effects(c)
		_draw_hover_outline()
		_draw_popups())


func _back_to_front() -> Array:
	var out := []
	var view := view_size()
	for s in view.x + view.y - 1:
		for x in range(maxi(0, s - view.y + 1), mini(view.x, s + 1)):
			out.append(Vector2i(from_view(Vector2(x, s - x))))
	return out


func _diamond(c: Vector2, f := 1.0, lift := 0.0) -> PackedVector2Array:
	var up := Vector2(0, -lift)
	return PackedVector2Array([c + Vector2(0, -half.y * f) + up, c + Vector2(half.x * f, 0) + up, c + Vector2(0, half.y * f) + up, c + Vector2(-half.x * f, 0) + up])


## The diorama's soil edge under the map's two front sides.
func _draw_slab() -> void:
	var depth := half.y * 0.9
	var view := view_size()
	var left := view_to_pos(Vector2(0, view.y - 1)) + Vector2(-half.x, 0)
	var bottom := view_to_pos(Vector2(view.x - 1, view.y - 1)) + Vector2(0, half.y)
	var right := view_to_pos(Vector2(view.x - 1, 0)) + Vector2(half.x, 0)
	var down := Vector2(0, depth)
	_cv.draw_colored_polygon(PackedVector2Array([left, bottom, bottom + down, left + down]), Style.SOIL)
	_cv.draw_colored_polygon(PackedVector2Array([bottom, right, right + down, bottom + down]), Style.SOIL_DARK)


## The whole ground in a handful of draw calls: every tile's diamonds go into one
## triangle list, and road markings, waves and railings into two line lists. Drawing
## tile by tile was ~1,000 calls and 8 ms on the 16 x 16 finale, every time a tile
## was built.
func _draw_ground_batched() -> void:
	var tris := PackedVector2Array()
	var tri_colours := PackedColorArray()
	var lines := PackedVector2Array()
	var line_colours := PackedColorArray()
	var thin := PackedVector2Array()
	var thin_colours := PackedColorArray()
	var mark_width := maxf(1.5, half.x * 0.06)
	var dots := []
	for cell: Vector2i in city.cells():
		var c := cell_to_pos(cell)
		var t := city.tile(cell)
		var grass := Style.GRASS if (cell.x + cell.y) % 2 == 0 else Style.GRASS_ALT
		if t.hill:
			grass = Style.HILL if (cell.x + cell.y) % 2 == 0 else Style.HILL_ALT
		match t.type:
			"water":
				_tri_diamond(tris, tri_colours, c, 1.0, Style.WATER)
				_waves(lines, line_colours, c)
			"road", "highway":
				var highway: bool = t.type == "highway"
				var colour := Style.HIGHWAY if highway else Style.ROAD
				if not highway and not city.road_connected(cell):
					colour = colour.lerp(Style.BAD, 0.35)   # a road (or bridge) to nowhere, so it's obvious
				if t.water:
					# A bridge: water under a narrower deck with railings.
					_tri_diamond(tris, tri_colours, c, 1.0, Style.WATER)
					_waves(lines, line_colours, c)
					_tri_diamond(tris, tri_colours, c, 0.86, colour.lerp(Style.BRIDGE, 0.35))
					_line_diamond(lines, line_colours, c, 0.86, Style.BRIDGE.darkened(0.3))
				else:
					_tri_diamond(tris, tri_colours, c, 1.0, colour)
				var marking := Style.HIGHWAY_LINE if highway else Style.ROAD_LINE
				var joined := false
				for d: Vector2i in City.NEIGHBOURS:
					var n: Vector2i = cell + d
					if city.in_bounds(n) and city.tile(n).type in ["road", "highway"]:
						_segment(lines, line_colours, c, c + (cell_to_pos(n) - c) * 0.5, marking)
						joined = true
				if highway:
					var outward := (c - cell_to_pos(Vector2(city.width - 1, city.height - 1) / 2.0)).normalized()
					_segment(lines, line_colours, c, c + outward * half.x * 0.7, marking)
				elif not joined:
					dots.append([c, marking])
				if not highway and not city.road_connected(cell):
					# Not by colour alone: a road to nowhere also gets an X.
					var k := half.x * 0.2
					_segment(lines, line_colours, c + Vector2(-k, -k * 0.5), c + Vector2(k, k * 0.5), Style.BAD.darkened(0.2))
					_segment(lines, line_colours, c + Vector2(-k, k * 0.5), c + Vector2(k, -k * 0.5), Style.BAD.darkened(0.2))
			"home", "shop", "factory", "power", "park":
				_tri_diamond(tris, tri_colours, c, 1.0, grass)
				var zone: Color = Style.ZONE[t.type]
				_tri_diamond(tris, tri_colours, c, 0.86, Color(zone, 0.45))
				_line_diamond(thin, thin_colours, c, 0.86, zone.darkened(0.15))
			_:
				_tri_diamond(tris, tri_colours, c, 1.0, grass)
		if t.hill and t.type != "water":
			_hill_mark(thin, thin_colours, c)
	var indices := PackedInt32Array()
	indices.resize(tris.size())
	for i in tris.size():
		indices[i] = i
	RenderingServer.canvas_item_add_triangle_array(_cv.get_canvas_item(), indices, tris, tri_colours)
	if not lines.is_empty():
		_cv.draw_multiline_colors(lines, line_colours, mark_width)
	if not thin.is_empty():
		_cv.draw_multiline_colors(thin, thin_colours, -1.0)
	for dot: Array in dots:
		_cv.draw_circle(dot[0], half.x * 0.08, dot[1])


## A hill's contour: a little chevron in the tile's upper half.
func _hill_mark(points: PackedVector2Array, colours: PackedColorArray, c: Vector2) -> void:
	var colour := Style.HILL.darkened(0.25)
	var peak := c + Vector2(0, -half.y * 0.45)
	_segment(points, colours, peak + Vector2(-half.x * 0.3, half.y * 0.3), peak, colour)
	_segment(points, colours, peak, peak + Vector2(half.x * 0.3, half.y * 0.3), colour)


func _tri_diamond(points: PackedVector2Array, colours: PackedColorArray, c: Vector2, f: float, colour: Color) -> void:
	var top := c + Vector2(0, -half.y * f)
	var right := c + Vector2(half.x * f, 0)
	var bottom := c + Vector2(0, half.y * f)
	var left := c + Vector2(-half.x * f, 0)
	points.append_array([top, right, bottom, top, bottom, left])
	for i in 6:
		colours.append(colour)


func _line_diamond(points: PackedVector2Array, colours: PackedColorArray, c: Vector2, f: float, colour: Color) -> void:
	var corners := [c + Vector2(0, -half.y * f), c + Vector2(half.x * f, 0), c + Vector2(0, half.y * f), c + Vector2(-half.x * f, 0)]
	for i in 4:
		_segment(points, colours, corners[i], corners[(i + 1) % 4], colour)


## One line segment for draw_multiline_colors: two points, one colour.
func _segment(points: PackedVector2Array, colours: PackedColorArray, a: Vector2, b: Vector2, colour: Color) -> void:
	points.append(a)
	points.append(b)
	colours.append(colour)


func _waves(points: PackedVector2Array, colours: PackedColorArray, c: Vector2) -> void:
	for k in [-0.25, 0.2]:
		var mid := c + Vector2(half.x * k, half.y * k * 0.6)
		_segment(points, colours, mid - Vector2(half.x * 0.18, 0), mid + Vector2(half.x * 0.18, 0), Style.WATER.lightened(0.25))


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var p := points.duplicate()
	p.append(points[0])
	return p


## How far above its tile's centre a building reaches on screen (0 for an empty lot).
func building_height(cell: Vector2i) -> float:
	var t := city.tile(cell)
	if not city.is_building(cell):
		return 0.0
	var art := Art.sprite(t.type, t.level, cell, turns)
	if not art.is_empty():
		return art.top * half.x / art.half_tile_px
	return HEIGHT[t.type][t.level] * half.x / 32.0 + half.y


func _draw_building(cell: Vector2i) -> void:
	var t := city.tile(cell)
	if not city.is_building(cell):
		return
	var c := cell_to_pos(cell)
	var s := half.x / 32.0
	var art := Art.sprite(t.type, t.level, cell, turns)
	if art.is_empty():
		_draw_placeholder(cell, t, c, s)
		return
	var k: float = half.x / art.half_tile_px
	var see_through := city.in_bounds(hover) and occludes(cell, hover)
	_cv.draw_texture_rect(art.texture, Rect2(c - art.anchor * k, art.canvas * k), false, Color(1, 1, 1, 0.3) if see_through else Color.WHITE)


## The moving parts over a building, redrawn every frame: flames and their timer, or
## chimney smoke.
func _draw_effects(cell: Vector2i) -> void:
	var t := city.tile(cell)
	var c := cell_to_pos(cell)
	var s := half.x / 32.0
	if t.jam > 0.0:
		_traffic(cell, c, s)
		return
	if not city.is_building(cell):
		return
	if t.fire > 0.0:
		_flames(c, 0.7, building_height(cell) - half.y * 0.2, s)
		_draw_badge(cell)
		return
	if t.broken > 0.0:
		_sparks(c, building_height(cell), s)
		_trouble_badge(c, building_height(cell), s, -1.0, Style.GOLD)
		return
	if not t.type in City.SMOKY:
		return
	var art := Art.sprite(t.type, t.level, cell, turns)
	if art.is_empty():
		var f: float = FOOTPRINT[t.level]
		var h: float = HEIGHT[t.type][t.level] * s
		_smoke(c + Vector2(half.x * f * 0.45, -half.y * f * 0.2) + Vector2(0, -h - (18.0 + 8.0 * t.level) * s), s, cell)
		return
	var k: float = half.x / art.half_tile_px
	for point: Array in art.smoke:
		_smoke(c + Vector2(point[0], point[1]) * k, s, cell)


## True when the building on `cell` stands in front of `target` and covers its tile's
## centre on screen. Such buildings are drawn see-through while `target` is hovered, so
## the player can always see what they're pointing at.
func occludes(cell: Vector2i, target: Vector2i) -> bool:
	if cell == target or depth(cell) <= depth(target):
		return false
	var height := building_height(cell)
	if height <= 0.0:
		return false
	var base := cell_to_pos(cell)
	var point := cell_to_pos(target)
	return absf(point.x - base.x) < half.x * 0.9 and point.y < base.y + half.y * 0.5 and point.y > base.y - height


## A blackout: yellow sparks crackling over a broken power plant.
func _sparks(c: Vector2, height: float, s: float) -> void:
	for i in 4:
		var phase := 0.5 if Style.calm() else fmod(_time * 3.0 + i * 0.37, 1.0)
		var at := c + Vector2((i - 1.5) * 9.0 * s, -height * (0.4 + 0.5 * phase))
		var zig := PackedVector2Array([at, at + Vector2(5, -6) * s, at + Vector2(1, -8) * s, at + Vector2(7, -15) * s])
		_cv.draw_polyline(zig, Color(Style.GOLD, 1.0 - phase), maxf(1.5, 2.5 * s))


## A traffic jam: a queue of little cars on the road, and its countdown ring.
func _traffic(cell: Vector2i, c: Vector2, s: float) -> void:
	var colours := [Color("e8574a"), Color("4f8fd6"), Color("ffc93c"), Color("ffffff")]
	var along := Vector2(half.x, half.y) * 0.32
	for i in 4:
		var wobble := sin(_time * 9.0 + i * 1.7) * 0.6 * s
		var at := c + along * (i - 1.5) + Vector2(0, wobble)
		var body := Rect2(at - Vector2(6, 4) * s, Vector2(12, 7) * s)
		_cv.draw_rect(body, colours[(i + cell.x) % colours.size()])
		_cv.draw_rect(Rect2(at - Vector2(3, 7) * s, Vector2(6, 3.5) * s), Color(0.15, 0.17, 0.2, 0.9))
	var jam_time := float(city.level.jams.last) if city.level.get("jams") is Dictionary else 1.0
	_trouble_badge(c, half.y, s, city.tile(cell).jam / jam_time, Style.BAD)


## A round badge over trouble: a countdown ring when `left` is 0..1, or (left < 0) a
## pulsing warning for trouble that waits for the player (a blackout).
func _trouble_badge(c: Vector2, height: float, s: float, left: float, colour: Color) -> void:
	var at := c + Vector2(0, maxf(-height - 30.0 * s, min_badge_y + 14.0 * s - c.y))
	var r := 11.0 * s * (1.0 + (0.12 * sin(_time * 8.0) if left < 0.0 and not Style.calm() else 0.0))
	_cv.draw_circle(at, r, Color.WHITE)
	if left >= 0.0:
		_cv.draw_arc(at, r * 0.8, -PI / 2.0, -PI / 2.0 + TAU * clampf(left, 0.0, 1.0), 24, colour, 4.0 * s)
	else:
		_cv.draw_circle(at, r * 0.7, colour)
		_cv.draw_rect(Rect2(at + Vector2(-1.5, -6) * s, Vector2(3, 7) * s), Color("2a1a0e"))
		_cv.draw_rect(Rect2(at + Vector2(-1.5, 2.5) * s, Vector2(3, 3) * s), Color("2a1a0e"))


## Puffs drifting up from a chimney top.
func _smoke(top: Vector2, s: float, cell: Vector2i) -> void:
	for i in 3:
		var phase := fmod(_time * 0.6 + i / 3.0 + cell.x * 0.13 + top.x * 0.01, 1.0)
		_cv.draw_circle(top + Vector2(phase * 10.0 * s, -phase * 26.0 * s), (3.0 + phase * 6.0) * s, Color(0.9, 0.9, 0.9, 0.6 * (1.0 - phase)))


## The code-drawn blocks the game used before the Blender art; kept for any zone or stage
## that has no sprite yet.
func _draw_placeholder(cell: Vector2i, t: Dictionary, c: Vector2, s: float) -> void:
	var f: float = FOOTPRINT[t.level]
	var h: float = HEIGHT[t.type][t.level] * s
	var wall: Color = Style.WALL[t.type]
	var roof: Color = Style.ROOF[t.type]
	var floors: int = t.level if t.type != "factory" else 1
	_block(c, f, 0.0, h, wall, wall.darkened(0.18), roof if t.type != "home" or t.level == 3 else wall.lightened(0.1), floors)
	match t.type:
		"home":
			if t.level < 3:
				_roof(c, f, h, h * 0.45 + 6.0 * s, roof)
			else:
				_block(c, f * 0.35, h, 5.0 * s, roof.darkened(0.2), roof.darkened(0.35), roof.darkened(0.1), 0)
		"shop":
			# A striped awning across both front faces.
			_band(c, f, h * 0.22, h * 0.36, Color("ffffff"), Style.ZONE.shop)
			if t.level == 3:
				_block(c, f * 0.45, h, 8.0 * s, wall, wall.darkened(0.18), roof, 0)
		"factory":
			var stack_pos := c + Vector2(half.x * f * 0.45, -half.y * f * 0.2)
			_block(stack_pos, 0.16, h, (18.0 + 8.0 * t.level) * s, Color("9a9ea6"), Color("7c8088"), Color("5b5f66"), 0)


## A box standing on the tile: footprint `f` of the tile, from height `base` up `h`.
func _block(c: Vector2, f: float, base: float, h: float, left_wall: Color, right_wall: Color, top: Color, floors: int) -> void:
	var l := c + Vector2(-half.x * f, -base)
	var b := c + Vector2(0, half.y * f - base)
	var r := c + Vector2(half.x * f, -base)
	var tp := c + Vector2(0, -half.y * f - base)
	var up := Vector2(0, -h)
	_cv.draw_colored_polygon(PackedVector2Array([l, b, b + up, l + up]), left_wall)
	_cv.draw_colored_polygon(PackedVector2Array([b, r, r + up, b + up]), right_wall)
	_cv.draw_colored_polygon(PackedVector2Array([tp + up, r + up, b + up, l + up]), top)
	if floors > 0:
		_windows(l, b, h, floors)
		_windows(b, r, h, floors)


## Rows of windows across one wall, from corner `a` to corner `b`.
func _windows(a: Vector2, b: Vector2, h: float, floors: int) -> void:
	var along := b - a
	var cols := 2 if floors < 3 else 3
	var win_h := h / floors * 0.38
	for i in floors:
		for j in cols:
			var centre := a + along * ((j + 0.5) / cols) + Vector2(0, -h * (i + 0.55) / floors)
			var w := along / cols * 0.32
			var lit := (i + j + floors) % 3 == 0
			_cv.draw_colored_polygon(PackedVector2Array([centre - w + Vector2(0, -win_h / 2), centre + w + Vector2(0, -win_h / 2), centre + w + Vector2(0, win_h / 2), centre - w + Vector2(0, win_h / 2)]), Style.WINDOW_LIT if lit else Style.WINDOW)


func _roof(c: Vector2, f: float, h: float, rise: float, colour: Color) -> void:
	var up := Vector2(0, -h)
	var l := c + Vector2(-half.x * f, 0) + up
	var b := c + Vector2(0, half.y * f) + up
	var r := c + Vector2(half.x * f, 0) + up
	var apex := c + up + Vector2(0, -rise)
	_cv.draw_colored_polygon(PackedVector2Array([l, b, apex]), colour)
	_cv.draw_colored_polygon(PackedVector2Array([b, r, apex]), colour.darkened(0.2))


func _band(c: Vector2, f: float, from_h: float, to_h: float, a: Color, b: Color) -> void:
	var corners := [c + Vector2(-half.x * f, 0), c + Vector2(0, half.y * f), c + Vector2(half.x * f, 0)]
	for side in 2:
		var p0: Vector2 = corners[side]
		var p1: Vector2 = corners[side + 1]
		var stripes := 4
		for i in stripes:
			var q0 := p0.lerp(p1, float(i) / stripes)
			var q1 := p0.lerp(p1, float(i + 1) / stripes)
			var colour := (a if i % 2 == 0 else b).darkened(0.12 * side)
			_cv.draw_colored_polygon(PackedVector2Array([q0 + Vector2(0, -to_h), q1 + Vector2(0, -to_h), q1 + Vector2(0, -from_h), q0 + Vector2(0, -from_h)]), colour)


func _flames(c: Vector2, f: float, h: float, s: float) -> void:
	# Big and pulsing on purpose: a fire has to be seen across a busy town.
	var glow := 0.35 if Style.calm() else 0.35 + 0.2 * sin(_time * 8.0)
	_cv.draw_colored_polygon(_diamond(c, 1.0), Color(Style.BAD, glow))
	var top := c + Vector2(0, -h - half.y * f * 0.2)
	for i in 4:
		var flicker := 1.0 if Style.calm() else sin(_time * 14.0 + i * 2.1) * 0.25 + 1.0
		var x := (i - 1.5) * half.x * f * 0.38
		var height := (30.0 + (i % 2) * 14.0) * s * flicker
		var base := top + Vector2(x, 0)
		_cv.draw_colored_polygon(PackedVector2Array([base + Vector2(-11 * s, 0), base + Vector2(11 * s, 0), base + Vector2(0, -height)]), Style.FIRE)
		_cv.draw_colored_polygon(PackedVector2Array([base + Vector2(-5 * s, 0), base + Vector2(5 * s, 0), base + Vector2(0, -height * 0.55)]), Style.FIRE_HOT)


## What a stuck lot needs (or how long a fire has left), above it.
func _draw_badge(cell: Vector2i, taken: Array = []) -> void:
	var t := city.tile(cell)
	if not City.ZONES.has(t.type):
		return
	var c := cell_to_pos(cell)
	var s := half.x / 32.0
	var top: float = maxf(building_height(cell), half.y) + 6.0 * s
	if t.fire > 0.0:
		var burn := float(city.level.fires.burn) if city.level.get("fires") is Dictionary else 1.0
		var at := c + Vector2(0, maxf(-top - 46.0 * s, min_badge_y + 14.0 * s - c.y))
		_cv.draw_circle(at, 13.0 * s, Color.WHITE)
		_cv.draw_arc(at, 10.0 * s, -PI / 2.0, -PI / 2.0 + TAU * clampf(t.fire / burn, 0.0, 1.0), 24, Style.BAD, 5.0 * s)
		return
	var need := city.missing(cell)
	if need == "" or not BADGE.has(need):
		return
	var size := Style.px(12.0 * s)
	var line := _badge_text(BADGE[need], size)
	var w := line.get_size().x + 10.0
	var at := c + Vector2(-w / 2.0, maxf(-top - size, min_badge_y - c.y))
	var rect := Rect2(at, Vector2(w, size + 6))
	for other: Rect2 in taken:
		if other.grow(2.0).intersects(rect):
			return
	taken.append(rect)
	var colour := Style.BAD if need == "smoke" else Color("333a45")
	if not _badge_boxes.has(colour):
		_badge_boxes[colour] = Style.box(Color(1, 1, 1, 0.92), 6, colour, 1, 0)
	_cv.draw_style_box(_badge_boxes[colour], Rect2(at, Vector2(w, size + 6)))
	line.draw(_cv.get_canvas_item(), at + Vector2(5, 3), colour)


## Badge text, laid out once per wording and size (laying it out every draw cost ~3 ms).
func _badge_text(text: String, size: int) -> TextLine:
	var key := "%s|%d" % [text, size]
	if not _badge_lines.has(key):
		var line := TextLine.new()
		line.add_string(text, Style.font(true), size)
		_badge_lines[key] = line
	return _badge_lines[key]


## Tints the area a shop serves or a factory's smoke reaches, around the hovered cell.
func _draw_hover_area() -> void:
	if not interactive or not city.in_bounds(hover):
		return
	var radius := 0
	var colour := Color.TRANSPARENT
	if tool == "shop":
		radius = int(city.rules.shop_radius)
		colour = Color(Style.ZONE.shop, 0.22)
	elif tool == "factory":
		radius = int(city.rules.smog_radius)
		colour = Color(0.3, 0.3, 0.3, 0.25)
	elif tool == "power":
		# Where it powers (gold), and where its smoke reaches (grey, on top).
		for c: Vector2i in city.around(hover, int(city.rules.power_radius)):
			_cv.draw_colored_polygon(_diamond(cell_to_pos(c), 0.96), Color(Style.GOLD, 0.16))
		radius = int(city.rules.smog_radius)
		colour = Color(0.3, 0.3, 0.3, 0.22)
	elif tool == "park":
		radius = int(city.rules.park_radius)
		colour = Color(Style.ZONE.park, 0.3)
	if radius == 0:
		return
	for c: Vector2i in city.around(hover, radius):
		_cv.draw_colored_polygon(_diamond(cell_to_pos(c), 0.96), colour)


func _draw_hover_outline() -> void:
	if not interactive or not city.in_bounds(hover):
		return
	var p := current_preview()
	var t := city.tile(hover)
	var trouble: bool = t.fire > 0.0 or t.broken > 0.0 or t.jam > 0.0
	var colour := Style.GOOD if trouble or p.get("ok", false) else Style.BAD
	if tool == "bulldoze" and p.get("ok", false) and not trouble:
		colour = Style.BAD
	_cv.draw_polyline(_closed(_diamond(cell_to_pos(hover))), colour, maxf(2.0, half.x * 0.09))


func _draw_popups() -> void:
	var font := Style.font(true)
	var s := half.x / 32.0
	for p: Dictionary in popups:
		var k: float = p.age / p.life
		var size := Style.px(17.0 * s)
		var w := font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := cell_to_pos(p.cell) + Vector2(-w / 2.0, -half.y * 2.0 - 40.0 * s * k)
		var colour: Color = p.color
		colour.a = 1.0 - k * k
		_cv.draw_string_outline(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.1, 0.1, 0.12, colour.a))
		_cv.draw_string(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
